import 'package:flutter/material.dart';
import '../models/invoice.dart';
import '../services/billing_manager.dart';
import '../services/printer_service.dart';
import 'printer_selection_dialog.dart';
import 'delete_invoice_dialog.dart';

class BillReceiptDialog extends StatefulWidget {
  final Invoice invoice;
  final bool isDeleted;

  const BillReceiptDialog({
    super.key,
    required this.invoice,
    this.isDeleted = false,
  });

  @override
  State<BillReceiptDialog> createState() => _BillReceiptDialogState();
}

class _BillReceiptDialogState extends State<BillReceiptDialog> {
  final PrinterService _printerService = PrinterService();
  bool _isPrinting = false;

  String _formatDateTime(DateTime dt) {
    final year = dt.year;
    final month = dt.month.toString().padLeft(2, '0');
    final day = dt.day.toString().padLeft(2, '0');
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$day-$month-$year $hour:$minute';
  }

  Future<void> _handlePrint() async {
    setState(() => _isPrinting = true);

    // 1. Request permissions and ensure printer is connected
    await _printerService.requestPermissions();

    bool connected = await _printerService.isConnected();
    if (!connected) {
      connected = await _printerService.autoConnect();
    }

    // 2. If not connected, prompt device selection dialog
    if (!connected) {
      if (mounted) {
        setState(() => _isPrinting = false);
        final selected = await PrinterSelectionDialog.show(context);
        if (selected == true) {
          _handlePrint();
        }
      }
      return;
    }


    // 4. Send print bytes to thermal printer
    try {
      final success = await _printerService.printInvoice(widget.invoice);
      if (mounted) {
        setState(() => _isPrinting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success
                  ? 'Bill printed successfully on 80mm thermal printer! 🖨️'
                  : 'Failed to print. Check printer paper or Bluetooth connection.',
            ),
            backgroundColor: success ? Colors.teal.shade800 : Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isPrinting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Printer error: $e'),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _handleRecoverBill(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.restore_rounded, color: Color(0xFF059669), size: 24),
            SizedBox(width: 8),
            Text('Recover Bill?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Do you want to restore Bill #${widget.invoice.id} back to Active Sales History?',
              style: const TextStyle(fontSize: 13.5, height: 1.4),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFA7F3D0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Bill Total:', style: TextStyle(fontSize: 12.5, color: Colors.black87)),
                      Text(
                        '₹${widget.invoice.grandTotal.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF065F46),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    '• Amount will be re-added to total sales.\n• Bill count will be increased.\n• Product stock will be updated.',
                    style: TextStyle(fontSize: 11.5, color: Colors.black54, height: 1.3),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF059669)),
            icon: const Icon(Icons.restore_rounded, size: 16),
            label: const Text('Recover Bill'),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final nav = Navigator.of(context);
      final messenger = ScaffoldMessenger.of(context);
      await BillingManager().restoreInvoice(widget.invoice.id);
      nav.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Bill #${widget.invoice.id} successfully recovered to Active Sales!'),
          backgroundColor: const Color(0xFF059669),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final invoice = widget.invoice;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.isDeleted) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 10),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade300),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.cancel_outlined, size: 16, color: Colors.red.shade700),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'DELETED BILL (NOT IN SALES)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: Colors.red.shade700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => _handleRecoverBill(context),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFF059669),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.restore_rounded, size: 13, color: Colors.white),
                              SizedBox(width: 4),
                              Text(
                                'Recover',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              // Store Header
              const Text(
                'PLATANO AVIL MILK',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.1,
                  color: Colors.black,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 3),
              const Text(
                'Kollanpadi, Ponnani\nMob: +91 9605067612',
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF1F2937),
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const Divider(thickness: 1, height: 24),

              // Delivery Order Banner
              if (invoice.isDelivery) ...[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFEA580C), width: 1.2),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.delivery_dining_rounded, size: 20, color: Color(0xFFEA580C)),
                      SizedBox(width: 8),
                      Text(
                        'DELIVERY ORDER',
                        style: TextStyle(
                          color: Color(0xFFC2410C),
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Invoice Details
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Bill No: ${invoice.id}',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Colors.black),
                  ),
                  Text(
                    _formatDateTime(invoice.dateTime),
                    style: const TextStyle(color: Colors.black54, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Customer: ${invoice.customerName}',
                    style: const TextStyle(fontSize: 13),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (invoice.isDelivery) ...[
                        Container(
                          margin: const EdgeInsets.only(right: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEA580C),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'Delivery',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                      Text(
                        'Mode: ${invoice.paymentMethod}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.teal.shade700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (invoice.customerPhone.isNotEmpty) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Phone: ${invoice.customerPhone}',
                    style: const TextStyle(fontSize: 12, color: Colors.black87),
                  ),
                ),
              ],
              if (invoice.customerAddress.isNotEmpty) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Address: ${invoice.customerAddress}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black87),
                  ),
                ),
              ],
              const Divider(thickness: 1, height: 24),

              // Table Headers
              const Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: Text('Item', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: Colors.black)),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text('Qty', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: Colors.black)),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text('Rate', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: Colors.black)),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text('Total', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: Colors.black)),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Table Rows
              ...invoice.items.map((item) {
                final qtyStr = item.quantity % 1 == 0
                    ? item.quantity.toInt().toString()
                    : item.quantity.toStringAsFixed(1);

                final cat = item.product.category.trim();
                final pName = item.product.name.trim();
                final itemDisplayName = (cat.isNotEmpty &&
                        cat.toLowerCase() != 'all' &&
                        !pName.toLowerCase().startsWith(cat.toLowerCase()))
                    ? '$cat - $pName'
                    : pName;

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 4,
                        child: Text(
                          itemDisplayName,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.black87),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          qtyStr,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.black87),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          item.customPrice.toStringAsFixed(2),
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.black87),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          item.totalPrice.toStringAsFixed(2),
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Colors.black),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const Divider(thickness: 1, height: 24),

              // Subtotal & Discount
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Subtotal:', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                  Text(invoice.subtotal.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.black)),
                ],
              ),
              const SizedBox(height: 4),
              if (invoice.discount > 0) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Discount:', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                    Text('-${invoice.discount.toStringAsFixed(2)}', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 4),
              ],

              // Small text breakdown above Grand Total (no container)
              if (invoice.paymentMethod.toLowerCase() == 'split' ||
                  ((invoice.cashAmount > 0 ? 1 : 0) +
                          (invoice.upiAmount > 0 ? 1 : 0) +
                          (invoice.cardAmount > 0 ? 1 : 0)) >
                      1) ...[
                if (invoice.cashAmount > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 1.5),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Cash:',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                        Text(
                          '₹${invoice.cashAmount.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (invoice.upiAmount > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 1.5),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'UPI / GPay:',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                        Text(
                          '₹${invoice.upiAmount.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (invoice.cardAmount > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 1.5),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Card:',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                        Text(
                          '₹${invoice.cardAmount.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 5),
              ],

              // Grand Total
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.teal.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.teal.shade300),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'GRAND TOTAL',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16.5, color: Colors.black),
                    ),
                    Text(
                      invoice.grandTotal.toStringAsFixed(2),
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 21,
                        color: Colors.teal.shade900,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),
              const Text(
                '--- Thank You! Visit Again ---',
                style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: Colors.black87, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 20),

              // Actions
              Row(
                children: [
                  // Print Button
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.teal.shade800,
                        side: BorderSide(color: Colors.teal.shade700),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: _isPrinting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.print_rounded),
                      label: Text(
                        _isPrinting ? 'Printing...' : 'Print',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onPressed: _isPrinting ? null : _handlePrint,
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Quick Printer Settings / Connect button
                  IconButton.outlined(
                    tooltip: 'Printer Settings',
                    style: IconButton.styleFrom(
                      side: BorderSide(color: Colors.teal.shade700),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: Icon(Icons.bluetooth_audio_rounded, color: Colors.teal.shade800, size: 20),
                    onPressed: () => PrinterSelectionDialog.show(context),
                  ),
                  const SizedBox(width: 8),

                  // Delete Button (Only for active bills)
                  if (!widget.isDeleted) ...[
                    IconButton.outlined(
                      tooltip: 'Delete Bill',
                      style: IconButton.styleFrom(
                        side: BorderSide(color: Colors.red.shade300),
                        backgroundColor: Colors.red.shade50,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: Icon(Icons.delete_outline_rounded, color: Colors.red.shade700, size: 20),
                      onPressed: () async {
                        final nav = Navigator.of(context);
                        final deleted = await DeleteInvoiceDialog.show(context, widget.invoice);
                        if (deleted == true && mounted) {
                          nav.pop();
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                  ] else ...[
                    // Recover Button (Only for deleted bills)
                    IconButton.outlined(
                      tooltip: 'Recover Bill',
                      style: IconButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFA7F3D0)),
                        backgroundColor: const Color(0xFFECFDF5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.restore_rounded, color: Color(0xFF059669), size: 20),
                      onPressed: () => _handleRecoverBill(context),
                    ),
                    const SizedBox(width: 8),
                  ],

                  // Done Button
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.teal.shade800,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Done', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
