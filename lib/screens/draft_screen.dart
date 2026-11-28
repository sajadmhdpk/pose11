import 'package:flutter/material.dart';
import '../models/cart_item.dart';
import '../models/draft_bill.dart';
import '../models/invoice.dart';
import '../models/product.dart';
import '../services/billing_manager.dart';
import '../utils/date_time_formatter.dart';
import '../widgets/bill_receipt_dialog.dart';
import 'delivery_history_screen.dart';

class DraftScreen extends StatefulWidget {
  final VoidCallback? onOpenBilling;

  const DraftScreen({super.key, this.onOpenBilling});

  @override
  State<DraftScreen> createState() => _DraftScreenState();
}

class _DraftScreenState extends State<DraftScreen>
    with SingleTickerProviderStateMixin {
  final BillingManager _billingManager = BillingManager();
  final TextEditingController _searchController = TextEditingController();
  late final TabController _tabController;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  String _formatElapsed(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) {
      return 'Just now';
    } else if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours}h ${diff.inMinutes % 60}m ago';
    } else {
      final day = dt.day.toString().padLeft(2, '0');
      final month = dt.month.toString().padLeft(2, '0');
      return '$day/$month ${formatTime12h(dt)}';
    }
  }

  void _resumeDraft(DraftBill draft) {
    final isDelivery = draft.isDelivery;
    final itemType = isDelivery ? 'Delivery Order' : 'Draft';
    final actionName = isDelivery ? 'Open in Billing' : 'Resume Draft';

    if (_billingManager.cart.isNotEmpty) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 26),
              SizedBox(width: 8),
              Text('Current Bill Has Items'),
            ],
          ),
          content: Text(
            'Your current billing cart already contains items. Opening this $itemType will replace the current bill.\n\nDo you want to continue?',
            style: const TextStyle(fontSize: 14, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor:
                    isDelivery ? const Color(0xFFEA580C) : Colors.teal,
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _billingManager.resumeDraft(draft);
                widget.onOpenBilling?.call();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content:
                        Text('Loaded $itemType ${draft.id} into Current Bill!'),
                    backgroundColor: isDelivery
                        ? const Color(0xFFEA580C)
                        : Colors.teal.shade800,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              child: Text(actionName),
            ),
          ],
        ),
      );
    } else {
      _billingManager.resumeDraft(draft);
      widget.onOpenBilling?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Loaded $itemType ${draft.id} into Current Bill!'),
          backgroundColor:
              isDelivery ? const Color(0xFFEA580C) : Colors.teal.shade800,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _markDelivered(DraftBill order) {
    String selectedMethod = 'Cash';
    final cashCtrl = TextEditingController(text: order.grandTotal.toStringAsFixed(2));
    final upiCtrl = TextEditingController(text: '0.00');
    final cardCtrl = TextEditingController(text: '0.00');

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final total = order.grandTotal;
            final isSplit = selectedMethod == 'Split';

            double cashVal = double.tryParse(cashCtrl.text) ?? 0.0;
            double upiVal = double.tryParse(upiCtrl.text) ?? 0.0;
            double cardVal = double.tryParse(cardCtrl.text) ?? 0.0;
            final splitTotal = cashVal + upiVal + cardVal;
            final remaining = total - splitTotal;

            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 420),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFFECFDF5), Color(0xFFD1FAE5)],
                        ),
                        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                        border: Border(bottom: BorderSide(color: Color(0xFFA7F3D0))),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF059669),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.check_circle_rounded,
                                color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Text(
                                      'Complete Delivery',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF065F46),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(color: const Color(0xFFA7F3D0)),
                                      ),
                                      child: Text(
                                        order.id,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF059669),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${order.customerName}${order.customerAddress.isNotEmpty ? " • ${order.customerAddress}" : ""}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.black54,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded,
                                size: 20, color: Colors.grey),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Total Amount Box
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFA7F3D0)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.receipt_long_rounded,
                                        size: 16, color: Color(0xFF065F46)),
                                    SizedBox(width: 6),
                                    Text('Total Amount',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF065F46),
                                        )),
                                  ],
                                ),
                                Text(
                                  '₹${total.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF065F46),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Payment Method Label
                          const Row(
                            children: [
                              Icon(Icons.payment_rounded,
                                  size: 15, color: Colors.black54),
                              SizedBox(width: 5),
                              Text(
                                'Payment Method',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Payment Method Chips
                          Row(
                            children: [
                              _buildPaymentChip(
                                label: 'Cash',
                                icon: Icons.money_rounded,
                                isSelected: selectedMethod == 'Cash',
                                color: const Color(0xFF059669),
                                onTap: () {
                                  setDialogState(() {
                                    selectedMethod = 'Cash';
                                    cashCtrl.text = total.toStringAsFixed(2);
                                    upiCtrl.text = '0.00';
                                    cardCtrl.text = '0.00';
                                  });
                                },
                              ),
                              const SizedBox(width: 6),
                              _buildPaymentChip(
                                label: 'UPI',
                                icon: Icons.phone_android_rounded,
                                isSelected: selectedMethod == 'UPI',
                                color: const Color(0xFF7C3AED),
                                onTap: () {
                                  setDialogState(() {
                                    selectedMethod = 'UPI';
                                    cashCtrl.text = '0.00';
                                    upiCtrl.text = total.toStringAsFixed(2);
                                    cardCtrl.text = '0.00';
                                  });
                                },
                              ),
                              const SizedBox(width: 6),
                              _buildPaymentChip(
                                label: 'Card',
                                icon: Icons.credit_card_rounded,
                                isSelected: selectedMethod == 'Card',
                                color: const Color(0xFF1D4ED8),
                                onTap: () {
                                  setDialogState(() {
                                    selectedMethod = 'Card';
                                    cashCtrl.text = '0.00';
                                    upiCtrl.text = '0.00';
                                    cardCtrl.text = total.toStringAsFixed(2);
                                  });
                                },
                              ),
                              const SizedBox(width: 6),
                              _buildPaymentChip(
                                label: 'Split',
                                icon: Icons.call_split_rounded,
                                isSelected: selectedMethod == 'Split',
                                color: const Color(0xFFEA580C),
                                onTap: () {
                                  setDialogState(() {
                                    selectedMethod = 'Split';
                                    cashCtrl.text = total.toStringAsFixed(2);
                                    upiCtrl.text = '0.00';
                                    cardCtrl.text = '0.00';
                                  });
                                },
                              ),
                            ],
                          ),

                          // Split Amount Fields
                          if (isSplit) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF7ED),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFFED7AA)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(Icons.call_split_rounded,
                                          size: 14, color: Color(0xFFEA580C)),
                                      SizedBox(width: 5),
                                      Text(
                                        'Split Payment Amounts',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFFC2410C),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),

                                  // Cash Amount
                                  _buildSplitField(
                                    label: 'Cash',
                                    icon: Icons.money_rounded,
                                    color: const Color(0xFF059669),
                                    controller: cashCtrl,
                                    onChanged: (_) => setDialogState(() {}),
                                  ),
                                  const SizedBox(height: 8),

                                  // UPI Amount
                                  _buildSplitField(
                                    label: 'UPI',
                                    icon: Icons.phone_android_rounded,
                                    color: const Color(0xFF7C3AED),
                                    controller: upiCtrl,
                                    onChanged: (_) => setDialogState(() {}),
                                  ),
                                  const SizedBox(height: 8),

                                  // Card Amount
                                  _buildSplitField(
                                    label: 'Card',
                                    icon: Icons.credit_card_rounded,
                                    color: const Color(0xFF1D4ED8),
                                    controller: cardCtrl,
                                    onChanged: (_) => setDialogState(() {}),
                                  ),

                                  const SizedBox(height: 10),
                                  const Divider(height: 1),
                                  const SizedBox(height: 8),

                                  // Split Summary
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text(
                                        'Split Total:',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.black54,
                                        ),
                                      ),
                                      Text(
                                        '₹${splitTotal.toStringAsFixed(2)}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w900,
                                          color: (remaining.abs() < 0.01)
                                              ? const Color(0xFF059669)
                                              : Colors.redAccent,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (remaining.abs() >= 0.01) ...[
                                    const SizedBox(height: 4),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          remaining > 0 ? 'Remaining:' : 'Excess:',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.redAccent,
                                          ),
                                        ),
                                        Text(
                                          '₹${remaining.abs().toStringAsFixed(2)}',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.redAccent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Action Buttons
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.grey.shade700,
                                side: BorderSide(color: Colors.grey.shade300),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Cancel',
                                  style: TextStyle(fontWeight: FontWeight.w700)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: (isSplit && remaining.abs() >= 0.01)
                                    ? Colors.grey
                                    : const Color(0xFF059669),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: Text(
                                'Mark Delivered • $selectedMethod',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 13),
                              ),
                              onPressed: (isSplit && remaining.abs() >= 0.01)
                                  ? null
                                  : () {
                                      Navigator.pop(ctx);

                                      double finalCash = 0;
                                      double finalUpi = 0;
                                      double finalCard = 0;

                                      if (selectedMethod == 'Cash') {
                                        finalCash = total;
                                      } else if (selectedMethod == 'UPI') {
                                        finalUpi = total;
                                      } else if (selectedMethod == 'Card') {
                                        finalCard = total;
                                      } else {
                                        // Split
                                        finalCash = double.tryParse(cashCtrl.text) ?? 0;
                                        finalUpi = double.tryParse(upiCtrl.text) ?? 0;
                                        finalCard = double.tryParse(cardCtrl.text) ?? 0;
                                      }

                                      _billingManager.checkoutFromDraft(
                                        order,
                                        paymentMethod: selectedMethod,
                                        cashAmount: finalCash,
                                        upiAmount: finalUpi,
                                        cardAmount: finalCard,
                                      );
                                      _billingManager.deleteDraft(order.id);

                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Row(
                                            children: [
                                              const Icon(Icons.check_circle_rounded,
                                                  color: Colors.white, size: 18),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  'Order #${order.id} delivered ($selectedMethod) & added to History! 🎉',
                                                ),
                                              ),
                                            ],
                                          ),
                                          backgroundColor: const Color(0xFF059669),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // --- Payment Method Chip Widget ---
  Widget _buildPaymentChip({
    required String label,
    required IconData icon,
    required bool isSelected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.1) : Colors.grey.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? color : Colors.grey.shade300,
              width: isSelected ? 1.8 : 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.15),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: isSelected ? color : Colors.grey.shade500),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                  color: isSelected ? color : Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- Split Amount Field Widget ---
  Widget _buildSplitField({
    required String label,
    required IconData icon,
    required Color color,
    required TextEditingController controller,
    required ValueChanged<String> onChanged,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, size: 14, color: color),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 42,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
        const SizedBox(width: 4),
        const Text('₹', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        const SizedBox(width: 4),
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: onChanged,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: color,
            ),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: color, width: 1.8),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _printDeliverySlip(DraftBill order) {
    Invoice? invoice;
    try {
      invoice = _billingManager.invoices.firstWhere(
        (inv) =>
            inv.id == order.id ||
            (inv.customerName == order.customerName &&
                (inv.grandTotal - order.grandTotal).abs() < 0.01),
      );
    } catch (_) {
      invoice = null;
    }

    invoice ??= Invoice(
      id: order.id,
      dateTime: order.dateTime,
      customerName: order.customerName,
      customerPhone: order.customerPhone,
      customerAddress: order.customerAddress,
      items: order.items,
      subtotal: order.subtotal,
      discount: order.discount,
      grandTotal: order.grandTotal,
      paymentMethod: 'Cash',
      orderType: 'Delivery',
    );

    showDialog(
      context: context,
      builder: (ctx) => BillReceiptDialog(invoice: invoice!),
    );
  }

  void _openEditOrderItemsDialog(DraftBill order) {
    // Clone items list so modifications are isolated until confirmed
    final List<CartItem> editableItems = order.items
        .map((it) => CartItem(
              product: it.product,
              quantity: it.quantity,
              customPrice: it.customPrice,
            ))
        .toList();

    String itemSearch = '';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final double currentSubtotal = editableItems.fold(
              0.0,
              (sum, it) => sum + it.totalPrice,
            );
            final double currentGrandTotal =
                (currentSubtotal - order.discount).clamp(0.0, double.infinity);
            final int currentTotalCount = editableItems.fold(
              0,
              (sum, it) => sum + it.quantity.toInt(),
            );

            final allProducts = _billingManager.products;
            final filteredProducts = itemSearch.trim().isEmpty
                ? allProducts
                : allProducts.where((p) {
                    final q = itemSearch.trim().toLowerCase();
                    return p.name.toLowerCase().contains(q) ||
                        p.category.toLowerCase().contains(q);
                  }).toList();

            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 24,
              ),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 620, maxHeight: 720),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFF7ED),
                        borderRadius:
                            BorderRadius.vertical(top: Radius.circular(18)),
                        border:
                            Border(bottom: BorderSide(color: Color(0xFFFED7AA))),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEA580C),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.edit_note_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Text(
                                      'Edit Order Items',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(
                                            color: const Color(0xFFFED7AA)),
                                      ),
                                      child: Text(
                                        order.id,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFFC2410C),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${order.customerName}${order.customerAddress.isNotEmpty ? " • ${order.customerAddress}" : ""}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.black54,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded,
                                size: 20, color: Colors.grey),
                            onPressed: () => Navigator.pop(dialogCtx),
                          ),
                        ],
                      ),
                    ),

                    // Body: Tabs for "Order Items" and "Add More Items"
                    Expanded(
                      child: DefaultTabController(
                        length: 2,
                        child: Column(
                          children: [
                            Container(
                              color: Colors.grey.shade50,
                              child: TabBar(
                                labelColor: const Color(0xFFEA580C),
                                unselectedLabelColor: Colors.black54,
                                indicatorColor: const Color(0xFFEA580C),
                                indicatorWeight: 3,
                                labelStyle: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                                tabs: [
                                  Tab(
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                            Icons.format_list_bulleted_rounded,
                                            size: 16),
                                        const SizedBox(width: 6),
                                        Text('Order Items ($currentTotalCount)'),
                                      ],
                                    ),
                                  ),
                                  const Tab(
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.add_shopping_cart_rounded,
                                            size: 16),
                                        SizedBox(width: 6),
                                        Text('Add More Items'),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: TabBarView(
                                children: [
                                  // Tab 1: Current Order Items List
                                  editableItems.isEmpty
                                      ? const Center(
                                          child: Text(
                                            'No items in order.\nSwitch to "Add More Items" tab to add products.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: Colors.grey,
                                              fontSize: 13,
                                            ),
                                          ),
                                        )
                                      : ListView.separated(
                                          padding: const EdgeInsets.all(12),
                                          itemCount: editableItems.length,
                                          separatorBuilder: (_, __) =>
                                              const Divider(height: 12),
                                          itemBuilder: (ctx, idx) {
                                            final item = editableItems[idx];
                                            final qtyStr = item.quantity % 1 == 0
                                                ? item.quantity.toInt().toString()
                                                : item.quantity.toStringAsFixed(1);

                                            return Row(
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        item.product.name,
                                                        style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          fontSize: 13.5,
                                                          color: Colors.black87,
                                                        ),
                                                      ),
                                                      Text(
                                                        '₹${item.customPrice.toStringAsFixed(2)} each',
                                                        style: const TextStyle(
                                                          fontSize: 11.5,
                                                          color: Colors.grey,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                // Quantity stepper
                                                Container(
                                                  decoration: BoxDecoration(
                                                    color: Colors.grey.shade100,
                                                    borderRadius:
                                                        BorderRadius.circular(8),
                                                    border: Border.all(
                                                        color:
                                                            Colors.grey.shade300),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      InkWell(
                                                        onTap: () {
                                                          setModalState(() {
                                                            if (item.quantity >
                                                                1) {
                                                              item.quantity -= 1;
                                                            } else {
                                                              editableItems
                                                                  .removeAt(idx);
                                                            }
                                                          });
                                                        },
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                                8),
                                                        child: const Padding(
                                                          padding:
                                                              EdgeInsets.all(6),
                                                          child: Icon(
                                                              Icons
                                                                  .remove_rounded,
                                                              size: 16),
                                                        ),
                                                      ),
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                                horizontal: 8),
                                                        child: Text(
                                                          qtyStr,
                                                          style: const TextStyle(
                                                            fontWeight:
                                                                FontWeight.w900,
                                                            fontSize: 13,
                                                          ),
                                                        ),
                                                      ),
                                                      InkWell(
                                                        onTap: () {
                                                          setModalState(() {
                                                            item.quantity += 1;
                                                          });
                                                        },
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                                8),
                                                        child: const Padding(
                                                          padding:
                                                              EdgeInsets.all(6),
                                                          child: Icon(
                                                              Icons.add_rounded,
                                                              size: 16),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                SizedBox(
                                                  width: 65,
                                                  child: Text(
                                                    '₹${item.totalPrice.toStringAsFixed(2)}',
                                                    textAlign: TextAlign.right,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      fontSize: 13.5,
                                                      color: Color(0xFFC2410C),
                                                    ),
                                                  ),
                                                ),
                                                IconButton(
                                                  icon: const Icon(
                                                    Icons.delete_outline_rounded,
                                                    color: Colors.redAccent,
                                                    size: 18,
                                                  ),
                                                  padding: EdgeInsets.zero,
                                                  constraints:
                                                      const BoxConstraints(),
                                                  onPressed: () {
                                                    setModalState(() {
                                                      editableItems
                                                          .removeAt(idx);
                                                    });
                                                  },
                                                ),
                                              ],
                                            );
                                          },
                                        ),

                                  // Tab 2: Add More Items (Product Search & Add List)
                                  Column(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                            12, 10, 12, 6),
                                        child: TextField(
                                          decoration: InputDecoration(
                                            isDense: true,
                                            hintText:
                                                'Search menu by name or category...',
                                            prefixIcon: const Icon(
                                                Icons.search_rounded,
                                                size: 20),
                                            filled: true,
                                            fillColor: Colors.grey.shade100,
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              borderSide: BorderSide.none,
                                            ),
                                          ),
                                          onChanged: (val) {
                                            setModalState(() {
                                              itemSearch = val;
                                            });
                                          },
                                        ),
                                      ),
                                      Expanded(
                                        child: filteredProducts.isEmpty
                                            ? const Center(
                                                child: Text(
                                                  'No products match search',
                                                  style: TextStyle(
                                                      color: Colors.grey),
                                                ),
                                              )
                                            : ListView.builder(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 12,
                                                        vertical: 6),
                                                itemCount:
                                                    filteredProducts.length,
                                                itemBuilder: (ctx, pIdx) {
                                                  final prod =
                                                      filteredProducts[pIdx];
                                                  final existingIndex =
                                                      editableItems.indexWhere(
                                                          (it) =>
                                                              it.product.id ==
                                                              prod.id);
                                                  final inCartQty =
                                                      existingIndex != -1
                                                          ? editableItems[
                                                                  existingIndex]
                                                              .quantity
                                                          : 0.0;

                                                  return Container(
                                                    margin:
                                                        const EdgeInsets.only(
                                                            bottom: 6),
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                            horizontal: 10,
                                                            vertical: 8),
                                                    decoration: BoxDecoration(
                                                      color: inCartQty > 0
                                                          ? const Color(
                                                              0xFFFFF7ED)
                                                          : Colors.white,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              10),
                                                      border: Border.all(
                                                        color: inCartQty > 0
                                                            ? const Color(
                                                                0xFFFED7AA)
                                                            : Colors
                                                                .grey.shade200,
                                                      ),
                                                    ),
                                                    child: Row(
                                                      children: [
                                                        Expanded(
                                                          child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              Text(
                                                                prod.name,
                                                                style:
                                                                    const TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                  fontSize: 13,
                                                                  color: Colors
                                                                      .black87,
                                                                ),
                                                              ),
                                                              Row(
                                                                children: [
                                                                  if (prod.category
                                                                      .isNotEmpty) ...[
                                                                    Text(
                                                                      prod.category,
                                                                      style:
                                                                          const TextStyle(
                                                                        fontSize:
                                                                            11,
                                                                        color: Colors
                                                                            .black54,
                                                                      ),
                                                                    ),
                                                                    const Text(
                                                                        ' • '),
                                                                  ],
                                                                  Text(
                                                                    '₹${prod.price.toStringAsFixed(2)}',
                                                                    style:
                                                                        const TextStyle(
                                                                      fontSize:
                                                                          12,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w800,
                                                                      color: Color(
                                                                          0xFFC2410C),
                                                                    ),
                                                                  ),
                                                                ],
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        // Add Button
                                                        FilledButton.icon(
                                                          style: FilledButton
                                                              .styleFrom(
                                                            backgroundColor:
                                                                inCartQty > 0
                                                                    ? const Color(
                                                                        0xFFEA580C)
                                                                    : Colors
                                                                        .grey
                                                                        .shade800,
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                              horizontal: 10,
                                                              vertical: 4,
                                                            ),
                                                            minimumSize:
                                                                Size.zero,
                                                            tapTargetSize:
                                                                MaterialTapTargetSize
                                                                    .shrinkWrap,
                                                            shape:
                                                                RoundedRectangleBorder(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          6),
                                                            ),
                                                          ),
                                                          icon: Icon(
                                                            inCartQty > 0
                                                                ? Icons
                                                                    .add_rounded
                                                                : Icons
                                                                    .add_shopping_cart_rounded,
                                                            size: 14,
                                                            color: Colors.white,
                                                          ),
                                                          label: Text(
                                                            inCartQty > 0
                                                                ? 'Add (${inCartQty % 1 == 0 ? inCartQty.toInt() : inCartQty.toStringAsFixed(1)})'
                                                                : 'Add',
                                                            style:
                                                                const TextStyle(
                                                              fontSize: 11.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                            ),
                                                          ),
                                                          onPressed: () {
                                                            setModalState(() {
                                                              if (existingIndex !=
                                                                  -1) {
                                                                editableItems[
                                                                        existingIndex]
                                                                    .quantity += 1;
                                                              } else {
                                                                editableItems.add(
                                                                  CartItem(
                                                                    product:
                                                                        prod,
                                                                    quantity:
                                                                        1.0,
                                                                    customPrice:
                                                                        prod.price,
                                                                  ),
                                                                );
                                                              }
                                                            });
                                                          },
                                                        ),
                                                      ],
                                                    ),
                                                  );
                                                },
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

                    // Footer with Totals and Direct Update Button
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(18)),
                        border: Border(
                            top: BorderSide(color: Colors.grey.shade200)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Total ($currentTotalCount items):',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.black54,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '₹${currentGrandTotal.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFFC2410C),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(dialogCtx),
                            child: const Text('Cancel',
                                style: TextStyle(color: Colors.grey)),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFEA580C),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: const Text(
                              'Update Order',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            onPressed: () {
                              if (editableItems.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                        'Order must contain at least 1 item!'),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                                return;
                              }

                              final updatedOrder = order.copyWith(
                                items: editableItems,
                                subtotal: currentSubtotal,
                                grandTotal: currentGrandTotal,
                              );

                              _billingManager.updateDraftOrder(updatedOrder);

                              Navigator.pop(dialogCtx);

                              setState(() {});

                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Order #${order.id} items updated directly! ✓',
                                  ),
                                  backgroundColor: const Color(0xFFEA580C),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _deleteDraft(DraftBill draft) {
    final isDelivery = draft.isDelivery;
    final itemType = isDelivery ? 'Delivery Order' : 'Draft';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Cancel $itemType?'),
        content: Text(
            'Are you sure you want to cancel and delete ${draft.id}? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('No, Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(ctx);
              _billingManager.deleteDraft(draft.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('$itemType cancelled'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _billingManager,
      builder: (context, _) {
        final allDrafts = _billingManager.drafts;
        final drafts = allDrafts.where((d) => d.isDraft).toList();
        final orders = allDrafts.where((d) => d.isOrder).toList();

        final q = _searchQuery.trim().toLowerCase();
        final isSearching = q.isNotEmpty;

        final filteredDrafts = drafts.where((d) {
          if (!isSearching) return true;
          final matchesId = d.id.toLowerCase().contains(q);
          final matchesName = d.customerName.toLowerCase().contains(q);
          final matchesPhone = d.customerPhone.toLowerCase().contains(q);
          final matchesItems =
              d.items.any((it) => it.product.name.toLowerCase().contains(q));
          return matchesId || matchesName || matchesPhone || matchesItems;
        }).toList();

        final filteredOrders = orders.where((d) {
          if (!isSearching) return true;
          final matchesId = d.id.toLowerCase().contains(q);
          final matchesName = d.customerName.toLowerCase().contains(q);
          final matchesPhone = d.customerPhone.toLowerCase().contains(q);
          final matchesItems =
              d.items.any((it) => it.product.name.toLowerCase().contains(q));
          return matchesId || matchesName || matchesPhone || matchesItems;
        }).toList();

        final isDeliveryTab = _tabController.index == 1;

        return Scaffold(
          primary: false,
          backgroundColor: const Color(0xFFF8FAFC),
          body: Column(
            children: [
              // --- TabBar for Draft & Delivery Orders ---
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9), // slate-100
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    indicatorSize: TabBarIndicatorSize.tab,
                    dividerColor: Colors.transparent,
                    indicator: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 4,
                          offset: const Offset(0, 1.5),
                        ),
                      ],
                    ),
                    labelColor: isDeliveryTab
                        ? const Color(0xFFC2410C)
                        : Colors.teal.shade900,
                    unselectedLabelColor: Colors.grey.shade600,
                    labelStyle: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14.5,
                    ),
                    unselectedLabelStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                    tabs: [
                      Tab(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.drafts_rounded, size: 18),
                            const SizedBox(width: 8),
                            const Text('Draft'),
                            if (drafts.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6.5,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.teal.shade100,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${drafts.length}',
                                  style: TextStyle(
                                    color: Colors.teal.shade900,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Tab(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.delivery_dining_rounded, size: 21),
                            const SizedBox(width: 6),
                            const Text('Delivery Orders'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // --- Search Bar & Active Orders Container in the same row ---
              Container(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                color: Colors.white,
                child: Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 40,
                        child: TextField(
                          controller: _searchController,
                          onChanged: (val) => setState(() => _searchQuery = val),
                          decoration: InputDecoration(
                            hintText: isDeliveryTab
                                ? 'Search delivery orders...'
                                : 'Search drafts by ID, customer...',
                            hintStyle: TextStyle(
                              fontSize: 12.5,
                              color: Colors.grey.shade600,
                            ),
                            prefixIcon: Icon(
                              isDeliveryTab
                                  ? Icons.delivery_dining_rounded
                                  : Icons.search,
                              size: 20,
                              color: isDeliveryTab
                                  ? const Color(0xFFEA580C)
                                  : Colors.teal,
                            ),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear, size: 16),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                : null,
                            filled: true,
                            fillColor: isDeliveryTab
                                ? const Color(0xFFFFF7ED)
                                : Colors.teal.shade50.withValues(alpha: 0.35),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 0),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide(
                                color: isDeliveryTab
                                    ? const Color(0xFFFED7AA)
                                    : Colors.teal.shade200,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide(
                                color: isDeliveryTab
                                    ? const Color(0xFFFED7AA)
                                    : Colors.teal.shade200,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide(
                                color: isDeliveryTab
                                    ? const Color(0xFFEA580C)
                                    : Colors.teal,
                                width: 1.8,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (isDeliveryTab && orders.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      _buildActiveOrdersBadge(orders),
                    ],
                    if (isDeliveryTab) ...[
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const DeliveryHistoryScreen(),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          height: 40,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF7ED),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFFFED7AA)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.history_rounded,
                                size: 17,
                                color: Color(0xFFEA580C),
                              ),
                              SizedBox(width: 5),
                              Text(
                                'History',
                                style: TextStyle(
                                  color: Color(0xFFEA580C),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const Divider(height: 1),

              // --- TabBarView with Drafts & Delivery Orders Views ---
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Tab 0: Drafts
                    _buildDraftsListView(filteredDrafts),
                    // Tab 1: Real Delivery Hub View
                    _buildDeliveryOrdersView(filteredOrders),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- Active Delivery Orders KPI Badge ---
  Widget _buildActiveOrdersBadge(List<DraftBill> orders) {
    final totalVal = orders.fold(0.0, (sum, o) => sum + o.grandTotal);
    final totalItems = orders.fold(0, (sum, o) => sum + o.totalItemCount);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFEA580C).withValues(alpha: 0.35),
          width: 1.2,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: Color(0xFFEA580C),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '${orders.length} Active ($totalItems items)',
                style: const TextStyle(
                  color: Color(0xFFC2410C),
                  fontWeight: FontWeight.w900,
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
          Text(
            '₹${totalVal.toStringAsFixed(2)}',
            style: const TextStyle(
              color: Color(0xFF9A3412),
              fontWeight: FontWeight.w900,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }

  // --- Tab 1: Real Delivery Orders Section ---
  Widget _buildDeliveryOrdersView(List<DraftBill> orders) {
    if (orders.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFFED7AA), width: 1.5),
                ),
                child: const Icon(
                  Icons.delivery_dining_rounded,
                  size: 64,
                  color: Color(0xFFEA580C),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _searchQuery.isEmpty
                    ? 'No Active Deliveries'
                    : 'No Deliveries Matching "$_searchQuery"',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF9A3412),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _searchQuery.isEmpty
                    ? 'When you tap "Order" in the Current Bill bottomsheet, delivery orders will appear here for live dispatch and tracking.'
                    : 'Try searching with customer name, phone number, or item name.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                  height: 1.4,
                ),
              ),
              if (_searchQuery.isEmpty) ...[
                const SizedBox(height: 20),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFEA580C),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 11,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                  label: const Text('New Delivery Order'),
                  onPressed: () => widget.onOpenBilling?.call(),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      itemCount: orders.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, index) {
        final order = orders[index];
        return _buildDeliveryOrderCard(order);
      },
    );
  }

  // --- Real Delivery Ticket Card ---
  Widget _buildDeliveryOrderCard(DraftBill order) {
    final timeElapsed = _formatElapsed(order.dateTime);
    final timeStr = formatTime12h(order.dateTime);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFED7AA), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Delivery Card Top Header (Name, Place, Order ID, Time, Cancel)
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFFFF7ED), Color(0xFFFFEDD5)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              border: Border(bottom: BorderSide(color: Color(0xFFFED7AA))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top row: Delivery Badge, Order ID, Time, Cancel
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Delivery Badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEA580C),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.delivery_dining_rounded,
                                  size: 13, color: Colors.white),
                              SizedBox(width: 4),
                              Text(
                                'DELIVERY',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10.5,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Order ID
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFFED7AA)),
                          ),
                          child: Text(
                            order.id,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                              color: Color(0xFF9A3412),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              '$timeElapsed ($timeStr)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            icon: const Icon(Icons.close_rounded,
                                size: 18, color: Colors.redAccent),
                            tooltip: 'Cancel Order',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () => _deleteDraft(order),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // Bottom row in Header: Name, Phone & Place (Customer Address)
                Row(
                  children: [
                    const Icon(Icons.person_rounded,
                        size: 15, color: Color(0xFFEA580C)),
                    const SizedBox(width: 5),
                    Text(
                      order.customerName.trim().isNotEmpty &&
                              order.customerName.trim().toLowerCase() != 'walk-in customer' &&
                              order.customerName.trim().toLowerCase() != 'cash customer' &&
                              order.customerName.trim().toLowerCase() != 'cash delivery customer'
                          ? order.customerName.trim()
                          : 'Delivery Customer',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13.5,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    if (order.customerPhone.trim().isNotEmpty) ...[
                      const SizedBox(width: 5),
                      Text(
                        '(${order.customerPhone.trim()})',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                    if (order.customerAddress.trim().isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        width: 1.2,
                        height: 12,
                        color: const Color(0xFFFED7AA),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.location_on_rounded,
                          size: 14, color: Color(0xFFEA580C)),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          order.customerAddress.trim(),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFC2410C),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // 3. Items to Dispatch Table (Same structure as Bill Invoice)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 14),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.receipt_long_outlined,
                            size: 14, color: Colors.black),
                        SizedBox(width: 5),
                        Text(
                          'Items to Dispatch',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${order.totalItemCount} items',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.black,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Divider(height: 1, thickness: 0.8),
                const SizedBox(height: 6),

                // Table Headers (Bill Invoice Structure - Solid Black)
                const Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Text(
                        'Item',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                          color: Colors.black,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'Qty',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                          color: Colors.black,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'Rate',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                          color: Colors.black,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'Total',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Divider(height: 1, thickness: 0.5, color: Colors.grey.shade300),
                const SizedBox(height: 4),

                // Table Rows (All Text in Solid Black)
                ...order.items.map((it) {
                  final qtyStr = it.quantity % 1 == 0
                      ? it.quantity.toInt().toString()
                      : it.quantity.toStringAsFixed(1);

                  final cat = it.product.category.trim();
                  final pName = it.product.name.trim();
                  final itemDisplayName = (cat.isNotEmpty &&
                          cat.toLowerCase() != 'all' &&
                          !pName.toLowerCase().startsWith(cat.toLowerCase()))
                      ? '$cat - $pName'
                      : pName;

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 4,
                          child: Text(
                            itemDisplayName,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.black,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            qtyStr,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.black,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            it.customPrice.toStringAsFixed(2),
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.black,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            it.totalPrice.toStringAsFixed(2),
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              color: Colors.black,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // 4. Delivery Status Row — Pending / Out for Delivery / Delivered
          _buildDeliveryStatusRow(order),

          const SizedBox(height: 4),

          // 5. Amount & Action Buttons Bar (Optimized to prevent any overflow)
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(16)),
              border: Border(top: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Row(
              children: [
                // Total Amount
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Total Bill',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: Colors.black54,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '₹${order.grandTotal.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFC2410C),
                        ),
                      ),
                    ],
                  ),
                ),

                // Actions: Print Slip, Open, Status Button
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Print Slip button (Compact)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.black87,
                        side: BorderSide(color: Colors.grey.shade300),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                      onPressed: () => _printDeliverySlip(order),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.print_outlined, size: 14),
                          SizedBox(width: 3),
                          Text(
                            'Slip',
                            style: TextStyle(
                                fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),

                    // Edit / Re-bill
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFEA580C),
                        side: const BorderSide(color: Color(0xFFFED7AA)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                      onPressed: () {
                        _billingManager.startEditingDeliveryOrder(order);
                        widget.onOpenBilling?.call();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Row(
                              children: [
                                const Icon(Icons.edit_note_rounded,
                                    color: Colors.white, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Editing Delivery #${order.id}. Add items from menu, then tap "Update Order"!',
                                  ),
                                ),
                              ],
                            ),
                            backgroundColor: const Color(0xFFEA580C),
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 4),
                          ),
                        );
                      },
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.edit_rounded, size: 13),
                          SizedBox(width: 3),
                          Text(
                            'Edit',
                            style: TextStyle(
                                fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),

                    // Delivery Status Container (e.g. Pending, Out for Delivery, Delivered)
                    _buildDeliveryStatusButton(order),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Dynamic Delivery Status Button for Amount Row ---
  Widget _buildDeliveryStatusButton(DraftBill order) {
    final status = order.deliveryStatus;

    Color bg;
    Color border;
    Color fg;
    IconData icon;
    String label;

    switch (status) {
      case 'out_for_delivery':
        bg = const Color(0xFFEFF6FF);
        border = const Color(0xFF93C5FD);
        fg = const Color(0xFF1D4ED8);
        icon = Icons.delivery_dining_rounded;
        label = 'Out for Del.';
        break;
      case 'delivered':
        bg = const Color(0xFFECFDF5);
        border = const Color(0xFF6EE7B7);
        fg = const Color(0xFF065F46);
        icon = Icons.check_circle_rounded;
        label = 'Delivered ✓';
        break;
      case 'pending':
      default:
        bg = const Color(0xFFFEF3C7);
        border = const Color(0xFFFCD34D);
        fg = const Color(0xFFB45309);
        icon = Icons.hourglass_empty_rounded;
        label = 'Pending';
        break;
    }

    return PopupMenuButton<String>(
      tooltip: 'Change Delivery Status',
      onSelected: (newStatus) {
        if (newStatus == 'delivered') {
          _markDelivered(order);
        } else {
          _billingManager.updateDraftDeliveryStatus(order.id, newStatus);
        }
      },
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: 'pending',
          child: Row(
            children: [
              Icon(Icons.hourglass_empty_rounded,
                  size: 18, color: Color(0xFFB45309)),
              SizedBox(width: 8),
              Text('Pending',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'out_for_delivery',
          child: Row(
            children: [
              Icon(Icons.delivery_dining_rounded,
                  size: 18, color: Color(0xFF1D4ED8)),
              SizedBox(width: 8),
              Text('Out for Delivery',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'delivered',
          child: Row(
            children: [
              Icon(Icons.check_circle_rounded,
                  size: 18, color: Color(0xFF065F46)),
              SizedBox(width: 8),
              Text('Mark Delivered ✓',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Color(0xFF065F46))),
            ],
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: border, width: 1.1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 3.5),
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(width: 1),
            Icon(Icons.arrow_drop_down_rounded, size: 15, color: fg),
          ],
        ),
      ),
    );
  }

  // --- Delivery Status Toggle Row ---
  Widget _buildDeliveryStatusRow(DraftBill order) {
    final status = order.deliveryStatus;

    // Status config: key, label, icon, activeColor, activeBg
    final statuses = [
      (
        key: 'pending',
        label: 'Pending',
        icon: Icons.hourglass_empty_rounded,
        activeColor: const Color(0xFFB45309),
        activeBg: const Color(0xFFFEF3C7),
        activeBorder: const Color(0xFFFCD34D),
        dot: const Color(0xFFD97706),
      ),
      (
        key: 'out_for_delivery',
        label: 'Out of Delivery',
        icon: Icons.delivery_dining_rounded,
        activeColor: const Color(0xFF1D4ED8),
        activeBg: const Color(0xFFEFF6FF),
        activeBorder: const Color(0xFF93C5FD),
        dot: const Color(0xFF3B82F6),
      ),
      (
        key: 'delivered',
        label: 'Delivered',
        icon: Icons.check_circle_rounded,
        activeColor: const Color(0xFF065F46),
        activeBg: const Color(0xFFECFDF5),
        activeBorder: const Color(0xFF6EE7B7),
        dot: const Color(0xFF059669),
      ),
    ];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.local_shipping_outlined,
                  size: 12, color: Colors.black45),
              SizedBox(width: 4),
              Text(
                'Delivery Status',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.black45,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: statuses.map((s) {
              final isActive = status == s.key;
              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (!isActive) {
                      if (s.key == 'delivered') {
                        _markDelivered(order);
                      } else {
                        _billingManager.updateDraftDeliveryStatus(
                            order.id, s.key);
                      }
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 7),
                    decoration: BoxDecoration(
                      color: isActive ? s.activeBg : Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isActive ? s.activeBorder : Colors.grey.shade200,
                        width: isActive ? 1.5 : 1,
                      ),
                      boxShadow: isActive
                          ? [
                              BoxShadow(
                                color: s.dot.withValues(alpha: 0.15),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              )
                            ]
                          : [],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (isActive)
                              Container(
                                width: 6,
                                height: 6,
                                margin: const EdgeInsets.only(right: 4),
                                decoration: BoxDecoration(
                                  color: s.dot,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            Icon(
                              s.icon,
                              size: 14,
                              color: isActive ? s.activeColor : Colors.grey.shade400,
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          s.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: isActive
                                ? FontWeight.w900
                                : FontWeight.w600,
                            color: isActive
                                ? s.activeColor
                                : Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // --- Tab 0: Standard Drafts Section ---
  Widget _buildDraftsListView(List<DraftBill> drafts) {
    if (drafts.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.teal.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.drafts_outlined,
                  size: 56,
                  color: Colors.teal.shade600,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _searchQuery.isEmpty
                    ? 'No Draft Bills'
                    : 'No Drafts Matching "$_searchQuery"',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Colors.teal.shade900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _searchQuery.isEmpty
                    ? 'When you hold a bill in the Billing Screen, it will appear here so you can resume it anytime.'
                    : 'Try searching with customer name, phone number, or item name.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                  height: 1.4,
                ),
              ),
              if (_searchQuery.isEmpty) ...[
                const SizedBox(height: 20),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.teal.shade800,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 11,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.point_of_sale, size: 18),
                  label: const Text('Go to Billing'),
                  onPressed: () => widget.onOpenBilling?.call(),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      itemCount: drafts.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final draft = drafts[index];
        return _buildDraftCard(draft);
      },
    );
  }

  // --- Standard Draft Card ---
  Widget _buildDraftCard(DraftBill draft) {
    final timeStr = formatTime12h(draft.dateTime);
    final dateStr =
        '${draft.dateTime.day.toString().padLeft(2, '0')}/${draft.dateTime.month.toString().padLeft(2, '0')}/${draft.dateTime.year}';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.teal.shade200, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Card Top Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.teal.shade50.withValues(alpha: 0.5),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(15)),
              border: Border(bottom: BorderSide(color: Colors.teal.shade100)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.teal.shade800,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        draft.id,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$dateStr • $timeStr',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline,
                      size: 20, color: Colors.red),
                  tooltip: 'Delete Draft',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => _deleteDraft(draft),
                ),
              ],
            ),
          ),

          // Card Middle Body
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.person_outline,
                        size: 16, color: Colors.teal),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        draft.customerName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    if (draft.customerPhone.isNotEmpty) ...[
                      const Icon(Icons.phone_outlined,
                          size: 14, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text(
                        draft.customerPhone,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),

                const SizedBox(height: 10),

                // Items list summary
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: draft.items.map((it) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Text(
                        '${it.product.name} × ${it.quantity.toInt()}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 14),

                // Amount & Open Bill Button
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total (${draft.totalItemCount} items)',
                          style: TextStyle(
                              fontSize: 11.5, color: Colors.grey.shade600),
                        ),
                        Text(
                          '₹${draft.grandTotal.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: Colors.teal.shade900,
                          ),
                        ),
                      ],
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.teal.shade800,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 9),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text(
                        'Open Bill',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                      onPressed: () => _resumeDraft(draft),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
