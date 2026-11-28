import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:pose1/models/cart_item.dart';

import '../models/product.dart';
import '../models/invoice.dart';
import '../services/billing_manager.dart';
import '../widgets/bill_receipt_dialog.dart';
import '../widgets/add_edit_product_dialog.dart';

class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _customerNameController = TextEditingController();
  final TextEditingController _customerPhoneController =
      TextEditingController();
  final TextEditingController _discountController = TextEditingController();
  final TextEditingController _cashController = TextEditingController();
  final TextEditingController _upiController = TextEditingController();
  final TextEditingController _cardController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  final BillingManager _billingManager = BillingManager();
  String _searchQuery = '';
  String _selectedCategory = 'All';
  String _paymentMethod = 'Cash';
  bool _isGridView = true;

  @override
  void dispose() {
    _searchController.dispose();
    _customerNameController.dispose();
    _customerPhoneController.dispose();
    _discountController.dispose();
    _cashController.dispose();
    _upiController.dispose();
    _cardController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _syncPaymentControllers({bool force = false}) {
    final total = _billingManager.grandTotal;
    final totalStr = total > 0
        ? (total == total.roundToDouble()
            ? total.toStringAsFixed(0)
            : total.toStringAsFixed(2))
        : '';
    if (_paymentMethod == 'Cash') {
      _cashController.text = totalStr;
      _upiController.clear();
      _cardController.clear();
    } else if (_paymentMethod == 'UPI') {
      _cashController.clear();
      _upiController.text = totalStr;
      _cardController.clear();
    } else if (_paymentMethod == 'Card') {
      _cashController.clear();
      _upiController.clear();
      _cardController.text = totalStr;
    } else if (_paymentMethod == 'Split') {
      final upi = double.tryParse(_upiController.text.trim()) ?? 0.0;
      final card = double.tryParse(_cardController.text.trim()) ?? 0.0;
      final rem = total - upi - card;
      if (rem >= 0) {
        _cashController.text = (rem == rem.roundToDouble())
            ? rem.toStringAsFixed(0)
            : rem.toStringAsFixed(2);
      } else {
        final clampedUpi = (total - card).clamp(0.0, total);
        _upiController.text = (clampedUpi == clampedUpi.roundToDouble())
            ? clampedUpi.toStringAsFixed(0)
            : clampedUpi.toStringAsFixed(2);
        _cashController.text = '0';
      }
    } else if (force) {
      _cashController.text = totalStr;
      _upiController.clear();
      _cardController.clear();
    }
  }

  void _onPaymentMethodSelected(String method, StateSetter? setModalState) {
    void update() {
      _paymentMethod = method;
      if (method == 'Split') {
        if (_cashController.text.trim().isEmpty &&
            _upiController.text.trim().isEmpty &&
            _cardController.text.trim().isEmpty) {
          final total = _billingManager.grandTotal;
          _cashController.text = total > 0
              ? (total == total.roundToDouble()
                  ? total.toStringAsFixed(0)
                  : total.toStringAsFixed(2))
              : '';
        }
      } else {
        _syncPaymentControllers();
      }
    }

    setState(update);
    setModalState?.call(update);
  }

  void _showMaxExceededSnackBar() {
    final grandTotal = _billingManager.grandTotal;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Total bill (₹${grandTotal.toStringAsFixed(2)})-നേക്കാൾ കൂടുതൽ നൽകാൻ കഴിയില്ല!',
        ),
        backgroundColor: Colors.redAccent.shade700,
        duration: const Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _onPaymentFieldChanged(String sourceField, StateSetter? setModalState) {
    final grandTotal = _billingManager.grandTotal;

    if (sourceField == 'upi') {
      double upi = double.tryParse(_upiController.text.trim()) ?? 0.0;
      final card = double.tryParse(_cardController.text.trim()) ?? 0.0;
      final maxAllowed = (grandTotal - card).clamp(0.0, grandTotal);

      if (upi > maxAllowed) {
        upi = maxAllowed;
        _upiController.text = (upi == upi.roundToDouble())
            ? upi.toStringAsFixed(0)
            : upi.toStringAsFixed(2);
        _upiController.selection = TextSelection.fromPosition(
          TextPosition(offset: _upiController.text.length),
        );
        _showMaxExceededSnackBar();
      }

      final rem = (grandTotal - upi - card).clamp(0.0, grandTotal);
      _cashController.text = (rem > 0)
          ? (rem == rem.roundToDouble()
              ? rem.toStringAsFixed(0)
              : rem.toStringAsFixed(2))
          : '0';

      if (_paymentMethod != 'Split') {
        _paymentMethod = (upi > 0 && rem > 0) ? 'Split' : (upi > 0 ? 'UPI' : 'Cash');
      }
    } else if (sourceField == 'card') {
      double card = double.tryParse(_cardController.text.trim()) ?? 0.0;
      final upi = double.tryParse(_upiController.text.trim()) ?? 0.0;
      final maxAllowed = (grandTotal - upi).clamp(0.0, grandTotal);

      if (card > maxAllowed) {
        card = maxAllowed;
        _cardController.text = (card == card.roundToDouble())
            ? card.toStringAsFixed(0)
            : card.toStringAsFixed(2);
        _cardController.selection = TextSelection.fromPosition(
          TextPosition(offset: _cardController.text.length),
        );
        _showMaxExceededSnackBar();
      }

      final rem = (grandTotal - card - upi).clamp(0.0, grandTotal);
      _cashController.text = (rem > 0)
          ? (rem == rem.roundToDouble()
              ? rem.toStringAsFixed(0)
              : rem.toStringAsFixed(2))
          : '0';

      if (_paymentMethod != 'Split') {
        _paymentMethod = (card > 0 && (rem > 0 || upi > 0)) ? 'Split' : (card > 0 ? 'Card' : 'Cash');
      }
    } else if (sourceField == 'cash') {
      double cash = double.tryParse(_cashController.text.trim()) ?? 0.0;
      final upi = double.tryParse(_upiController.text.trim()) ?? 0.0;
      final card = double.tryParse(_cardController.text.trim()) ?? 0.0;
      final maxAllowed = (grandTotal - card).clamp(0.0, grandTotal);

      if (cash > maxAllowed) {
        cash = maxAllowed;
        _cashController.text = (cash == cash.roundToDouble())
            ? cash.toStringAsFixed(0)
            : cash.toStringAsFixed(2);
        _cashController.selection = TextSelection.fromPosition(
          TextPosition(offset: _cashController.text.length),
        );
        _showMaxExceededSnackBar();
      }

      final rem = (grandTotal - cash - card).clamp(0.0, grandTotal);
      _upiController.text = (rem > 0)
          ? (rem == rem.roundToDouble()
              ? rem.toStringAsFixed(0)
              : rem.toStringAsFixed(2))
          : '0';

      if (_paymentMethod != 'Split') {
        _paymentMethod = (cash > 0 && rem > 0) ? 'Split' : (cash > 0 ? 'Cash' : 'UPI');
      }
    }

    _updatePaymentMethodFromAmounts();

    void update() {}
    setState(update);
    setModalState?.call(update);
  }

  void _updatePaymentMethodFromAmounts() {
    final cash = double.tryParse(_cashController.text.trim()) ?? 0.0;
    final upi = double.tryParse(_upiController.text.trim()) ?? 0.0;
    final card = double.tryParse(_cardController.text.trim()) ?? 0.0;

    int nonZero = 0;
    if (cash > 0) nonZero++;
    if (upi > 0) nonZero++;
    if (card > 0) nonZero++;

    if (nonZero > 1) {
      _paymentMethod = 'Split';
    } else if (nonZero == 1 && _paymentMethod != 'Split') {
      if (cash > 0) _paymentMethod = 'Cash';
      if (upi > 0) _paymentMethod = 'UPI';
      if (card > 0) _paymentMethod = 'Card';
    }
  }

  double get _totalEntered {
    final cash = double.tryParse(_cashController.text.trim()) ?? 0.0;
    final upi = double.tryParse(_upiController.text.trim()) ?? 0.0;
    final card = double.tryParse(_cardController.text.trim()) ?? 0.0;
    return cash + upi + card;
  }

  double _getRemainderExcluding(TextEditingController excluded) {
    final grandTotal = _billingManager.grandTotal;
    double other = 0.0;
    if (excluded != _cashController) {
      other += double.tryParse(_cashController.text.trim()) ?? 0.0;
    }
    if (excluded != _upiController) {
      other += double.tryParse(_upiController.text.trim()) ?? 0.0;
    }
    if (excluded != _cardController) {
      other += double.tryParse(_cardController.text.trim()) ?? 0.0;
    }
    final rem = grandTotal - other;
    return rem > 0 ? rem : 0.0;
  }

  void _fillRemainingInto(
    TextEditingController targetController,
    StateSetter? setModalState,
  ) {
    final rem = _getRemainderExcluding(targetController);
    if (rem > 0) {
      targetController.text = (rem == rem.roundToDouble())
          ? rem.toStringAsFixed(0)
          : rem.toStringAsFixed(2);
      _updatePaymentMethodFromAmounts();
      setState(() {});
      setModalState?.call(() {});
    }
  }

  void _clearBillState() {
    _customerNameController.clear();
    _customerPhoneController.clear();
    _discountController.clear();
    _cashController.clear();
    _upiController.clear();
    _cardController.clear();
    _paymentMethod = 'Cash';
  }

  void _onOrderPressed(BuildContext sheetContext, {required bool isBottomSheet}) {
    if (_billingManager.cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one item to bill!'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final nameController =
        TextEditingController(text: _customerNameController.text.trim());
    final phoneController =
        TextEditingController(text: _customerPhoneController.text.trim());
    final addressController = TextEditingController();

    showDialog(
      context: sheetContext,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFED7AA)),
                ),
                child: const Icon(
                  Icons.delivery_dining_rounded,
                  color: Color(0xFFEA580C),
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Delivery Order Details',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    SizedBox(height: 1),
                    Text(
                      'Enter customer place & address',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.black54,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: 'Customer Name',
                    hintText: 'e.g. Rahul',
                    prefixIcon: const Icon(Icons.person_outline, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: 'Phone Number',
                    hintText: 'e.g. 9876543210',
                    prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: addressController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: 'Place / Address',
                    hintText: 'e.g. Beach Road, Ponnani / House No.',
                    prefixIcon: const Icon(Icons.location_on_outlined, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Bill:',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '₹${_billingManager.grandTotal.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFC2410C),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFEA580C),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.receipt_long_rounded, size: 18),
              label: const Text(
                'Generate Bill',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              onPressed: () async {
                final confirmed = await _confirmGenerateBillDialog(dialogCtx);
                if (!confirmed || !dialogCtx.mounted) return;

                final customerName = nameController.text.trim().isEmpty
                    ? 'Delivery Customer'
                    : nameController.text.trim();
                final customerPhone = phoneController.text.trim();
                final customerAddress = addressController.text.trim();

                Navigator.pop(dialogCtx); // close dialog

                if (isBottomSheet && sheetContext.mounted && Navigator.canPop(sheetContext)) {
                  Navigator.pop(sheetContext); // close bottomsheet
                }

                // 1. Save to Draft Orders (Delivery Orders Tab) — NOT added to history!
                final draftOrder = _billingManager.saveCurrentCartAsDraft(
                  customerName: customerName,
                  customerPhone: customerPhone,
                  customerAddress: customerAddress,
                  note: customerAddress,
                  type: 'order',
                  orderType: 'Delivery',
                  clearCartAfter: true,
                );

                _clearBillState();
                setState(() {});

                // 2. Generate preview invoice object (for viewing/printing receipt popup)
                final previewInvoice = Invoice(
                  id: draftOrder.id,
                  dateTime: draftOrder.dateTime,
                  customerName: draftOrder.customerName,
                  customerPhone: draftOrder.customerPhone,
                  customerAddress: draftOrder.customerAddress,
                  items: draftOrder.items,
                  subtotal: draftOrder.subtotal,
                  discount: draftOrder.discount,
                  grandTotal: draftOrder.grandTotal,
                  paymentMethod: _paymentMethod,
                  orderType: 'Delivery',
                );

                // 3. Show Bill Receipt popup
                showDialog(
                  context: this.context,
                  barrierDismissible: false,
                  builder: (ctx) => BillReceiptDialog(invoice: previewInvoice),
                );
              },
            ),
          ],
        );
      },
    );
  }

  Future<bool> _confirmGenerateBillDialog(BuildContext dialogContext) async {
    final result = await showDialog<bool>(
      context: dialogContext,
      builder: (ctx) => AlertDialog(
        title: const Text('Generate Bill?'),
        content: const Text('Are you sure you want to generate this bill?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.teal),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Invoice? _onGenerateBill({
    String orderType = '',
    bool saveToDraftOrders = false,
  }) {
    if (_billingManager.cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one item to bill!'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return null;
    }

    // --- Delivery Order: save to draft only, return preview invoice for popup (NOT in history) ---
    // Real invoice in history is added only when delivery status is marked "Delivered" from Draft screen
    if (saveToDraftOrders || orderType.toLowerCase() == 'delivery') {
      final draft = _billingManager.saveCurrentCartAsDraft(
        customerName: _customerNameController.text,
        customerPhone: _customerPhoneController.text,
        type: 'order',
        orderType: orderType.isEmpty ? 'Delivery' : orderType,
        note: 'Delivery Order',
        clearCartAfter: true, // clear cart after saving to draft
      );
      // Reset bill fields
      _clearBillState();
      setState(() {});

      // Return preview invoice so the popup dialog can be shown immediately!
      return Invoice(
        id: draft.id,
        dateTime: draft.dateTime,
        customerName: draft.customerName,
        customerPhone: draft.customerPhone,
        items: draft.items,
        subtotal: draft.subtotal,
        discount: draft.discount,
        grandTotal: draft.grandTotal,
        paymentMethod: _paymentMethod,
        orderType: 'Delivery',
      );
    }

    final grandTotal = _billingManager.grandTotal;
    double cash = double.tryParse(_cashController.text.trim()) ?? 0.0;
    double upi = double.tryParse(_upiController.text.trim()) ?? 0.0;
    double card = double.tryParse(_cardController.text.trim()) ?? 0.0;

    // Fallback if user didn't enter anything in any payment box
    if (cash == 0 && upi == 0 && card == 0) {
      if (_paymentMethod == 'UPI') {
        upi = grandTotal;
      } else if (_paymentMethod == 'Card') {
        card = grandTotal;
      } else {
        cash = grandTotal;
      }
    }

    final totalPaid = cash + upi + card;

    if (totalPaid < (grandTotal - 0.01)) {
      final remaining = grandTotal - totalPaid;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Payment incomplete! Remaining to pay: ₹${remaining.toStringAsFixed(2)}',
          ),
          backgroundColor: Colors.redAccent.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return null;
    }

    int nonZero = 0;
    if (cash > 0) nonZero++;
    if (upi > 0) nonZero++;
    if (card > 0) nonZero++;

    // Validation: payment cannot exceed total bill amount under ANY circumstance
    if (totalPaid > (grandTotal + 0.01)) {
      final excess = totalPaid - grandTotal;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Total bill (₹${grandTotal.toStringAsFixed(2)})-നേക്കാൾ കൂടുതൽ നൽകാൻ കഴിയില്ല! (Exceeds by ₹${excess.toStringAsFixed(2)})',
          ),
          backgroundColor: Colors.redAccent.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return null;
    }

    String finalMethod = _paymentMethod;
    if (nonZero > 1) {
      finalMethod = 'Split';
    } else if (cash > 0 && upi == 0 && card == 0) {
      finalMethod = 'Cash';
    } else if (upi > 0 && cash == 0 && card == 0) {
      finalMethod = 'UPI';
    } else if (card > 0 && cash == 0 && upi == 0) {
      finalMethod = 'Card';
    }

    // If extra cash tendered, clamp the stored cash so revenue matches total
    double recordedCash = cash;
    if (totalPaid > grandTotal && cash > 0) {
      recordedCash = (grandTotal - (upi + card)).clamp(0.0, double.infinity);
    }

    final invoice = _billingManager.checkout(
      customerName: _customerNameController.text,
      customerPhone: _customerPhoneController.text,
      paymentMethod: finalMethod,
      cashAmount: recordedCash,
      upiAmount: upi,
      cardAmount: card,
      orderType: orderType,
    );

    // Reset bill fields
    _clearBillState();
    setState(() {});

    return invoice;
  }


  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 850;

    return ListenableBuilder(
      listenable: _billingManager,
      builder: (context, _) {
        final allProducts = _billingManager.products;
        final categories = [
          'All',
          ...allProducts.map((p) => p.category).toSet().toList(),
        ];

        // Filter products
        final filteredProducts = allProducts.where((p) {
          final matchesCategory =
              _selectedCategory == 'All' || p.category == _selectedCategory;
          final matchesQuery =
              _searchQuery.isEmpty ||
              p.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              p.code.toLowerCase().contains(_searchQuery.toLowerCase());
          return matchesCategory && matchesQuery;
        }).toList();

        final catalogWidget = _buildCatalogSection(
          context,
          filteredProducts,
          categories,
        );
        final cartWidget = _buildCartSection(context);

        return Scaffold(
          primary: false,
          backgroundColor: const Color(0xFFF8FAFC),
          body: isDesktop
              ? Row(
                  children: [
                    Expanded(flex: 3, child: catalogWidget),
                    const VerticalDivider(width: 1),
                    Expanded(flex: 2, child: cartWidget),
                  ],
                )
              : Stack(
                  children: [
                    catalogWidget,
                    // Mobile Cart Bottom Bar (Positioned directly touching top of bottom bar)
                    if (_billingManager.cart.isNotEmpty)
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 0,
                        child: SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _buildMobileCartBottomBar(context),
                          ),
                        ),
                      ),
                  ],
                ),
        );
      },
    );
  }

  // --- Left Catalog / Search Section ---
  Widget _buildCatalogSection(
    BuildContext context,
    List<Product> products,
    List<String> categories,
  ) {
    final isDesktop = MediaQuery.of(context).size.width >= 850;

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        // Top Search Bar & Category Filter
        // Top Search Bar & Category Filter
        SliverToBoxAdapter(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade200, width: 0.8),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Row: Categories Title & View Toggle
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.teal.shade50,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.grid_view_rounded,
                            size: 20,
                            color: Colors.teal.shade800,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Text(
                          'Categoriessss',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: Colors.teal.shade900,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ],
                    ),
                    // Grid / List View Toggle Switcher
                    Container(
                      height: 34,
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => setState(() => _isGridView = true),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _isGridView
                                    ? Colors.teal.shade800
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(6),
                                boxShadow: _isGridView
                                    ? [
                                        BoxShadow(
                                          color: Colors.teal.withValues(
                                            alpha: 0.25,
                                          ),
                                          blurRadius: 4,
                                          offset: const Offset(0, 1),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Icon(
                                Icons.grid_view_rounded,
                                size: 16,
                                color: _isGridView
                                    ? Colors.white
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => setState(() => _isGridView = false),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: !_isGridView
                                    ? Colors.teal.shade800
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(6),
                                boxShadow: !_isGridView
                                    ? [
                                        BoxShadow(
                                          color: Colors.teal.withValues(
                                            alpha: 0.25,
                                          ),
                                          blurRadius: 4,
                                          offset: const Offset(0, 1),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Icon(
                                Icons.view_list_rounded,
                                size: 16,
                                color: !_isGridView
                                    ? Colors.white
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Categories Horizontal List with Icons
                SizedBox(
                  height: 35,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: categories.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 7),
                    itemBuilder: (context, index) {
                      final cat = categories[index];
                      final isSelected = _selectedCategory == cat;
                      final icon = _getCategoryIcon(cat);
                      return InkWell(
                        borderRadius: BorderRadius.circular(7),
                        onTap: () => setState(() => _selectedCategory = cat),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: EdgeInsets.symmetric(
                            horizontal: cat == 'All' ? 9 : 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            gradient: isSelected
                                ? const LinearGradient(
                                    colors: [
                                      Color(0xFF00695C),
                                      Color(0xFF004D40),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  )
                                : null,
                            color: isSelected ? null : Colors.white,
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFF004D40)
                                  : const Color(0xFF94A3B8),
                              width: isSelected ? 1.5 : 1.2,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: Colors.teal.withValues(
                                        alpha: 0.32,
                                      ),
                                      blurRadius: 4,
                                      offset: const Offset(0, 1.5),
                                    ),
                                  ]
                                : [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.04,
                                      ),
                                      blurRadius: 3,
                                      offset: const Offset(0, 1),
                                    ),
                                  ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                icon,
                                size: 15.5,
                                color: isSelected
                                    ? Colors.white
                                    : const Color(0xFF00695C),
                              ),
                              const SizedBox(width: 5.5),
                              Text(
                                cat,
                                style: TextStyle(
                                  color: isSelected
                                      ? Colors.white
                                      : const Color(0xFF0F172A),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                  letterSpacing: -0.1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),

        // Items Header Row with Search Bar directly in line with Items
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Items Title & Count Badge
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Items',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0F172A),
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: Text(
                        '${products.length}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: Colors.teal.shade900,
                        ),
                      ),
                    ),
                    if (_selectedCategory != 'All') ...[
                      const SizedBox(width: 6),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => setState(() => _selectedCategory = 'All'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.teal.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.teal.shade300),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _selectedCategory,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.teal.shade900,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.close_rounded,
                                size: 12,
                                color: Colors.teal.shade800,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(width: 10),

                // Search Bar directly in line with Items
                SizedBox(
                  width: isDesktop ? 270 : 195,
                  height: 38,
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocus,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Searchss items...',
                      hintStyle: const TextStyle(
                        color: Colors.black54,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: Colors.black,
                      ),
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 38,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              padding: EdgeInsets.zero,
                              icon: const Icon(
                                Icons.clear_rounded,
                                size: 18,
                                color: Colors.black,
                              ),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 0,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(
                          color: Colors.black,
                          width: 1.5,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(
                          color: Colors.black,
                          width: 1.5,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(
                          color: Colors.black,
                          width: 2.0,
                        ),
                      ),
                    ),
                    onChanged: (val) => setState(() => _searchQuery = val),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Product Catalog Grid or List
        if (products.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Container(
              color: const Color(0xFFF8FAFC),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.teal.shade50,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.teal.shade100),
                      ),
                      child: Icon(
                        Icons.inventory_2_outlined,
                        size: 46,
                        color: Colors.teal.shade700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _searchQuery.isEmpty
                          ? 'No items in menu yet'
                          : 'No items found for "$_searchQuery"',
                      style: const TextStyle(
                        fontSize: 16.5,
                        color: Color(0xFF0F172A),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _searchQuery.isEmpty
                          ? 'Get started by adding your first product'
                          : 'Try searching with a different keyword or category',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(
                        _searchQuery.isEmpty
                            ? 'Add First Item'
                            : 'Add This Item Now',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.teal.shade800,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (ctx) => const AddEditProductDialog(),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          )
        else if (_isGridView)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisExtent: 265,
                crossAxisSpacing: 11,
                mainAxisSpacing: 11,
              ),
              delegate: SliverChildBuilderDelegate((context, index) {
                final product = products[index];
                return _buildProductCard(context, product);
              }, childCount: products.length),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            sliver: SliverList.separated(
              itemCount: products.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final product = products[index];
                return _buildProductListItem(context, product);
              },
            ),
          ),

        // Bottom space so floating bottom bar & mobile cart bar don't obscure last items
        SliverToBoxAdapter(
          child: SizedBox(
            height: !isDesktop
                ? (_billingManager.cart.isNotEmpty ? 150 : 80)
                : 24,
          ),
        ),
      ],
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'all':
        return Icons.apps_rounded;
      case 'avil milk':
        return Icons.local_drink_rounded;
      case 'juice':
        return Icons.local_bar_rounded;
      case 'shakes':
      case 'shake':
        return Icons.icecream_rounded;
      case 'mojitos':
      case 'mojito':
        return Icons.wine_bar_rounded;
      case 'snacks':
      case 'snack':
        return Icons.fastfood_rounded;
      case 'ice cream':
        return Icons.icecream_outlined;
      case 'beverages':
      case 'coffee':
      case 'tea':
        return Icons.coffee_rounded;
      case 'falooda':
        return Icons.ramen_dining_rounded;
      default:
        return Icons.restaurant_menu_rounded;
    }
  }

  Widget _buildProductCard(BuildContext context, Product product) {
    final cartItemIndex = _billingManager.cart.indexWhere(
      (it) => it.product.id == product.id,
    );
    final inCart = cartItemIndex != -1;
    final qtyInCart = inCart ? _billingManager.cart[cartItemIndex].quantity : 0;
    final hasImage =
        product.imagePath != null && File(product.imagePath!).existsSync();

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: inCart ? Colors.teal.shade700 : const Color(0xFFE2E8F0),
          width: inCart ? 2 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: inCart
                ? Colors.teal.withValues(alpha: 0.2)
                : Colors.black.withValues(alpha: 0.05),
            blurRadius: inCart ? 12 : 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7.2),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              if (!inCart) {
                _billingManager.addToCart(product);
              } else {
                _billingManager.incrementQuantity(product.id);
              }
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Image or Category Icon Graphic
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      hasImage
                          ? Image.file(
                              File(product.imagePath!),
                              width: double.infinity,
                              height: double.infinity,
                              fit: BoxFit.fill,
                            )
                          : Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.teal.shade50,
                                    const Color(0xFFE0F2F1),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.teal.withValues(
                                          alpha: 0.12,
                                        ),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    _getCategoryIcon(product.category),
                                    size: 32,
                                    color: Colors.teal.shade700,
                                  ),
                                ),
                              ),
                            ),
                      // Code Badge
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: const [
                              BoxShadow(color: Colors.black26, blurRadius: 4),
                            ],
                          ),
                          child: Text(
                            '#${product.code}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ),
                      // In Cart Pill
                      if (inCart)
                        Positioned(
                          top: 7,
                          right: 7,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.teal.shade600,
                                  Colors.teal.shade800,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.teal.withValues(alpha: 0.35),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1.5),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.check,
                                  size: 10,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '${qtyInCart.toInt()} in bill',
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Bottom Content
                Padding(
                  padding: const EdgeInsets.fromLTRB(11, 8, 11, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Category Tag
                      Text(
                        product.category.toUpperCase(),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                          color: Colors.teal.shade800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      // Product Name
                      Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15.5,
                          color: Color(0xFF0F172A),
                          height: 1.2,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Price & Action Button
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Price inside transparent black container
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6.5,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  '₹${product.price.toStringAsFixed(product.price % 1 == 0 ? 0 : 2)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13,
                                    letterSpacing: -0.2,
                                    color: Colors.white,
                                  ),
                                ),
                                if (product.unit.isNotEmpty) ...[
                                  const SizedBox(width: 2),
                                  Text(
                                    '/${product.unit}',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white.withValues(
                                        alpha: 0.85,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          // Stepper or Add button
                          if (inCart)
                            Container(
                              height: 28,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF0F766E),
                                    Color(0xFF115E59),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.teal.withValues(alpha: 0.3),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1.5),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: () {
                                      _billingManager.decrementQuantity(
                                        product.id,
                                      );
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 5,
                                      ),
                                      child: Icon(
                                        Icons.remove,
                                        size: 13,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    child: Text(
                                      '${qtyInCart.toInt()}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: () {
                                      _billingManager.incrementQuantity(
                                        product.id,
                                      );
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 5,
                                      ),
                                      child: Icon(
                                        Icons.add,
                                        size: 13,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.teal.shade600,
                                    Colors.teal.shade800,
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.teal.withValues(alpha: 0.3),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1.5),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.add_rounded,
                                size: 17,
                                color: Colors.white,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProductListItem(BuildContext context, Product product) {
    final cartItemIndex = _billingManager.cart.indexWhere(
      (it) => it.product.id == product.id,
    );
    final inCart = cartItemIndex != -1;
    final qtyInCart = inCart ? _billingManager.cart[cartItemIndex].quantity : 0;
    final hasImage =
        product.imagePath != null && File(product.imagePath!).existsSync();

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: inCart ? Colors.teal.shade700 : const Color(0xFFE2E8F0),
          width: inCart ? 2 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: inCart
                ? Colors.teal.withValues(alpha: 0.18)
                : Colors.black.withValues(alpha: 0.04),
            blurRadius: inCart ? 10 : 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            if (!inCart) {
              _billingManager.addToCart(product);
            } else {
              _billingManager.incrementQuantity(product.id);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                // Product Image or Category Icon Graphic
                ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: SizedBox(
                    width: 82,
                    height: 82,
                    child: hasImage
                        ? Image.file(
                            File(product.imagePath!),
                            width: 82,
                            height: 82,
                            fit: BoxFit.fill,
                          )
                        : Container(
                            color: Colors.teal.shade50,
                            child: Center(
                              child: Icon(
                                _getCategoryIcon(product.category),
                                size: 38,
                                color: Colors.teal.shade700,
                              ),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 14),

                // Name, Category, Price
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          if (product.code.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '#${product.code}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              product.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.2,
                                color: inCart
                                    ? Colors.teal.shade900
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        product.category.toUpperCase(),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.teal.shade800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6.5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '₹${product.price.toStringAsFixed(product.price % 1 == 0 ? 0 : 2)}',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                            if (product.unit.isNotEmpty) ...[
                              Text(
                                ' / ${product.unit}',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),

                // Cart Quantity Stepper or Add Button
                if (inCart)
                  Container(
                    height: 36,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0F766E), Color(0xFF115E59)],
                      ),
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.teal.withValues(alpha: 0.3),
                          blurRadius: 5,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            _billingManager.decrementQuantity(product.id);
                          },
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            child: Icon(
                              Icons.remove,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            '${qtyInCart.toInt()}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            _billingManager.incrementQuantity(product.id);
                          },
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            child: Icon(
                              Icons.add,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.teal.shade600, Colors.teal.shade800],
                      ),
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.teal.withValues(alpha: 0.25),
                          blurRadius: 5,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded, size: 17, color: Colors.white),
                        SizedBox(width: 4),
                        Text(
                          'Add',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- Cart Item Row ---
  Widget _buildCartItemTile(BuildContext context, CartItem item) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          if (item.product.imagePath != null &&
              File(item.product.imagePath!).existsSync()) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.file(
                File(item.product.imagePath!),
                width: 34,
                height: 34,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.product.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    color: Colors.black,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '₹${item.customPrice.toStringAsFixed(0)}${item.product.unit.isNotEmpty ? ' / ${item.product.unit}' : ''}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          // Qty Buttons
          Row(
            children: [
              InkWell(
                onTap: () => _billingManager.decrementQuantity(item.product.id),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(Icons.remove, size: 16),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '${item.quantity.toInt()}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    color: Colors.black,
                  ),
                ),
              ),
              InkWell(
                onTap: () => _billingManager.incrementQuantity(item.product.id),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(Icons.add, size: 16),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          // Line Total
          SizedBox(
            width: 65,
            child: Text(
              '₹${item.totalPrice.toStringAsFixed(2)}',
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 14,
                color: Colors.black,
              ),
            ),
          ),
          // Remove Button (Red Color X)
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 20, color: Colors.red),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            tooltip: 'Remove Item',
            onPressed: () => _billingManager.removeFromCart(item.product.id),
          ),
        ],
      ),
    );
  }

  // --- Right Cart / Bill Section ---
  Widget _buildCartSection(
    BuildContext context, {
    bool isBottomSheet = false,
    StateSetter? setModalState,
  }) {
    return ListenableBuilder(
      listenable: _billingManager,
      builder: (context, _) {
        final cart = _billingManager.cart;

        return Container(
          color: Colors.white,
          child: Column(
            mainAxisSize: isBottomSheet ? MainAxisSize.min : MainAxisSize.max,
            children: [
              // Cart Header
              Container(
                padding: EdgeInsets.fromLTRB(16, isBottomSheet ? 8 : 12, 16, 8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  border: Border(
                    bottom: BorderSide(color: Colors.grey.shade200),
                  ),
                ),
                child: Column(
                  children: [
                    if (isBottomSheet) ...[
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ],
                    if (_billingManager.editingDeliveryOrder != null) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF7ED),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFED7AA)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.delivery_dining_rounded,
                                size: 16, color: Color(0xFFEA580C)),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Editing Delivery #${_billingManager.editingDeliveryOrder!.id} (${_billingManager.editingDeliveryOrder!.customerName})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                  color: Color(0xFFC2410C),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            InkWell(
                              onTap: () {
                                _billingManager.cancelEditingDeliveryOrder();
                                _clearBillState();
                              },
                              child: const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 4),
                                child: Text(
                                  'Cancel',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.redAccent,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.shopping_bag_outlined,
                              color: Colors.teal,
                              size: 19,
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'Current Bill',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15.5,
                                color: Colors.black,
                              ),
                            ),
                            if (cart.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Badge.count(
                                count: cart.length,
                                backgroundColor: Colors.teal,
                              ),
                            ],
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (cart.isNotEmpty) ...[
                              // Hold Button with background container
                              Material(
                                color: Colors.transparent,
                                child: Ink(
                                  decoration: BoxDecoration(
                                    color: Colors.teal.shade700,
                                    borderRadius: BorderRadius.circular(8),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.teal.withValues(
                                          alpha: 0.25,
                                        ),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1.5),
                                      ),
                                    ],
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: () {
                                      final draft = _billingManager
                                          .saveCurrentCartAsDraft(
                                            customerName:
                                                _customerNameController.text,
                                            customerPhone:
                                                _customerPhoneController.text,
                                          );
                                      _clearBillState();
                                      if (isBottomSheet &&
                                          Navigator.canPop(context)) {
                                        Navigator.pop(context);
                                      }
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Bill saved to Draft (${draft.id})!',
                                          ),
                                          backgroundColor: Colors.teal.shade800,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      child: const Text(
                                        'Hold',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12.5,
                                          letterSpacing: 0.2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.red.shade700,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 16,
                                ),
                                label: const Text(
                                  'Clear',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12.5,
                                  ),
                                ),
                                onPressed: () {
                                  _billingManager.clearCart();
                                  _clearBillState();
                                  setState(() {});
                                },
                              ),
                            ],
                            if (isBottomSheet) ...[
                              const SizedBox(width: 4),
                              IconButton(
                                icon: const Icon(
                                  Icons.close,
                                  size: 20,
                                  color: Colors.black87,
                                ),
                                tooltip: 'Close',
                                onPressed: () {
                                  if (Navigator.canPop(context)) {
                                    Navigator.pop(context);
                                  }
                                },
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Cart Items List
              if (cart.isEmpty)
                isBottomSheet
                    ? Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 24,
                          horizontal: 16,
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.shopping_bag_outlined,
                                size: 48,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'No items in bill yet',
                                style: TextStyle(
                                  color: Colors.black87,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Tap any item from the menu to add',
                                style: TextStyle(
                                  color: Colors.black54,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 14),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.teal,
                                  side: BorderSide(color: Colors.teal.shade300),
                                ),
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  size: 16,
                                ),
                                label: const Text('Add Items from Menu'),
                                onPressed: () {
                                  if (Navigator.canPop(context)) {
                                    Navigator.pop(context);
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      )
                    : Expanded(
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.shopping_bag_outlined,
                                size: 54,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'No items in bill yet',
                                style: TextStyle(
                                  color: Colors.black87,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Tap any item from the menu to add',
                                style: TextStyle(
                                  color: Colors.black54,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
              else
                isBottomSheet
                    ? Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.all(12),
                          itemCount: cart.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) =>
                              _buildCartItemTile(context, cart[index]),
                        ),
                      )
                    : Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: cart.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) =>
                              _buildCartItemTile(context, cart[index]),
                        ),
                      ),

              // Bill Summary & Checkout Form
              if (cart.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        offset: const Offset(0, -3),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                      // Customer name & phone
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _customerNameController,
                              decoration: const InputDecoration(
                                isDense: true,
                                hintText: 'Customer Name (Optional)',
                                prefixIcon: Icon(
                                  Icons.person_outline,
                                  size: 18,
                                ),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _customerPhoneController,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                isDense: true,
                                hintText: 'Phone No',
                                prefixIcon: Icon(
                                  Icons.phone_outlined,
                                  size: 18,
                                ),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Subtotal & Discount row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Subtotal:',
                            style: TextStyle(
                              color: Colors.black87,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            '₹${_billingManager.subtotal.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                              color: Colors.black,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Discount input
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Discount (₹):',
                            style: TextStyle(
                              color: Colors.black87,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                          SizedBox(
                            width: 90,
                            height: 32,
                            child: TextField(
                              controller: _discountController,
                              keyboardType: TextInputType.number,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                              decoration: const InputDecoration(
                                hintText: '0.00',
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 6,
                                ),
                              ),
                              onChanged: (val) {
                                final d = double.tryParse(val) ?? 0.0;
                                _billingManager.setDiscount(d);
                                _syncPaymentControllers();
                                setModalState?.call(() {});
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Grand Total Banner
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.teal.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.teal.shade300,
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Grand Total',
                              style: TextStyle(
                                color: Colors.black87,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '₹${_billingManager.grandTotal.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: Colors.teal.shade900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Payment Mode & Split Inputs (Cash, GPay, Card)
                      _buildPaymentSection(setModalState),
                      const SizedBox(height: 10),

                      if (_billingManager.editingDeliveryOrder != null) ...[
                        Row(
                          children: [
                            // Cancel Editing button
                            Expanded(
                              flex: 1,
                              child: SizedBox(
                                height: 46,
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.redAccent,
                                    side: const BorderSide(
                                        color: Colors.redAccent),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: () {
                                    _billingManager.cancelEditingDeliveryOrder();
                                    _clearBillState();
                                    if (isBottomSheet &&
                                        Navigator.canPop(context)) {
                                      Navigator.pop(context);
                                    }
                                  },
                                  child: const Text(
                                    'Cancel',
                                    style: TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Update & Save Order (Add & Continue)
                            Expanded(
                              flex: 3,
                              child: SizedBox(
                                height: 46,
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFFEA580C),
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: const Icon(Icons.check_circle_rounded,
                                      size: 19),
                                  label: const Text(
                                    'Update & Save Order',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  onPressed: () {
                                    if (_billingManager.cart.isEmpty) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Cart cannot be empty!'),
                                          backgroundColor: Colors.redAccent,
                                        ),
                                      );
                                      return;
                                    }

                                    final orderId = _billingManager
                                        .editingDeliveryOrder!.id;
                                    _billingManager.saveEditingDeliveryOrder();

                                    _clearBillState();

                                    if (isBottomSheet &&
                                        Navigator.canPop(context)) {
                                      Navigator.pop(context);
                                    }

                                    ScaffoldMessenger.of(this.context)
                                        .showSnackBar(
                                      SnackBar(
                                        content: Row(
                                          children: [
                                            const Icon(
                                                Icons.check_circle_rounded,
                                                color: Colors.white,
                                                size: 18),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'Delivery Order #$orderId updated directly! ✓',
                                              ),
                                            ),
                                          ],
                                        ),
                                        backgroundColor:
                                            const Color(0xFFEA580C),
                                        behavior: SnackBarBehavior.floating,
                                        duration: const Duration(seconds: 3),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        // Action Buttons: Order on Left & Generate Bill on Right
                        Row(
                          children: [
                            // Order Container Button
                            Expanded(
                              flex: 2,
                              child: SizedBox(
                                height: 44,
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFFEA580C),
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: const Icon(Icons.receipt_long_rounded,
                                      size: 18),
                                  label: const Text(
                                    'Order',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  onPressed: () {
                                    _onOrderPressed(
                                      context,
                                      isBottomSheet: isBottomSheet,
                                    );
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Generate Bill Button
                            Expanded(
                              flex: 3,
                              child: SizedBox(
                                height: 44,
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.teal,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: const Icon(Icons.print_outlined,
                                      size: 18),
                                  label: const Text(
                                    'Generate Bill',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  onPressed: () async {
                                    final confirmed =
                                        await _confirmGenerateBillDialog(
                                      context,
                                    );
                                    if (!confirmed || !mounted) return;

                                    final invoice = _onGenerateBill();
                                    if (invoice != null) {
                                      if (isBottomSheet &&
                                          context.mounted &&
                                          Navigator.canPop(context)) {
                                        Navigator.pop(context);
                                      }
                                      if (!this.context.mounted) return;
                                      showDialog(
                                        context: this.context,
                                        barrierDismissible: false,
                                        builder: (ctx) => BillReceiptDialog(
                                            invoice: invoice),
                                      );
                                    }
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              ],
            ],
          ),
        );
      },
    );
  }

  // --- Payment Section with Cash, GPay, Card Typing & Status ---
  Widget _buildPaymentSection(StateSetter? setModalState) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Mode Selector Chips
        Row(
          children: [
            const Text(
              'Pay Mode: ',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildModeChip('Cash', Icons.payments_outlined, const Color(0xFF059669), setModalState),
                    const SizedBox(width: 4),
                    _buildModeChip('UPI', Icons.qr_code_2, Colors.purple.shade700, setModalState, labelOverride: 'GPay'),
                    const SizedBox(width: 4),
                    _buildModeChip('Card', Icons.credit_card, Colors.blue.shade700, setModalState),
                    const SizedBox(width: 4),
                    _buildModeChip('Split', Icons.call_split_rounded, Colors.orange.shade800, setModalState),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Three Amount Input Cards: Cash, GPay, Card
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildPaymentInputCard(
                title: 'Cash',
                icon: Icons.payments_outlined,
                color: const Color(0xFF059669),
                controller: _cashController,
                inputFormatters: [
                  _MaxAmountFormatter(
                    getMax: () {
                      final grandTotal = _billingManager.grandTotal;
                      final card = double.tryParse(_cardController.text.trim()) ?? 0.0;
                      return (grandTotal - card).clamp(0.0, grandTotal);
                    },
                    onExceeded: _showMaxExceededSnackBar,
                  ),
                ],
                onChanged: () => _onPaymentFieldChanged('cash', setModalState),
                onFillRemainder: () => _fillRemainingInto(_cashController, setModalState),
                showFillChip: _cashController.text.trim().isEmpty ||
                    (double.tryParse(_cashController.text.trim()) ?? 0) == 0,
                remainderAmount: _getRemainderExcluding(_cashController),
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: _buildPaymentInputCard(
                title: 'GPay',
                icon: Icons.qr_code_2,
                color: Colors.purple.shade700,
                controller: _upiController,
                inputFormatters: [
                  _MaxAmountFormatter(
                    getMax: () {
                      final grandTotal = _billingManager.grandTotal;
                      final card = double.tryParse(_cardController.text.trim()) ?? 0.0;
                      return (grandTotal - card).clamp(0.0, grandTotal);
                    },
                    onExceeded: _showMaxExceededSnackBar,
                  ),
                ],
                onChanged: () => _onPaymentFieldChanged('upi', setModalState),
                onFillRemainder: () => _fillRemainingInto(_upiController, setModalState),
                showFillChip: _upiController.text.trim().isEmpty ||
                    (double.tryParse(_upiController.text.trim()) ?? 0) == 0,
                remainderAmount: _getRemainderExcluding(_upiController),
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: _buildPaymentInputCard(
                title: 'Card',
                icon: Icons.credit_card,
                color: Colors.blue.shade700,
                controller: _cardController,
                inputFormatters: [
                  _MaxAmountFormatter(
                    getMax: () {
                      final grandTotal = _billingManager.grandTotal;
                      final upi = double.tryParse(_upiController.text.trim()) ?? 0.0;
                      return (grandTotal - upi).clamp(0.0, grandTotal);
                    },
                    onExceeded: _showMaxExceededSnackBar,
                  ),
                ],
                onChanged: () => _onPaymentFieldChanged('card', setModalState),
                onFillRemainder: () => _fillRemainingInto(_cardController, setModalState),
                showFillChip: _cardController.text.trim().isEmpty ||
                    (double.tryParse(_cardController.text.trim()) ?? 0) == 0,
                remainderAmount: _getRemainderExcluding(_cardController),
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),

        // Real-time Status / Remainder / Change bar
        _buildPaymentStatusBar(),
      ],
    );
  }

  Widget _buildModeChip(
    String method,
    IconData icon,
    Color color,
    StateSetter? setModalState, {
    String? labelOverride,
  }) {
    final isSelected = _paymentMethod.toLowerCase() == method.toLowerCase();
    return InkWell(
      onTap: () => _onPaymentMethodSelected(method, setModalState),
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? color : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade300,
            width: isSelected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: isSelected ? Colors.white : Colors.black87,
            ),
            const SizedBox(width: 3.5),
            Text(
              labelOverride ?? method,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                color: isSelected ? Colors.white : Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentInputCard({
    required String title,
    required IconData icon,
    required Color color,
    required TextEditingController controller,
    List<TextInputFormatter>? inputFormatters,
    required VoidCallback onChanged,
    required VoidCallback onFillRemainder,
    required bool showFillChip,
    required double remainderAmount,
  }) {
    final hasValue = controller.text.trim().isNotEmpty &&
        (double.tryParse(controller.text.trim()) ?? 0) > 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: hasValue ? color.withValues(alpha: 0.05) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: hasValue ? color : Colors.grey.shade300,
          width: hasValue ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 13, color: color),
                  const SizedBox(width: 3),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ],
              ),
              if (showFillChip && remainderAmount > 0.01)
                InkWell(
                  onTap: onFillRemainder,
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '+₹${remainderAmount.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          SizedBox(
            height: 30,
            child: TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: inputFormatters,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 13,
                color: Colors.black,
              ),
              onChanged: (_) => onChanged(),
              decoration: InputDecoration(
                isDense: true,
                hintText: '0.00',
                hintStyle: TextStyle(
                  color: Colors.grey.shade400,
                  fontSize: 11.5,
                  fontWeight: FontWeight.normal,
                ),
                prefixText: '₹ ',
                prefixStyle: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  color: Colors.grey.shade600,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 3,
                  vertical: 5,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentStatusBar() {
    final grandTotal = _billingManager.grandTotal;
    final totalPaid = _totalEntered;
    final diff = totalPaid - grandTotal;

    if (totalPaid == 0) {
      String modeLabel = _paymentMethod == 'UPI' ? 'GPay' : _paymentMethod;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline, size: 13, color: Colors.grey.shade700),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                'Default: ₹${grandTotal.toStringAsFixed(2)} via $modeLabel',
                style: TextStyle(
                  fontSize: 10.5,
                  color: Colors.grey.shade800,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (diff.abs() < 0.01) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: const Color(0xFFA7F3D0)),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF059669)),
            const SizedBox(width: 5),
            Text(
              'Total: ₹${totalPaid.toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Color(0xFF065F46),
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFF059669),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'Exact ✓',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (diff < 0) {
      final remaining = -diff;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: const Color(0xFFFDE68A)),
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, size: 14, color: Color(0xFFD97706)),
            const SizedBox(width: 5),
            Text(
              'Paid: ₹${totalPaid.toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF92400E),
              ),
            ),
            const Spacer(),
            Text(
              'Remaining: ₹${remaining.toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: Color(0xFFDC2626),
              ),
            ),
          ],
        ),
      );
    }

    // In ALL modes, if totalPaid > grandTotal, show error banner
    final excess = diff;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 14,
            color: Color(0xFFDC2626),
          ),
          const SizedBox(width: 5),
          Text(
            'Total: ₹${totalPaid.toStringAsFixed(2)}',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Color(0xFF991B1B),
            ),
          ),
          const Spacer(),
          Text(
            'Exceeds Total by: ₹${excess.toStringAsFixed(2)}',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: Color(0xFFDC2626),
            ),
          ),
        ],
      ),
    );
  }

  void _openCartBottomSheet(BuildContext context) {
    if (_billingManager.cart.isNotEmpty &&
        _cashController.text.trim().isEmpty &&
        _upiController.text.trim().isEmpty &&
        _cardController.text.trim().isEmpty) {
      _syncPaymentControllers();
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AnimatedPadding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(bottomSheetContext).viewInsets.bottom,
              ),
              duration: const Duration(milliseconds: 150),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight:
                      MediaQuery.of(bottomSheetContext).size.height * 0.90,
                ),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(22),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(22),
                    ),
                    child: _buildCartSection(
                      bottomSheetContext,
                      isBottomSheet: true,
                      setModalState: setModalState,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // --- Mobile Cart Floating Bottom Bar ---
  Widget _buildMobileCartBottomBar(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.teal.shade900, const Color(0xFF0F766E)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.18),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openCartBottomSheet(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.shopping_bag_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${_billingManager.cart.length} ${_billingManager.cart.length == 1 ? 'Item' : 'Items'} in Bill',
                          style: TextStyle(
                            color: Colors.teal.shade100,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Text(
                            '₹${_billingManager.grandTotal.toStringAsFixed(2)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'View Bill',
                        style: TextStyle(
                          color: Colors.teal.shade900,
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: Colors.teal.shade900,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MaxAmountFormatter extends TextInputFormatter {
  final double Function() getMax;
  final VoidCallback onExceeded;

  _MaxAmountFormatter({required this.getMax, required this.onExceeded});

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.trim();
    if (text.isEmpty) return newValue;

    if (text == '.') return newValue;
    if (text.endsWith('.')) {
      final prefix = text.substring(0, text.length - 1);
      final pVal = double.tryParse(prefix);
      if (pVal != null) {
        final max = getMax();
        if (pVal > max + 0.0001) {
          onExceeded();
          return oldValue;
        }
      }
      return newValue;
    }

    final val = double.tryParse(text);
    if (val == null) {
      return oldValue;
    }

    final max = getMax();
    if (val > max + 0.0001) {
      onExceeded();
      final clamped = max;
      final clampedStr = (clamped == clamped.roundToDouble())
          ? clamped.toStringAsFixed(0)
          : clamped.toStringAsFixed(2);
      return TextEditingValue(
        text: clampedStr,
        selection: TextSelection.collapsed(offset: clampedStr.length),
      );
    }

    return newValue;
  }
}

