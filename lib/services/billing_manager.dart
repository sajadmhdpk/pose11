import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/product.dart';
import '../models/cart_item.dart';
import '../models/invoice.dart';
import '../models/draft_bill.dart';
import 'backup_service.dart';

class BillingManager extends ChangeNotifier {
  static final BillingManager _instance = BillingManager._internal();
  factory BillingManager() => _instance;

  static const String _productsKey = 'pos_products_v1';
  static const String _invoicesKey = 'pos_invoices_v1';
  static const String _deletedInvoicesKey = 'pos_deleted_invoices_v1';
  static const String _invoiceCounterKey = 'pos_invoice_counter_v1';
  static const String _draftsKey = 'pos_drafts_v1';
  static const String _cartKey = 'pos_cart_v1';
  static const String _cartDiscountKey = 'pos_cart_discount_v1';

  BillingManager._internal() {
    init();
  }

  final List<Product> _products = [];
  final List<CartItem> _cart = [];
  final List<Invoice> _invoices = [];
  final List<Invoice> _deletedInvoices = [];
  final List<DraftBill> _drafts = [];
  DraftBill? _editingDeliveryOrder;
  double _discount = 0.0;
  int _invoiceCounter = 1001;
  bool _isLoaded = false;

  bool get isLoaded => _isLoaded;
  DraftBill? get editingDeliveryOrder => _editingDeliveryOrder;
  List<Product> get products => List.unmodifiable(_products);
  List<CartItem> get cart => List.unmodifiable(_cart);
  List<Invoice> get invoices => List.unmodifiable(_invoices.reversed.toList());
  List<Invoice> get deletedInvoices => List.unmodifiable(_deletedInvoices);
  List<DraftBill> get drafts => List.unmodifiable(_drafts);
  double get discount => _discount;

  Future<void>? _initFuture;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _productsSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _invoicesSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _deletedInvoicesSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _draftsSubscription;

  CollectionReference<Map<String, dynamic>> get _productsCollection =>
      FirebaseFirestore.instance.collection('products');

  CollectionReference<Map<String, dynamic>> get _invoicesCollection =>
      FirebaseFirestore.instance.collection('invoices');

  CollectionReference<Map<String, dynamic>> get _deletedInvoicesCollection =>
      FirebaseFirestore.instance.collection('deleted_invoices');

  CollectionReference<Map<String, dynamic>> get _draftsCollection =>
      FirebaseFirestore.instance.collection('delivery_orders');

  /// Load all stored products, invoices, and drafts from phone storage
  Future<void> init() {
    _initFuture ??= _doInit();
    return _initFuture!;
  }

  Future<void> _doInit() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Products, invoices, deleted invoices, and delivery orders are loaded solely from Firebase Firestore.

      // Load cart: check SharedPreferences first, fallback to internal disk file
      String? cartJson = prefs.getString(_cartKey);
      if (cartJson == null || cartJson.isEmpty) {
        cartJson = await _readInternalFile('pos_cart.json');
      }
      if (cartJson != null && cartJson.isNotEmpty) {
        try {
          final List<dynamic> decoded = jsonDecode(cartJson);
          _cart.clear();
          for (final m in decoded) {
            _cart.add(CartItem.fromMap(Map<String, dynamic>.from(m as Map)));
          }
          _discount = prefs.getDouble(_cartDiscountKey) ?? 0.0;
          if (_discount == 0.0) {
            final discStr = await _readInternalFile('pos_cart_discount.json');
            if (discStr != null) {
              _discount = double.tryParse(discStr) ?? 0.0;
            }
          }
        } catch (e) {
          debugPrint('Error loading saved cart from phone storage: $e');
        }
      }

      // Sync cart item product data with current loaded products
      if (_cart.isNotEmpty && _products.isNotEmpty) {
        for (int i = 0; i < _cart.length; i++) {
          final pIndex = _products.indexWhere(
            (p) => p.id == _cart[i].product.id,
          );
          if (pIndex != -1) {
            _cart[i] = _cart[i].copyWith(product: _products[pIndex]);
          }
        }
      }

      _invoiceCounter = prefs.getInt(_invoiceCounterKey) ?? 1001;
      if (_invoiceCounter == 1001) {
        final counterStr = await _readInternalFile('pos_counter.json');
        if (counterStr != null) {
          _invoiceCounter = int.tryParse(counterStr) ?? 1001;
        }
      }

