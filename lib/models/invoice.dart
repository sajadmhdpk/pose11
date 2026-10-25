import 'cart_item.dart';

class Invoice {
  final String id;
  final DateTime dateTime;
  final String customerName;
  final String customerPhone;
  final String customerAddress;
  final List<CartItem> items;
  final double subtotal;
  final double discount;
  final double grandTotal;
  final String paymentMethod; // Cash, UPI, Card, Split
  final double cashAmount;
  final double upiAmount;
  final double cardAmount;
  final String orderType; // 'Delivery', etc.

  Invoice({
    required this.id,
    required this.dateTime,
    this.customerName = 'Cash Customer',
    this.customerPhone = '',
    this.customerAddress = '',
    required this.items,
    required this.subtotal,
    this.discount = 0.0,
    required this.grandTotal,
    this.paymentMethod = 'Cash',
    this.cashAmount = 0.0,
    this.upiAmount = 0.0,
    this.cardAmount = 0.0,
    this.orderType = '',
  });

  bool get isDelivery =>
      orderType.toLowerCase() == 'delivery' ||
      customerName.toLowerCase().contains('delivery');

  int get totalItemCount => items.fold(0, (sum, item) => sum + item.quantity.toInt());

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'dateTime': dateTime.toIso8601String(),
      'customerName': customerName,
      'customerPhone': customerPhone,
      'customerAddress': customerAddress,
      'items': items.map((it) => it.toMap()).toList(),
      'subtotal': subtotal,
      'discount': discount,
      'grandTotal': grandTotal,
      'paymentMethod': paymentMethod,
      'cashAmount': cashAmount,
      'upiAmount': upiAmount,
      'cardAmount': cardAmount,
      'orderType': orderType,
    };
  }

  factory Invoice.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'] as List<dynamic>? ?? [];
    final total = (map['grandTotal'] as num?)?.toDouble() ?? 0.0;
    final method = map['paymentMethod']?.toString() ?? 'Cash';
    final rawCash = (map['cashAmount'] as num?)?.toDouble();
    final rawUpi = (map['upiAmount'] as num?)?.toDouble();
    final rawCard = (map['cardAmount'] as num?)?.toDouble();

    final cash = rawCash ?? (method.toLowerCase() == 'cash' ? total : 0.0);
    final upi = rawUpi ?? (method.toLowerCase() == 'upi' ? total : 0.0);
    final card = rawCard ?? (method.toLowerCase() == 'card' ? total : 0.0);

    return Invoice(
      id: map['id']?.toString() ?? '',
      dateTime: DateTime.tryParse(map['dateTime']?.toString() ?? '') ?? DateTime.now(),
      customerName: map['customerName']?.toString() ?? 'Cash Customer',
      customerPhone: map['customerPhone']?.toString() ?? '',
      customerAddress: map['customerAddress']?.toString() ?? '',
      items: rawItems.map((it) => CartItem.fromMap(Map<String, dynamic>.from(it as Map))).toList(),
      subtotal: (map['subtotal'] as num?)?.toDouble() ?? 0.0,
      discount: (map['discount'] as num?)?.toDouble() ?? 0.0,
      grandTotal: total,
      paymentMethod: method,
      cashAmount: cash,
      upiAmount: upi,
      cardAmount: card,
      orderType: map['orderType']?.toString() ?? '',
    );
  }
}
