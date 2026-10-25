import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/cart_item.dart';
import '../models/draft_bill.dart';
import '../models/product.dart';
import 'billing_manager.dart';

class LocalOrderServer extends ChangeNotifier {
  static final LocalOrderServer _instance = LocalOrderServer._internal();
  factory LocalOrderServer() => _instance;

  LocalOrderServer._internal() {
    _initNetwork();
  }

  HttpServer? _httpServer;
  RawDatagramSocket? _udpSocket;
  final int _port = 8080;
  final int _udpPort = 8888;
  List<String> _localIps = ['127.0.0.1'];
  final List<DraftBill> _receivedOrdersHistory = [];

  bool get isRunning => _httpServer != null;
  int get port => _port;
  List<String> get localIps => List.unmodifiable(_localIps);
  String get primaryIp => _localIps.isNotEmpty ? _localIps.first : '127.0.0.1';
  List<DraftBill> get receivedOrdersHistory =>
      List.unmodifiable(_receivedOrdersHistory);

  Future<void> _initNetwork() async {
    await getUpdatedIps();
    if (!isRunning) {
      await startServer();
    }
  }

  Future<List<String>> getUpdatedIps() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
      );

      final List<String> detected = [];
      for (final interface in interfaces) {
        for (final addr in interface.addresses) {
          if (!addr.isLoopback && addr.address.contains('.')) {
            detected.add(addr.address);
          }
        }
      }

      if (detected.isNotEmpty) {
        detected.sort((a, b) {
          // Prioritize standard Wi-Fi LAN subnets first (192.168.1.x, 192.168.0.x, 192.168.29.x)
          final aIsRouter = a.startsWith('192.168.1.') ||
              a.startsWith('192.168.0.') ||
              a.startsWith('192.168.29.');
          final bIsRouter = b.startsWith('192.168.1.') ||
              b.startsWith('192.168.0.') ||
              b.startsWith('192.168.29.');
          if (aIsRouter && !bIsRouter) return -1;
          if (!aIsRouter && bIsRouter) return 1;

          // Next prioritize hotspot
          if (a.startsWith('192.168.43.') && !b.startsWith('192.168.43.')) return -1;
          if (!a.startsWith('192.168.43.') && b.startsWith('192.168.43.')) return 1;

          return a.compareTo(b);
        });
        _localIps = detected;
      } else {
        _localIps = ['192.168.43.1', '127.0.0.1'];
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Error getting local IPs: $e');
      _localIps = ['192.168.43.1', '127.0.0.1'];
    }
    return _localIps;
  }

  Future<bool> startServer() async {
    if (_httpServer != null) return true;

    try {
      _httpServer = await HttpServer.bind(
        InternetAddress.anyIPv4,
        _port,
        shared: true,
      );
      debugPrint('LocalOrderServer HTTP running on port $_port');

      _httpServer!.listen(
        _handleRequest,
        onError: (e) {
          debugPrint('LocalOrderServer HTTP error: $e');
        },
      );

      // Start UDP beacon responder for instant auto-discovery
      await _startUdpResponder();

      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error starting LocalOrderServer: $e');
      _httpServer = null;
      notifyListeners();
      return false;
    }
  }

  Future<void> _startUdpResponder() async {
    try {
      _udpSocket?.close();
      _udpSocket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        _udpPort,
        reuseAddress: true,
      );
      _udpSocket!.broadcastEnabled = true;
      _udpSocket!.listen((event) {
        if (event == RawSocketEvent.read) {
          final dg = _udpSocket?.receive();
          if (dg != null) {
            final msg = utf8.decode(dg.data).trim();
            if (msg == 'PLATANO_DISCOVER') {
              final reply = utf8.encode('PLATANO_SERVER:$primaryIp:$_port');
              _udpSocket?.send(reply, dg.address, dg.port);
              debugPrint('UDP Replied to ${dg.address}:${dg.port} with $primaryIp:$_port');
            }
          }
        }
      });
      debugPrint('LocalOrderServer UDP responder active on port $_udpPort');
    } catch (e) {
      debugPrint('Error starting UDP responder: $e');
    }
  }

  Future<void> stopServer() async {
    if (_httpServer != null) {
      await _httpServer!.close(force: true);
      _httpServer = null;
    }
    if (_udpSocket != null) {
      _udpSocket!.close();
      _udpSocket = null;
    }
    notifyListeners();
  }

  Future<void> _handleRequest(HttpRequest request) async {
    request.response.headers.add('Access-Control-Allow-Origin', '*');
    request.response.headers.add(
      'Access-Control-Allow-Methods',
      'GET, POST, OPTIONS',
    );
    request.response.headers.add(
      'Access-Control-Allow-Headers',
      'Origin, X-Requested-With, Content-Type, Accept',
    );

    if (request.method == 'OPTIONS') {
      request.response.statusCode = HttpStatus.ok;
      await request.response.close();
      return;
    }

    final path = request.uri.path;

    try {
      if (request.method == 'GET' && (path == '/' || path == '/api/status')) {
        await _respondJson(request, {
          'status': 'online',
          'app': 'PLATANO POS',
          'version': '1.0.0',
          'time': DateTime.now().toIso8601String(),
          'primaryIp': primaryIp,
          'port': _port,
        });
      } else if (request.method == 'GET' && path == '/api/products') {
        final billing = BillingManager();
        if (!billing.isLoaded) {
          await billing.init();
        }
        final prods = billing.products.map((p) {
          final map = p.toMap();
          final hasImg = p.imagePath != null &&
              p.imagePath!.trim().isNotEmpty &&
              File(p.imagePath!).existsSync();
          map['hasImage'] = hasImg;
          if (hasImg) {
            map['imageUrl'] = '/api/image?id=${p.id}';
          }
          return map;
        }).toList();

        await _respondJson(request, {
          'status': 'success',
          'count': prods.length,
          'products': prods,
        });
      } else if (request.method == 'GET' && path == '/api/image') {
        final id = request.uri.queryParameters['id'];
        final billing = BillingManager();
        if (!billing.isLoaded) {
          await billing.init();
        }

        Product? product;
        if (id != null && id.isNotEmpty) {
          try {
            product = billing.products.firstWhere((p) => p.id == id);
          } catch (_) {
            product = null;
          }
        }

        if (product != null &&
            product.imagePath != null &&
            product.imagePath!.trim().isNotEmpty &&
            File(product.imagePath!).existsSync()) {
          final file = File(product.imagePath!);
          final bytes = await file.readAsBytes();
          final pathLower = product.imagePath!.toLowerCase();

          if (pathLower.endsWith('.png')) {
            request.response.headers.contentType = ContentType('image', 'png');
          } else if (pathLower.endsWith('.webp')) {
            request.response.headers.contentType = ContentType('image', 'webp');
          } else if (pathLower.endsWith('.gif')) {
            request.response.headers.contentType = ContentType('image', 'gif');
          } else {
            request.response.headers.contentType = ContentType('image', 'jpeg');
          }

          request.response.headers.add('Cache-Control', 'public, max-age=86400');
          request.response.headers.contentLength = bytes.length;
          request.response.add(bytes);
          await request.response.close();
          return;
        } else {
          request.response.statusCode = HttpStatus.notFound;
          await _respondJson(request, {'error': 'Image not found'});
          return;
        }
      } else if (request.method == 'POST' && path == '/api/order') {
        final bodyStr = await utf8.decoder.bind(request).join();
        final Map<String, dynamic> data = jsonDecode(bodyStr);

        final draft = await _processIncomingOrder(data);

        await _respondJson(request, {
          'status': 'success',
          'message': 'Order successfully received into Draft Bills!',
          'draftId': draft.id,
          'customerName': draft.customerName,
          'grandTotal': draft.grandTotal,
        });
      } else {
        request.response.statusCode = HttpStatus.notFound;
        await _respondJson(request, {'error': 'Endpoint not found'});
      }
    } catch (e, stack) {
      debugPrint('Error handling request $path: $e\n$stack');
      request.response.statusCode = HttpStatus.internalServerError;
      await _respondJson(request, {'error': e.toString()});
    }
  }

  Future<DraftBill> _processIncomingOrder(Map<String, dynamic> data) async {
    final billing = BillingManager();
    if (!billing.isLoaded) {
      await billing.init();
    }

    final String customerName = (data['customerName']?.toString().trim().isNotEmpty ?? false)
        ? data['customerName'].toString().trim()
        : (data['table']?.toString().trim().isNotEmpty ?? false)
            ? 'Table ${data['table']}'
            : 'Walk-in Customer';

    final String customerPhone = data['customerPhone']?.toString().trim() ??
        data['waiterName']?.toString().trim() ??
        '';

    final String note = data['note']?.toString().trim() ?? data['notes']?.toString().trim() ?? '';
    final double discount = (data['discount'] as num?)?.toDouble() ?? 0.0;

    final rawItems = data['items'] as List<dynamic>? ?? [];
    final List<CartItem> parsedItems = [];

    for (final it in rawItems) {
      if (it is Map) {
        final map = Map<String, dynamic>.from(it);
        if (map.containsKey('product')) {
          parsedItems.add(CartItem.fromMap(map));
        } else {
          final prod = Product(
            id: map['id']?.toString() ?? 'PROD-${DateTime.now().millisecondsSinceEpoch}',
            name: map['name']?.toString() ?? 'Item',
            price: (map['price'] as num?)?.toDouble() ?? 0.0,
            unit: map['unit']?.toString() ?? '',
            category: map['category']?.toString() ?? 'General',
            code: map['code']?.toString() ?? '',
            stock: (map['stock'] as num?)?.toInt() ?? 0,
            imagePath: map['imagePath']?.toString(),
          );
          final qty = (map['quantity'] as num?)?.toDouble() ?? 1.0;
          final customPrice = (map['customPrice'] as num?)?.toDouble() ?? prod.price;
          parsedItems.add(CartItem(
            product: prod,
            quantity: qty,
            customPrice: customPrice,
          ));
        }
      }
    }

    final double subtotal = (data['subtotal'] as num?)?.toDouble() ??
        parsedItems.fold(0.0, (sum, i) => sum + i.totalPrice);
    final double grandTotal = (data['grandTotal'] as num?)?.toDouble() ?? (subtotal - discount);

    final draft = DraftBill(
      id: data['orderId']?.toString() ?? 'EXT-${DateTime.now().millisecondsSinceEpoch}',
      dateTime: DateTime.tryParse(data['dateTime']?.toString() ?? '') ?? DateTime.now(),
      customerName: customerName,
      customerPhone: customerPhone,
      items: parsedItems,
      subtotal: subtotal,
      discount: discount,
      grandTotal: grandTotal,
      note: note,
      type: 'order',
    );

    await billing.addExternalDraft(draft);

    _receivedOrdersHistory.insert(0, draft);
    notifyListeners();

    return draft;
  }

  Future<void> _respondJson(HttpRequest request, Map<String, dynamic> data) async {
    request.response.headers.contentType = ContentType.json;
    final jsonStr = jsonEncode(data);
    request.response.write(jsonStr);
    await request.response.close();
  }
}
