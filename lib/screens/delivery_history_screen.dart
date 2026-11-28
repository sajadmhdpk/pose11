import 'package:flutter/material.dart';
import '../models/invoice.dart';
import '../services/billing_manager.dart';
import '../utils/date_time_formatter.dart';
import '../widgets/bill_receipt_dialog.dart';

enum DeliveryDateFilter { all, today, yesterday, thisWeek, thisMonth }

class DeliveryHistoryScreen extends StatefulWidget {
  const DeliveryHistoryScreen({super.key});

  @override
  State<DeliveryHistoryScreen> createState() => _DeliveryHistoryScreenState();
}

class _DeliveryHistoryScreenState extends State<DeliveryHistoryScreen> {
  final BillingManager _billingManager = BillingManager();
  final TextEditingController _searchController = TextEditingController();

  DeliveryDateFilter _selectedFilter = DeliveryDateFilter.all;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _formatDateTime(DateTime dt) => formatDateTime12h(dt);

  bool _matchesDateFilter(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final invoiceDate = DateTime(dt.year, dt.month, dt.day);

    switch (_selectedFilter) {
      case DeliveryDateFilter.today:
        return invoiceDate.isAtSameMomentAs(today);
      case DeliveryDateFilter.yesterday:
        final yesterday = today.subtract(const Duration(days: 1));
        return invoiceDate.isAtSameMomentAs(yesterday);
      case DeliveryDateFilter.thisWeek:
        final weekAgo = today.subtract(const Duration(days: 7));
        return !invoiceDate.isBefore(weekAgo) && !invoiceDate.isAfter(today);
      case DeliveryDateFilter.thisMonth:
        return dt.year == now.year && dt.month == now.month;
      case DeliveryDateFilter.all:
        return true;
    }
  }

  String _filterLabel(DeliveryDateFilter filter) {
    switch (filter) {
      case DeliveryDateFilter.all:
        return 'All';
      case DeliveryDateFilter.today:
        return 'Today';
      case DeliveryDateFilter.yesterday:
        return 'Yesterday';
      case DeliveryDateFilter.thisWeek:
        return 'This Week';
      case DeliveryDateFilter.thisMonth:
        return 'This Month';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Delivery Order History'),
      ),
      body: ListenableBuilder(
        listenable: _billingManager,
        builder: (context, _) {
          final allDeliveries = _billingManager.invoices
              .where((inv) => inv.isDelivery)
              .toList();

          final filtered = allDeliveries.where((inv) {
            if (!_matchesDateFilter(inv.dateTime)) return false;
            if (_searchQuery.isEmpty) return true;
            final q = _searchQuery.toLowerCase();
            return inv.id.toLowerCase().contains(q) ||
                inv.customerName.toLowerCase().contains(q) ||
                inv.customerPhone.toLowerCase().contains(q) ||
                inv.customerAddress.toLowerCase().contains(q);
          }).toList();

          final totalAmount = filtered.fold<double>(
            0.0,
            (total, inv) => total + inv.grandTotal,
          );

          return Column(
            children: [
              // Summary Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.teal.shade900, Colors.teal.shade700],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(
                        children: [
                          const Text(
                            'Delivery Orders',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${filtered.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      Container(height: 36, width: 1, color: Colors.white24),
                      Column(
                        children: [
                          const Text(
                            'Total Delivery Sales',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '₹${totalAmount.toStringAsFixed(0)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Search Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search by customer, phone, address, or bill ID...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val.trim()),
                ),
              ),

              // Date Filter Chips
              SizedBox(
                height: 48,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  itemCount: DeliveryDateFilter.values.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final filter = DeliveryDateFilter.values[index];
                    final isSelected = _selectedFilter == filter;
                    return ChoiceChip(
                      label: Text(_filterLabel(filter)),
                      selected: isSelected,
                      selectedColor: Colors.teal.shade100,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() => _selectedFilter = filter);
                        }
                      },
                    );
                  },
                ),
              ),

              const Divider(height: 1),

              // Delivery Orders List
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.delivery_dining_outlined,
                              size: 64,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No delivery orders found',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final inv = filtered[index];
                          return _DeliveryInvoiceCard(
                            invoice: inv,
                            formattedDate: _formatDateTime(inv.dateTime),
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (_) =>
                                    BillReceiptDialog(invoice: inv),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DeliveryInvoiceCard extends StatelessWidget {
  final Invoice invoice;
  final String formattedDate;
  final VoidCallback onTap;

  const _DeliveryInvoiceCard({
    required this.invoice,
    required this.formattedDate,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.delivery_dining_rounded,
                        size: 18,
                        color: Colors.teal.shade800,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        invoice.id,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14.5,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '₹${invoice.grandTotal.toStringAsFixed(0)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      color: Colors.teal.shade900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                invoice.customerName,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              if (invoice.customerPhone.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  invoice.customerPhone,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
              if (invoice.customerAddress.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  invoice.customerAddress,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    formattedDate,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.teal.shade50,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${invoice.paymentMethod} • ${invoice.totalItemCount} items',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.teal.shade900,
                      ),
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