      _isLoaded = true;
      notifyListeners();
      _startFirestoreProductsSync();
      _startFirestoreHistorySync();
      _startFirestoreDraftsSync();
    } catch (e) {
      debugPrint('Error loading data from phone storage: $e');
    }
  }

  /// Listen to Firestore `products` collection for real-time sync across devices
  void _startFirestoreProductsSync() {
    try {
      _productsSubscription?.cancel();
      _productsSubscription = _productsCollection.snapshots().listen(
        (snapshot) async {
          final localImageById = <String, String?>{
            for (final p in _products) p.id: p.imagePath,
          };

          final synced = <Product>[];
          for (final doc in snapshot.docs) {
            final data = Map<String, dynamic>.from(doc.data());
            final id = data['id']?.toString() ?? doc.id;
            data['id'] = id;

            final remotePath = data['imagePath']?.toString();
            final localPath = localImageById[id];
            final base64Data = data['imageBase64']?.toString();

            if (localPath != null && File(localPath).existsSync()) {
              data['imagePath'] = localPath;
            } else if (remotePath == null || !File(remotePath).existsSync()) {
              final restored = await BackupService.resolveOrRestoreImage(
                productId: id,
                originalPath: remotePath,
                base64Data: base64Data,
              );
              if (restored != null) {
                data['imagePath'] = restored;
              }
            }

            synced.add(Product.fromMap(data));
          }

          _products
            ..clear()
            ..addAll(synced);
          notifyListeners();
        },
        onError: (e) {
          debugPrint('Firestore products sync error: $e');
        },
      );
    } catch (e) {
      debugPrint('Could not start Firestore products sync: $e');
    }
  }

  Future<void> _saveProductToFirestore(Product product) async {
    try {
      final data = product.toMap();
      if (product.imagePath != null && File(product.imagePath!).existsSync()) {
        final b64 = await BackupService.imageFileToBase64(product.imagePath);
        // Keep well below Firestore's 1 MiB document size limit
        if (b64 != null && b64.length < 900000) {
          data['imageBase64'] = b64;
        }
      }
      await _productsCollection.doc(product.id).set(data);
    } catch (e) {
      debugPrint('Error saving product to Firestore: $e');
    }
  }

  Future<void> _deleteProductFromFirestore(String id) async {
    try {
      await _productsCollection.doc(id).delete();
    } catch (e) {
      debugPrint('Error deleting product from Firestore: $e');
    }
  }

  /// Listen to Firestore `invoices` & `deleted_invoices` collections for history sync
  void _startFirestoreHistorySync() {
    try {
      _invoicesSubscription?.cancel();
      _invoicesSubscription = _invoicesCollection.snapshots().listen(
        (snapshot) {
          final synced = snapshot.docs.map((doc) {
            final data = Map<String, dynamic>.from(doc.data());
            data['id'] ??= doc.id;
            return Invoice.fromMap(data);
          }).toList()
            ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

          _invoices
            ..clear()
            ..addAll(synced);

          int maxNum = 1000;
          for (final inv in _invoices) {
            if (inv.id.startsWith('INV-')) {
              final numPart = int.tryParse(inv.id.replaceFirst('INV-', ''));
              if (numPart != null && numPart > maxNum) {
                maxNum = numPart;
              }
            }
          }
          if (maxNum + 1 > _invoiceCounter) {
            _invoiceCounter = maxNum + 1;
          }

          notifyListeners();
        },
        onError: (e) {
          debugPrint('Firestore invoices sync error: $e');
        },
      );

      _deletedInvoicesSubscription?.cancel();
      _deletedInvoicesSubscription =
          _deletedInvoicesCollection.snapshots().listen(
        (snapshot) {
          final synced = snapshot.docs.map((doc) {
            final data = Map<String, dynamic>.from(doc.data());
            data['id'] ??= doc.id;
            return Invoice.fromMap(data);
          }).toList()
            ..sort((a, b) => b.dateTime.compareTo(a.dateTime));

          _deletedInvoices
            ..clear()
            ..addAll(synced);
          notifyListeners();
        },
        onError: (e) {
          debugPrint('Firestore deleted invoices sync error: $e');
        },
      );
    } catch (e) {
      debugPrint('Could not start Firestore history sync: $e');
    }
  }

  Future<void> _saveInvoiceToFirestore(Invoice invoice) async {
    try {
      await _invoicesCollection.doc(invoice.id).set(invoice.toMap());
    } catch (e) {
      debugPrint('Error saving invoice to Firestore: $e');
    }
  }

  Future<void> _deleteInvoiceFromFirestore(String id) async {
    try {
      await _invoicesCollection.doc(id).delete();
    } catch (e) {
      debugPrint('Error deleting invoice from Firestore: $e');
    }
  }

  Future<void> _saveDeletedInvoiceToFirestore(Invoice invoice) async {
    try {
      await _deletedInvoicesCollection.doc(invoice.id).set(invoice.toMap());
    } catch (e) {
      debugPrint('Error saving deleted invoice to Firestore: $e');
    }
  }

  Future<void> _deleteDeletedInvoiceFromFirestore(String id) async {
    try {
      await _deletedInvoicesCollection.doc(id).delete();
    } catch (e) {
      debugPrint('Error deleting from deleted_invoices in Firestore: $e');
    }
  }

  /// Listen to Firestore `delivery_orders` collection for real-time delivery order sync
  void _startFirestoreDraftsSync() {
    try {
      _draftsSubscription?.cancel();
      _draftsSubscription = _draftsCollection.snapshots().listen(
        (snapshot) {
          final synced = snapshot.docs.map((doc) {
            final data = Map<String, dynamic>.from(doc.data());
            data['id'] ??= doc.id;
            return DraftBill.fromMap(data);
          }).toList()
            ..sort((a, b) => b.dateTime.compareTo(a.dateTime));

          _drafts
            ..clear()
            ..addAll(synced);
          notifyListeners();
        },
        onError: (e) {
          debugPrint('Firestore delivery_orders sync error: $e');
        },
      );
    } catch (e) {
      debugPrint('Could not start Firestore delivery_orders sync: $e');
    }
  }

  Future<void> _saveDraftToFirestore(DraftBill draft) async {
    try {
      await _draftsCollection.doc(draft.id).set(draft.toMap());
    } catch (e) {
      debugPrint('Error saving delivery order to Firestore: $e');
    }
  }

  Future<void> _deleteDraftFromFirestore(String id) async {
    try {
      await _draftsCollection.doc(id).delete();
    } catch (e) {
      debugPrint('Error deleting delivery order from Firestore: $e');
    }
  }

  /// Manually trigger a backup save with fresh image embeddings
  Future<void> triggerManualBackup() async {
    await _triggerAutoBackup();
  }

  Future<void> _triggerAutoBackup() async {
    try {
      final List<Map<String, dynamic>> productMaps = [];
      bool pathsUpdated = false;

      for (int i = 0; i < _products.length; i++) {
        final p = _products[i];
        final m = p.toMap();

        if (p.imagePath != null && File(p.imagePath!).existsSync()) {
          // Embed Base64 so backup file is completely self-contained
          final b64 = await BackupService.imageFileToBase64(p.imagePath);
          if (b64 != null) {
            m['imageBase64'] = b64;
          }
          // Persist image to permanent Platano_POS/images folder if not already there
          if (!p.imagePath!.contains('Platano_POS')) {
            final perm = await BackupService.persistImageFile(
              p.imagePath!,
              p.id,
            );
            if (perm != null && perm != p.imagePath) {
              m['imagePath'] = perm;
              _products[i] = p.copyWith(imagePath: perm);
              pathsUpdated = true;
            }
          }
        }
        productMaps.add(m);
      }

      if (pathsUpdated) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _productsKey,
          jsonEncode(_products.map((p) => p.toMap()).toList()),
        );
      }

      final Map<String, dynamic> backup = {
        'version': 1,
        'app': 'PLATANO POS',
        'exportDate': DateTime.now().toIso8601String(),
        'invoiceCounter': _invoiceCounter,
        'products': productMaps,
        'invoices': _invoices.map((inv) => inv.toMap()).toList(),
        'deletedInvoices': _deletedInvoices.map((inv) => inv.toMap()).toList(),
        'drafts': _drafts.map((d) => d.toMap()).toList(),
      };
      await BackupService.autoSaveBackup(backup);
    } catch (e) {
      debugPrint('Error triggering auto backup: $e');
    }
  }

  // --- Internal Direct Disk File Helpers (Crash/Kill Proof with flush: true) ---

  static Future<File?> _writeInternalFile(
    String fileName,
    String content,
  ) async {
    try {
      final appDocs = await getApplicationDocumentsDirectory();
      final file = File('${appDocs.path}/$fileName');
      return await file.writeAsString(content, flush: true);
    } catch (e) {
      debugPrint('Error writing internal file $fileName: $e');
      return null;
    }
  }

  static Future<String?> _readInternalFile(String fileName) async {
    try {
      final appDocs = await getApplicationDocumentsDirectory();
      final file = File('${appDocs.path}/$fileName');
      if (await file.exists()) {
        final text = await file.readAsString();
        if (text.trim().isNotEmpty) return text;
      }
    } catch (e) {
      debugPrint('Error reading internal file $fileName: $e');
    }
    return null;
  }

  static Future<void> _deleteInternalFile(String fileName) async {
    try {
      final appDocs = await getApplicationDocumentsDirectory();
      final file = File('${appDocs.path}/$fileName');
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      debugPrint('Error deleting internal file $fileName: $e');
    }
  }

  Future<void> _saveProducts() async {
    // Products are persisted in Firebase Firestore only (no local memory storage).
  }

  Future<void> _saveInvoices() async {
    // Invoices are persisted in Firebase Firestore only (no local memory storage).
  }

  Future<void> _saveDeletedInvoices() async {
    // Deleted invoices are persisted in Firebase Firestore only (no local memory storage).
  }

  Future<void> _saveDrafts() async {
    // Delivery orders are persisted in Firebase Firestore only (no local memory storage).
  }

  Future<void> _saveCart() async {
    try {
      if (_cart.isEmpty) {
        await _deleteInternalFile('pos_cart.json');
        await _deleteInternalFile('pos_cart_discount.json');
      } else {
        final jsonStr = jsonEncode(_cart.map((c) => c.toMap()).toList());
        await _writeInternalFile('pos_cart.json', jsonStr);
        await _writeInternalFile(
          'pos_cart_discount.json',
          _discount.toString(),
        );
      }

      final prefs = await SharedPreferences.getInstance();
      if (_cart.isEmpty) {
        await prefs.remove(_cartKey);
        await prefs.remove(_cartDiscountKey);
      } else {
        final jsonStr = jsonEncode(_cart.map((c) => c.toMap()).toList());
        await prefs.setString(_cartKey, jsonStr);
        await prefs.setDouble(_cartDiscountKey, _discount);
      }
    } catch (e) {
      debugPrint('Error saving cart to phone storage: $e');
    }
  }

  /// Exports all products, invoices, and drafts to a formatted JSON string (with embedded Base64 images)
  Future<String> exportBackupData() async {
    final List<Map<String, dynamic>> productMaps = [];
    for (final p in _products) {
      final m = p.toMap();
      if (p.imagePath != null && File(p.imagePath!).existsSync()) {
        final b64 = await BackupService.imageFileToBase64(p.imagePath);
        if (b64 != null) {
          m['imageBase64'] = b64;
        }
      }
      productMaps.add(m);
    }

    final Map<String, dynamic> backup = {
      'version': 1,
      'app': 'PLATANO POS',
      'exportDate': DateTime.now().toIso8601String(),
      'invoiceCounter': _invoiceCounter,
      'products': productMaps,
      'invoices': _invoices.map((inv) => inv.toMap()).toList(),
      'deletedInvoices': _deletedInvoices.map((inv) => inv.toMap()).toList(),
      'drafts': _drafts.map((d) => d.toMap()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(backup);
  }

  /// Restores all data from JSON string into memory, SharedPreferences, and triggers backup
  Future<Map<String, int>> restoreBackupData(
    String jsonString, {
    bool triggerAutoSave = true,
  }) async {
    final Map<String, dynamic> data = jsonDecode(jsonString);
    int pCount = 0;
    int invCount = 0;
    int dCount = 0;

    if (data['products'] is List) {
      final List<dynamic> pList = data['products'];
      if (pList.isNotEmpty) {
        _products.clear();
        for (final it in pList) {
          final pMap = Map<String, dynamic>.from(it as Map);
          final productId =
              pMap['id']?.toString() ??
              DateTime.now().microsecondsSinceEpoch.toString();
          final originalImagePath = pMap['imagePath']?.toString();
          final base64Image = pMap['imageBase64']?.toString();

          // Restore image file from Base64 or resolve from Platano_POS/images
          final restoredPath = await BackupService.resolveOrRestoreImage(
            productId: productId,
            originalPath: originalImagePath,
            base64Data: base64Image,
          );

          pMap['imagePath'] = restoredPath;
          _products.add(Product.fromMap(pMap));
          pCount++;
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _productsKey,
          jsonEncode(_products.map((p) => p.toMap()).toList()),
        );
      }
    }

    if (data['invoices'] is List) {
      final List<dynamic> invList = data['invoices'];
      _invoices.clear();
      for (final it in invList) {
        _invoices.add(Invoice.fromMap(Map<String, dynamic>.from(it as Map)));
        invCount++;
      }
      if (data['invoiceCounter'] is int) {
        _invoiceCounter = data['invoiceCounter'] as int;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _invoicesKey,
        jsonEncode(_invoices.map((inv) => inv.toMap()).toList()),
      );
      await prefs.setInt(_invoiceCounterKey, _invoiceCounter);
    }

    if (data['deletedInvoices'] is List) {
      final List<dynamic> delList = data['deletedInvoices'];
      _deletedInvoices.clear();
      for (final it in delList) {
        _deletedInvoices.add(
          Invoice.fromMap(Map<String, dynamic>.from(it as Map)),
        );
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _deletedInvoicesKey,
        jsonEncode(_deletedInvoices.map((inv) => inv.toMap()).toList()),
      );
    }

    if (data['drafts'] is List) {
      final List<dynamic> dList = data['drafts'];
      _drafts.clear();
      for (final it in dList) {
        _drafts.add(DraftBill.fromMap(Map<String, dynamic>.from(it as Map)));
        dCount++;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _draftsKey,
        jsonEncode(_drafts.map((d) => d.toMap()).toList()),
      );
    }

    if (triggerAutoSave) {
      await _triggerAutoBackup();
    }

    notifyListeners();
    return {'products': pCount, 'invoices': invCount, 'drafts': dCount};
  }

  // --- Draft Bills Management ---

  DraftBill saveCurrentCartAsDraft({
    String customerName = 'Walk-in Customer',
    String customerPhone = '',
    String customerAddress = '',
    String note = '',
    String type = 'draft',
    String orderType = '',
    bool clearCartAfter = true,
  }) {
    if (_cart.isEmpty) {
      throw Exception('Cart is empty');
    }
    final prefix = (type == 'order' || orderType.toLowerCase() == 'delivery')
        ? 'ORD'
        : 'DFT';
    final draft = DraftBill(
      id: '$prefix-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      dateTime: DateTime.now(),
      customerName: customerName.trim().isEmpty
          ? 'Walk-in Customer'
          : customerName.trim(),
      customerPhone: customerPhone.trim(),
      customerAddress: customerAddress.trim(),
      items: List.from(_cart),
      subtotal: subtotal,
      discount: _discount,
      grandTotal: grandTotal,
      note: note.trim(),
      type: type,
      orderType: orderType,
    );
    _drafts.insert(0, draft);
    _saveDrafts();
    _saveDraftToFirestore(draft);
    if (clearCartAfter) {
      clearCart();
    }
    notifyListeners();
    return draft;
  }

  void resumeDraft(DraftBill draft) {
    _cart.clear();
    _cart.addAll(draft.items);
    _discount = draft.discount;
    _drafts.removeWhere((d) => d.id == draft.id);
    _saveDrafts();
    _deleteDraftFromFirestore(draft.id);
    _saveCart();
    notifyListeners();
  }

  Future<void> addExternalDraft(DraftBill draft) async {
    _drafts.insert(0, draft);
    await _saveDrafts();
    await _saveDraftToFirestore(draft);
    notifyListeners();
  }

  void deleteDraft(String id) {
    _drafts.removeWhere((d) => d.id == id);
    _saveDrafts();
    _deleteDraftFromFirestore(id);
    notifyListeners();
  }

  /// Update delivery status of a draft order: 'pending', 'out_for_delivery', 'delivered'
  void updateDraftDeliveryStatus(String id, String status) {
    final idx = _drafts.indexWhere((d) => d.id == id);
    if (idx == -1) return;
    _drafts[idx] = _drafts[idx].copyWith(deliveryStatus: status);
    _saveDrafts();
    _saveDraftToFirestore(_drafts[idx]);
    notifyListeners();
  }

  /// Update an existing draft order directly (e.g. adding/modifying items without re-billing)
  void updateDraftOrder(DraftBill updatedDraft) {
    final idx = _drafts.indexWhere((d) => d.id == updatedDraft.id);
    if (idx != -1) {
      _drafts[idx] = updatedDraft;
      _saveDrafts();
      _saveDraftToFirestore(updatedDraft);
      notifyListeners();
    }
  }

  /// Start editing a delivery order in BillingScreen
  void startEditingDeliveryOrder(DraftBill order) {
    _editingDeliveryOrder = order;
    _cart.clear();
    for (final it in order.items) {
      _cart.add(it.copyWith());
    }
    _discount = order.discount;
    _saveCart();
    notifyListeners();
  }

  /// Cancel editing without changes
  void cancelEditingDeliveryOrder() {
    _editingDeliveryOrder = null;
    _cart.clear();
    _discount = 0.0;
    _saveCart();
    notifyListeners();
  }

  /// Save changes to the delivery order directly (No bill generation / invoice history created)
  DraftBill? saveEditingDeliveryOrder() {
    if (_editingDeliveryOrder == null) return null;
    final updated = _editingDeliveryOrder!.copyWith(
      items: List.from(_cart),
      subtotal: subtotal,
      discount: _discount,
      grandTotal: grandTotal,
    );
    updateDraftOrder(updated);
    _editingDeliveryOrder = null;
    _cart.clear();
    _discount = 0.0;
    _saveCart();
    notifyListeners();
    return updated;
  }

  /// Clear all products and reset cart
  Future<void> clearAllProducts() async {
    final idsToDelete = _products.map((p) => p.id).toList();
    _products.clear();
    _cart.clear();
    notifyListeners();
    await _saveCart();
    for (final id in idsToDelete) {
      await _deleteProductFromFirestore(id);
    }
  }

  // --- Product Management ---

  Future<void> addProduct(Product product) async {
    _products.add(product);
    notifyListeners();
    await _saveProductToFirestore(product);
  }

  Future<void> updateProduct(Product product) async {
    final index = _products.indexWhere((p) => p.id == product.id);
    if (index != -1) {
      _products[index] = product;
      notifyListeners();
      await _saveProductToFirestore(product);
    }
  }

  Future<void> deleteProduct(String id) async {
    _products.removeWhere((p) => p.id == id);
    _cart.removeWhere((item) => item.product.id == id);
    notifyListeners();
    await _saveCart();
    await _deleteProductFromFirestore(id);
  }

  List<Product> searchProducts(String query) {
    if (query.trim().isEmpty) return _products;
    final lower = query.toLowerCase().trim();
    return _products.where((p) {
      final nameMatches = p.name.toLowerCase().contains(lower);
      final codeMatches = p.code.toLowerCase().contains(lower);
      final catMatches = p.category.toLowerCase().contains(lower);
      return nameMatches || codeMatches || catMatches;
    }).toList();
  }

  // --- Cart / Billing Management ---

  Future<void> addToCart(Product product, {double quantity = 1.0}) async {
    final index = _cart.indexWhere((item) => item.product.id == product.id);
    if (index != -1) {
      _cart[index].quantity += quantity;
    } else {
      _cart.add(CartItem(product: product, quantity: quantity));
    }
    notifyListeners();
    await _saveCart();
  }

  Future<void> updateQuantity(String productId, double quantity) async {
    final index = _cart.indexWhere((item) => item.product.id == productId);
    if (index != -1) {
      if (quantity <= 0) {
        _cart.removeAt(index);
      } else {
        _cart[index].quantity = quantity;
      }
      notifyListeners();
      await _saveCart();
    }
  }

  Future<void> incrementQuantity(String productId) async {
    final index = _cart.indexWhere((item) => item.product.id == productId);
    if (index != -1) {
      _cart[index].quantity += 1.0;
      notifyListeners();
      await _saveCart();
    }
  }

  Future<void> decrementQuantity(String productId) async {
    final index = _cart.indexWhere((item) => item.product.id == productId);
    if (index != -1) {
      if (_cart[index].quantity > 1.0) {
        _cart[index].quantity -= 1.0;
      } else {
        _cart.removeAt(index);
      }
      notifyListeners();
      await _saveCart();
    }
  }

  Future<void> removeFromCart(String productId) async {
    _cart.removeWhere((item) => item.product.id == productId);
    notifyListeners();
    await _saveCart();
  }

  Future<void> clearCart() async {
    _cart.clear();
    _discount = 0.0;
    notifyListeners();
    await _saveCart();
  }

  Future<void> setDiscount(double discount) async {
    _discount = discount;
    notifyListeners();
    await _saveCart();
  }

  double get subtotal {
    return _cart.fold(0.0, (sum, item) => sum + item.totalPrice);
  }

  double get grandTotal {
    final total = subtotal - _discount;
    return total > 0 ? total : 0.0;
  }

  // --- Invoice Creation ---

  Invoice checkout({
    String customerName = 'Cash Customer',
    String customerPhone = '',
    String customerAddress = '',
    String paymentMethod = 'Cash',
    double cashAmount = 0.0,
    double upiAmount = 0.0,
    double cardAmount = 0.0,
    String orderType = '',
  }) {
    if (_cart.isEmpty) {
      throw Exception('Cart is empty');
    }

    final invoice = Invoice(
      id: 'INV-${_invoiceCounter++}',
      dateTime: DateTime.now(),
      customerName: customerName.trim().isEmpty
          ? 'Cash Customer'
          : customerName.trim(),
      customerPhone: customerPhone.trim(),
      customerAddress: customerAddress.trim(),
      items: List.from(_cart),
      subtotal: subtotal,
      discount: _discount,
      grandTotal: grandTotal,
      paymentMethod: paymentMethod,
      cashAmount: cashAmount,
      upiAmount: upiAmount,
      cardAmount: cardAmount,
      orderType: orderType,
    );

    // Update stock if needed
    for (final item in _cart) {
      final pIndex = _products.indexWhere((p) => p.id == item.product.id);
      if (pIndex != -1) {
        final current = _products[pIndex];
        final newStock = (current.stock - item.quantity.toInt()).clamp(
          0,
          999999,
        );
        _products[pIndex] = current.copyWith(stock: newStock);
      }
    }

    _invoices.add(invoice);
    _saveInvoices();
    _saveInvoiceToFirestore(invoice);
    _saveProducts();
    clearCart();
    return invoice;
  }

  /// Converts a delivered DraftBill into an Invoice and saves to history.
  /// Called only when the delivery status is set to 'Delivered'.
  /// Does NOT touch the cart — works directly from the draft data.
  Invoice checkoutFromDraft(
    DraftBill draft, {
    String paymentMethod = 'Cash',
    double? cashAmount,
    double? upiAmount,
    double? cardAmount,
  }) {
    final total = draft.grandTotal;
    final finalCash = cashAmount ?? (paymentMethod == 'Cash' ? total : 0.0);
    final finalUpi = upiAmount ??
        (paymentMethod.contains('UPI') || paymentMethod.contains('GPay')
            ? total
            : 0.0);
    final finalCard = cardAmount ?? (paymentMethod == 'Card' ? total : 0.0);

    final invoice = Invoice(
      id: 'INV-${_invoiceCounter++}',
      dateTime: DateTime.now(),
      customerName: draft.customerName.trim().isEmpty
          ? 'Cash Customer'
          : draft.customerName.trim(),
      customerPhone: draft.customerPhone.trim(),
      customerAddress: draft.customerAddress.trim(),
      items: List.from(draft.items),
      subtotal: draft.subtotal,
      discount: draft.discount,
      grandTotal: draft.grandTotal,
      paymentMethod: paymentMethod,
      cashAmount: finalCash,
      upiAmount: finalUpi,
      cardAmount: finalCard,
      orderType: draft.orderType.isEmpty ? 'Delivery' : draft.orderType,
    );

    // Update stock for delivered items
    for (final item in draft.items) {
      final pIndex = _products.indexWhere((p) => p.id == item.product.id);
      if (pIndex != -1) {
        final current = _products[pIndex];
        final newStock = (current.stock - item.quantity.toInt()).clamp(0, 999999);
        _products[pIndex] = current.copyWith(stock: newStock);
      }
    }

    _invoices.add(invoice);
    _saveInvoices();
    _saveInvoiceToFirestore(invoice);
    _saveProducts();
    notifyListeners();
    return invoice;
  }

  /// Delete an invoice by ID.
  /// Moves the bill into Deleted History, deducts bill amount from total sales,
  /// decreases bill count, restores product inventory stock, and persists changes.
  Future<void> deleteInvoice(String id, {bool restoreStock = true}) async {
    final index = _invoices.indexWhere((inv) => inv.id == id);
    if (index == -1) return;

    final invoice = _invoices[index];

    // Restore stock to inventory
    if (restoreStock) {
      for (final item in invoice.items) {
        final pIndex = _products.indexWhere((p) => p.id == item.product.id);
        if (pIndex != -1) {
          final current = _products[pIndex];
          final newStock = (current.stock + item.quantity.toInt()).clamp(
            0,
            999999,
          );
          _products[pIndex] = current.copyWith(stock: newStock);
        }
      }
      await _saveProducts();
    }

    // Remove from active invoices and add to deleted invoices
    _invoices.removeAt(index);
    _deletedInvoices.removeWhere((inv) => inv.id == invoice.id);
    _deletedInvoices.insert(0, invoice);

    // Keep invoice counter consistent
    if (_invoices.isEmpty) {
      _invoiceCounter = 1001;
    } else {
      int maxNum = 1000;
      for (final inv in _invoices) {
        if (inv.id.startsWith('INV-')) {
          final numPart = int.tryParse(inv.id.replaceFirst('INV-', ''));
          if (numPart != null && numPart > maxNum) {
            maxNum = numPart;
          }
        }
      }
      _invoiceCounter = maxNum + 1;
    }

    notifyListeners();
    await _saveInvoices();
    await _saveDeletedInvoices();
    await _deleteInvoiceFromFirestore(invoice.id);
    await _saveDeletedInvoiceToFirestore(invoice);
  }

  /// Restores a previously deleted invoice back to active invoices.
  Future<void> restoreInvoice(String id) async {
    final index = _deletedInvoices.indexWhere((inv) => inv.id == id);
    if (index == -1) return;

    final invoice = _deletedInvoices.removeAt(index);

    // Deduct stock again
    for (final item in invoice.items) {
      final pIndex = _products.indexWhere((p) => p.id == item.product.id);
      if (pIndex != -1) {
        final current = _products[pIndex];
        final newStock = (current.stock - item.quantity.toInt()).clamp(
          0,
          999999,
        );
        _products[pIndex] = current.copyWith(stock: newStock);
      }
    }
    await _saveProducts();

    // Re-insert into invoices
    _invoices.add(invoice);
    _invoices.sort((a, b) => a.dateTime.compareTo(b.dateTime));

    if (invoice.id.startsWith('INV-')) {
      final numPart = int.tryParse(invoice.id.replaceFirst('INV-', ''));
      if (numPart != null && numPart >= _invoiceCounter) {
        _invoiceCounter = numPart + 1;
      }
    }

    notifyListeners();
    await _saveInvoices();
    await _saveDeletedInvoices();
    await _deleteDeletedInvoiceFromFirestore(invoice.id);
    await _saveInvoiceToFirestore(invoice);
  }

  /// Permanently removes an invoice from Deleted History.
  Future<void> permanentlyDeleteInvoice(String id) async {
    _deletedInvoices.removeWhere((inv) => inv.id == id);
    notifyListeners();
    await _saveDeletedInvoices();
    await _deleteDeletedInvoiceFromFirestore(id);
  }

  /// Clears all invoices from Deleted History.
  Future<void> clearAllDeletedInvoices() async {
    final idsToDelete = _deletedInvoices.map((inv) => inv.id).toList();
    _deletedInvoices.clear();
    notifyListeners();
    await _saveDeletedInvoices();
    for (final id in idsToDelete) {
      await _deleteDeletedInvoiceFromFirestore(id);
    }
  }

  double get todaySales {
    final now = DateTime.now();
    return _invoices
        .where(
          (inv) =>
              inv.dateTime.year == now.year &&
              inv.dateTime.month == now.month &&
              inv.dateTime.day == now.day,
        )
        .fold(0.0, (sum, inv) => sum + inv.grandTotal);
  }
}
