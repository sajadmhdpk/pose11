import 'cart_item.dart';

class DraftBill {
  final String id;
  final DateTime dateTime;
  final String customerName;
  final String customerPhone;
  final String customerAddress;
  final List<CartItem> items;
  final double subtotal;
  final double discount;
  final double grandTotal;
  final String note;
  final String type; // 'draft' or 'order'
  final String orderType; // 'Delivery', etc.
  final String deliveryStatus; // 'pending', 'out_for_delivery', 'delivered'

  DraftBill({
    required this.id,
    required this.dateTime,
    this.customerName = 'Walk-in Customer',
    this.customerPhone = '',
    this.customerAddress = '',
    required this.items,
    required this.subtotal,
    this.discount = 0.0,
    required this.grandTotal,
    this.note = '',
    this.type = 'draft',
    this.orderType = '',
    this.deliveryStatus = 'pending',
  });

  bool get isOrder =>
      type.toLowerCase() == 'order' ||
      id.startsWith('ORD-') ||
      id.startsWith('EXT-') ||
      note.toLowerCase().contains('order') ||
      orderType.toLowerCase() == 'delivery';

  bool get isDraft => !isOrder;

  bool get isDelivery =>
      orderType.toLowerCase() == 'delivery' ||
      note.toLowerCase().contains('delivery');

  int get totalItemCount =>
      items.fold(0, (sum, item) => sum + item.quantity.toInt());

  DraftBill copyWith({
    String? id,
    DateTime? dateTime,
    String? customerName,
    String? customerPhone,
    String? customerAddress,
    List<CartItem>? items,
    double? subtotal,
    double? discount,
    double? grandTotal,
    String? note,
    String? type,
    String? orderType,
    String? deliveryStatus,
  }) {
    return DraftBill(
      id: id ?? this.id,
      dateTime: dateTime ?? this.dateTime,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      customerAddress: customerAddress ?? this.customerAddress,
      items: items ?? this.items,
      subtotal: subtotal ?? this.subtotal,
      discount: discount ?? this.discount,
      grandTotal: grandTotal ?? this.grandTotal,
      note: note ?? this.note,
      type: type ?? this.type,
      orderType: orderType ?? this.orderType,
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
    );
  }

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
      'note': note,
      'type': type,
      'orderType': orderType,
      'deliveryStatus': deliveryStatus,
    };
  }

  factory DraftBill.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'] as List<dynamic>? ?? [];
    final id = map['id']?.toString() ?? '';
    final rawType = map['type']?.toString();
    final rawOrderType = map['orderType']?.toString() ?? '';
    final inferredType = rawType ??
        (id.startsWith('ORD-') ||
                id.startsWith('EXT-') ||
                map['note']?.toString().toLowerCase().contains('order') == true ||
                rawOrderType.toLowerCase() == 'delivery'
            ? 'order'
            : 'draft');
    return DraftBill(
      id: id,
      dateTime: DateTime.tryParse(map['dateTime']?.toString() ?? '') ??
          DateTime.now(),
      customerName: map['customerName']?.toString() ?? 'Walk-in Customer',
      customerPhone: map['customerPhone']?.toString() ?? '',
      customerAddress: map['customerAddress']?.toString() ?? '',
      items: rawItems
          .map((it) =>
              CartItem.fromMap(Map<String, dynamic>.from(it as Map)))
          .toList(),
      subtotal: (map['subtotal'] as num?)?.toDouble() ?? 0.0,
      discount: (map['discount'] as num?)?.toDouble() ?? 0.0,
      grandTotal: (map['grandTotal'] as num?)?.toDouble() ?? 0.0,
      note: map['note']?.toString() ?? '',
      type: inferredType,
      orderType: rawOrderType,
      deliveryStatus: map['deliveryStatus']?.toString() ?? 'pending',
    );
  }
}
