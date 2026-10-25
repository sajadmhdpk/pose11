import 'package:flutter/material.dart';
import '../models/invoice.dart';
import '../services/billing_manager.dart';
import '../widgets/bill_receipt_dialog.dart';

enum HistoryDateFilter { today, yesterday, thisWeek, thisMonth, custom, all }
enum HistoryTab { sales, deleted }

class AllHistoryScreen extends StatefulWidget {
  const AllHistoryScreen({super.key});

  @override
  State<AllHistoryScreen> createState() => _AllHistoryScreenState();
}

class _AllHistoryScreenState extends State<AllHistoryScreen> {
  final BillingManager _billingManager = BillingManager();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _deletedSearchController = TextEditingController();

  HistoryTab _currentTab = HistoryTab.sales;

  // Active Sales Filters
  HistoryDateFilter _selectedFilter = HistoryDateFilter.all;
  DateTimeRange? _customDateRange;
  String _selectedPaymentMethod = 'All';
  String _searchQuery = '';

  // Deleted Bills Filters (Calendar / Date set)
  HistoryDateFilter _deletedDateFilter = HistoryDateFilter.all;
  DateTimeRange? _deletedCustomDateRange;
  String _deletedSearchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    _deletedSearchController.dispose();
    super.dispose();
  }

  String _formatDateTime(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final year = dt.year;
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$day-$month-$year $hour:$minute';
  }

  String _formatDateOnly(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final year = dt.year;
    return '$day-$month-$year';
  }

  // --- Active Sales Date Filter Logic ---
  bool _matchesDateFilter(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final invoiceDate = DateTime(dt.year, dt.month, dt.day);

    switch (_selectedFilter) {
      case HistoryDateFilter.today:
        return invoiceDate.isAtSameMomentAs(today);

      case HistoryDateFilter.yesterday:
        final yesterday = today.subtract(const Duration(days: 1));
        return invoiceDate.isAtSameMomentAs(yesterday);

      case HistoryDateFilter.thisWeek:
        final weekAgo = today.subtract(const Duration(days: 7));
        return (invoiceDate.isAtSameMomentAs(weekAgo) || invoiceDate.isAfter(weekAgo)) &&
               (invoiceDate.isAtSameMomentAs(today) || invoiceDate.isBefore(today));

      case HistoryDateFilter.thisMonth:
        return dt.year == now.year && dt.month == now.month;

      case HistoryDateFilter.custom:
        if (_customDateRange == null) return true;
        final s = DateTime(
          _customDateRange!.start.year,
          _customDateRange!.start.month,
          _customDateRange!.start.day,
        );
        final e = DateTime(
          _customDateRange!.end.year,
          _customDateRange!.end.month,
          _customDateRange!.end.day,
        );
        return (invoiceDate.isAtSameMomentAs(s) || invoiceDate.isAfter(s)) &&
               (invoiceDate.isAtSameMomentAs(e) || invoiceDate.isBefore(e));

      case HistoryDateFilter.all:
        return true;
    }
  }

  // --- Deleted Bills Calendar / Date Filter Logic ---
  bool _matchesDeletedDateFilter(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final invoiceDate = DateTime(dt.year, dt.month, dt.day);

    switch (_deletedDateFilter) {
      case HistoryDateFilter.today:
        return invoiceDate.isAtSameMomentAs(today);

      case HistoryDateFilter.yesterday:
        final yesterday = today.subtract(const Duration(days: 1));
        return invoiceDate.isAtSameMomentAs(yesterday);

      case HistoryDateFilter.thisWeek:
        final weekAgo = today.subtract(const Duration(days: 7));
        return (invoiceDate.isAtSameMomentAs(weekAgo) || invoiceDate.isAfter(weekAgo)) &&
               (invoiceDate.isAtSameMomentAs(today) || invoiceDate.isBefore(today));

      case HistoryDateFilter.thisMonth:
        return dt.year == now.year && dt.month == now.month;

      case HistoryDateFilter.custom:
        if (_deletedCustomDateRange == null) return true;
        final s = DateTime(
          _deletedCustomDateRange!.start.year,
          _deletedCustomDateRange!.start.month,
          _deletedCustomDateRange!.start.day,
        );
        final e = DateTime(
          _deletedCustomDateRange!.end.year,
          _deletedCustomDateRange!.end.month,
          _deletedCustomDateRange!.end.day,
        );
        return (invoiceDate.isAtSameMomentAs(s) || invoiceDate.isAfter(s)) &&
               (invoiceDate.isAtSameMomentAs(e) || invoiceDate.isBefore(e));

      case HistoryDateFilter.all:
        return true;
    }
  }

  /// Pick a single date directly from calendar
  Future<void> _pickSingleDate({required bool isSales}) async {
    final now = DateTime.now();
    final initialDate = isSales
        ? (_customDateRange?.start ?? now)
        : (_deletedCustomDateRange?.start ?? now);

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      helpText: isSales ? 'Select Date for Sales' : 'Select Date for Deleted Bills',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: isSales ? Colors.teal.shade800 : Colors.red.shade800,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black87,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        if (isSales) {
          _customDateRange = DateTimeRange(start: picked, end: picked);
          _selectedFilter = HistoryDateFilter.custom;
        } else {
          _deletedCustomDateRange = DateTimeRange(start: picked, end: picked);
          _deletedDateFilter = HistoryDateFilter.custom;
        }
      });
    }
  }

  /// Pick a custom date range from calendar
  Future<void> _pickCustomDateRange({required bool isSales}) async {
    final now = DateTime.now();
    final initialRange = isSales
        ? (_customDateRange ?? DateTimeRange(start: now.subtract(const Duration(days: 7)), end: now))
        : (_deletedCustomDateRange ?? DateTimeRange(start: now.subtract(const Duration(days: 7)), end: now));

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: initialRange,
      helpText: isSales ? 'Select Active Sales Date Range' : 'Select Calendar Date for Deleted Bills',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: isSales ? Colors.teal.shade800 : Colors.red.shade800,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black87,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        if (isSales) {
          _customDateRange = picked;
          _selectedFilter = HistoryDateFilter.custom;
        } else {
          _deletedCustomDateRange = picked;
          _deletedDateFilter = HistoryDateFilter.custom;
        }
      });
    }
  }

  /// Show quick modal offering Single Date or Date Range selection
  void _showCalendarChoiceDialog({required bool isSales}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isSales ? 'Filter Sales by Calendar' : 'Filter Deleted by Calendar',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                      color: isSales ? Colors.teal.shade900 : Colors.red.shade900,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                tileColor: isSales
                    ? Colors.teal.shade50.withValues(alpha: 0.5)
                    : Colors.red.shade50.withValues(alpha: 0.5),
                leading: CircleAvatar(
                  backgroundColor: isSales ? Colors.teal.shade800 : Colors.red.shade800,
                  child: const Icon(Icons.calendar_today_rounded, color: Colors.white, size: 20),
                ),
                title: const Text('Pick Single Date', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Pick any specific date to view its bills'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickSingleDate(isSales: isSales);
                },
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                tileColor: Colors.grey.shade50,
                leading: CircleAvatar(
                  backgroundColor: isSales ? Colors.teal.shade700 : Colors.red.shade700,
                  child: const Icon(Icons.date_range_rounded, color: Colors.white, size: 20),
                ),
                title: const Text('Pick Date Range', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Pick start and end date (e.g. 1st to 15th)'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickCustomDateRange(isSales: isSales);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  String _getDateFilterLabel() {
    switch (_selectedFilter) {
      case HistoryDateFilter.today:
        return "Today's Bills";
      case HistoryDateFilter.yesterday:
        return "Yesterday's Bills";
      case HistoryDateFilter.thisWeek:
        return "Past 7 Days Bills";
      case HistoryDateFilter.thisMonth:
        return "This Month's Bills";
      case HistoryDateFilter.custom:
        if (_customDateRange != null) {
          final s = _formatDateOnly(_customDateRange!.start);
          final e = _formatDateOnly(_customDateRange!.end);
          if (s == e) {
            return 'Bills for $s';
          }
          return '$s to $e';
        }
        return 'Custom Date';
      case HistoryDateFilter.all:
        return 'All Time History';
    }
  }

  String _getDeletedDateFilterLabel() {
    switch (_deletedDateFilter) {
      case HistoryDateFilter.today:
        return "Today's Deleted Bills";
      case HistoryDateFilter.yesterday:
        return "Yesterday's Deleted Bills";
      case HistoryDateFilter.thisWeek:
        return "Past 7 Days Deleted";
      case HistoryDateFilter.thisMonth:
        return "This Month's Deleted";
      case HistoryDateFilter.custom:
        if (_deletedCustomDateRange != null) {
          final s = _formatDateOnly(_deletedCustomDateRange!.start);
          final e = _formatDateOnly(_deletedCustomDateRange!.end);
          if (s == e) {
            return 'Deleted on $s';
          }
          return '$s to $e';
        }
        return 'Custom Date Range';
      case HistoryDateFilter.all:
        return 'All Time Deleted';
    }
  }

  Future<void> _confirmClearAllDeleted(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.delete_forever, color: Colors.red, size: 24),
            SizedBox(width: 8),
            Text('Clear Deleted History?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          ],
        ),
        content: const Text(
          'Are you sure you want to permanently clear all deleted bills? This action cannot be undone.',
          style: TextStyle(fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear All Permanently'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _billingManager.clearAllDeletedInvoices();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Deleted history cleared permanently.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _billingManager,
      builder: (context, _) {
        final allInvoices = _billingManager.invoices;
        final deletedInvoices = _billingManager.deletedInvoices;

        // Filter active invoices
        final filteredInvoices = allInvoices.where((inv) {
          // Date Filter
          if (!_matchesDateFilter(inv.dateTime)) return false;

          // Payment Method Filter
          if (_selectedPaymentMethod != 'All' &&
              inv.paymentMethod.toLowerCase() != _selectedPaymentMethod.toLowerCase()) {
            return false;
          }

          // Search Query Filter
          if (_searchQuery.isNotEmpty) {
            final query = _searchQuery.toLowerCase().trim();
            final idMatch = inv.id.toLowerCase().contains(query);
            final nameMatch = inv.customerName.toLowerCase().contains(query);
            final phoneMatch = inv.customerPhone.toLowerCase().contains(query);
            final itemMatch = inv.items.any((it) => it.product.name.toLowerCase().contains(query));
            if (!idMatch && !nameMatch && !phoneMatch && !itemMatch) return false;
          }

          return true;
        }).toList();

        // Calculate Active Totals
        final totalAmount = filteredInvoices.fold(0.0, (sum, inv) => sum + inv.grandTotal);
        final totalBillsCount = filteredInvoices.length;

        final cashSales = filteredInvoices.fold(0.0, (sum, inv) {
          if (inv.cashAmount > 0) return sum + inv.cashAmount;
          if (inv.paymentMethod.toLowerCase() == 'cash') return sum + inv.grandTotal;
          return sum;
        });

        final upiSales = filteredInvoices.fold(0.0, (sum, inv) {
          if (inv.upiAmount > 0) return sum + inv.upiAmount;
          if (inv.paymentMethod.toLowerCase() == 'upi') return sum + inv.grandTotal;
          return sum;
        });

        final cardSales = filteredInvoices.fold(0.0, (sum, inv) {
          if (inv.cardAmount > 0) return sum + inv.cardAmount;
          if (inv.paymentMethod.toLowerCase() == 'card') return sum + inv.grandTotal;
          return sum;
        });

        // Filter deleted invoices
        final filteredDeleted = deletedInvoices.where((inv) {
          if (!_matchesDeletedDateFilter(inv.dateTime)) return false;

          if (_deletedSearchQuery.isNotEmpty) {
            final query = _deletedSearchQuery.toLowerCase().trim();
            final idMatch = inv.id.toLowerCase().contains(query);
            final nameMatch = inv.customerName.toLowerCase().contains(query);
            final phoneMatch = inv.customerPhone.toLowerCase().contains(query);
            final itemMatch = inv.items.any((it) => it.product.name.toLowerCase().contains(query));
            if (!idMatch && !nameMatch && !phoneMatch && !itemMatch) return false;
          }
          return true;
        }).toList();

        final totalDeletedAmount = filteredDeleted.fold(0.0, (sum, inv) => sum + inv.grandTotal);

        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: AppBar(
            toolbarHeight: 65,
            elevation: 1,
            backgroundColor: _currentTab == HistoryTab.sales ? Colors.teal.shade800 : Colors.red.shade900,
            foregroundColor: Colors.white,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _currentTab == HistoryTab.sales ? 'All Sales History' : 'Deleted Bills History',
                  style: const TextStyle(fontSize: 18.5, fontWeight: FontWeight.bold),
                ),
                Text(
                  _currentTab == HistoryTab.sales
                      ? 'Filter by date & review active sales'
                      : 'Bills deleted & deducted from sales totals',
                  style: const TextStyle(fontSize: 11.5, color: Colors.white70),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: _currentTab == HistoryTab.sales
                    ? 'Calendar Date Filter'
                    : 'Calendar Filter for Deleted Bills',
                icon: const Icon(Icons.date_range_rounded),
                onPressed: () => _showCalendarChoiceDialog(isSales: _currentTab == HistoryTab.sales),
              ),
              const SizedBox(width: 8),
            ],
          ),
          // CustomScrollView makes the ENTIRE page (header, cards, filters, list) scroll together seamlessly!
          body: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              // 1. Top Segmented Switcher: Active Sales vs Deleted History
              SliverToBoxAdapter(
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Row(
                      children: [
                        // Active Sales Tab
                        Expanded(
                          child: InkWell(
                            onTap: () => setState(() => _currentTab = HistoryTab.sales),
                            borderRadius: BorderRadius.circular(9),
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _currentTab == HistoryTab.sales ? Colors.teal.shade800 : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                                boxShadow: _currentTab == HistoryTab.sales
                                    ? [
                                        BoxShadow(
                                          color: Colors.teal.withValues(alpha: 0.25),
                                          blurRadius: 4,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.receipt_long,
                                    size: 16,
                                    color: _currentTab == HistoryTab.sales ? Colors.white : Colors.grey.shade700,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Active Sales (${allInvoices.length})',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: _currentTab == HistoryTab.sales ? Colors.white : Colors.grey.shade700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        // Deleted History Tab
                        Expanded(
                          child: InkWell(
                            onTap: () => setState(() => _currentTab = HistoryTab.deleted),
                            borderRadius: BorderRadius.circular(9),
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _currentTab == HistoryTab.deleted ? Colors.red.shade700 : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                                boxShadow: _currentTab == HistoryTab.deleted
                                    ? [
                                        BoxShadow(
                                          color: Colors.red.withValues(alpha: 0.25),
                                          blurRadius: 4,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.delete_outline_rounded,
                                    size: 16,
                                    color: _currentTab == HistoryTab.deleted ? Colors.white : Colors.grey.shade700,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Deleted Bills (${deletedInvoices.length})',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: _currentTab == HistoryTab.deleted ? Colors.white : Colors.grey.shade700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              if (_currentTab == HistoryTab.sales) ...[
                // --- ACTIVE SALES SLIVERS ---
                // 2. Date Filter Chips
                SliverToBoxAdapter(
                  child: Container(
                    color: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip('All Time', HistoryDateFilter.all),
                          const SizedBox(width: 8),
                          _buildFilterChip('Today', HistoryDateFilter.today),
                          const SizedBox(width: 8),
                          _buildFilterChip('Yesterday', HistoryDateFilter.yesterday),
                          const SizedBox(width: 8),
                          _buildFilterChip('This Week', HistoryDateFilter.thisWeek),
                          const SizedBox(width: 8),
                          _buildFilterChip('This Month', HistoryDateFilter.thisMonth),
                          const SizedBox(width: 8),
                          _buildSingleDateChip(isSales: true),
                          const SizedBox(width: 8),
                          _buildDateRangeChip(isSales: true), /*
                                children: [
                                  Icon(
                                    Icons.calendar_month,
                                    size: 16,
                                    color: _selectedFilter == HistoryDateFilter.custom
                                      ? Colors.white
                                      : Colors.teal.shade900,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _selectedFilter == HistoryDateFilter.custom && _customDateRange != null
                                        ? '${_formatDateOnly(_customDateRange!.start)} - ${_formatDateOnly(_customDateRange!.end)}'
                                        : 'Custom Range...',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: _selectedFilter == HistoryDateFilter.custom
                                          ? Colors.white
                                          : Colors.teal.shade900,
                                    ),
                                  ),
                        */ ],
                      ),
                    ),
                  ),
                ),

                // 3. Active Summary Card
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.teal.shade900, Colors.teal.shade700],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.teal.withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(Icons.event_note, color: Colors.white, size: 16),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _getDateFilterLabel(),
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '$totalBillsCount Invoices',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Divider(color: Colors.white24, height: 22),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              // Total Amount
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Total Revenue',
                                    style: TextStyle(color: Colors.white70, fontSize: 12.5),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '₹${totalAmount.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                ],
                              ),
                              Container(height: 38, width: 1, color: Colors.white24),
                              // Total Bills
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Total Bills',
                                    style: TextStyle(color: Colors.white70, fontSize: 12.5),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '$totalBillsCount',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Payment Mode Breakdown
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _buildPaymentMiniStat('Cash', cashSales),
                                Container(height: 16, width: 1, color: Colors.white30),
                                _buildPaymentMiniStat('UPI', upiSales),
                                Container(height: 16, width: 1, color: Colors.white30),
                                _buildPaymentMiniStat('Card', cardSales),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // 4. Search & Filter Bar
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            onChanged: (val) => setState(() => _searchQuery = val),
                            decoration: InputDecoration(
                              hintText: 'Search bill #, customer name, phone...',
                              hintStyle: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                              prefixIcon: const Icon(Icons.search, size: 20, color: Colors.teal),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 18),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _searchQuery = '');
                                      },
                                    )
                                  : null,
                              isDense: true,
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: Colors.grey.shade300),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: Colors.grey.shade300),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Colors.teal, width: 1.5),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Payment Filter Dropdown
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedPaymentMethod,
                              icon: const Icon(Icons.filter_list, size: 18, color: Colors.teal),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                              items: const [
                                DropdownMenuItem(value: 'All', child: Text('All Pay')),
                                DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                                DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                                DropdownMenuItem(value: 'Card', child: Text('Card')),
                              ],
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedPaymentMethod = val);
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 6)),

                // 5. Invoices List or Empty State (Scrolls seamlessly together with headers!)
                if (filteredInvoices.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.receipt_long_outlined, size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              _searchQuery.isNotEmpty
                                  ? 'No bills match "$_searchQuery"'
                                  : 'No bills in this date range',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(foregroundColor: Colors.teal),
                              icon: const Icon(Icons.refresh, size: 18),
                              label: const Text('Show All History'),
                              onPressed: () {
                                setState(() {
                                  _selectedFilter = HistoryDateFilter.all;
                                  _selectedPaymentMethod = 'All';
                                  _searchController.clear();
                                  _searchQuery = '';
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                    sliver: SliverList.separated(
                      itemCount: filteredInvoices.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        return _buildInvoiceCard(context, filteredInvoices[index]);
                      },
                    ),
                  ),
              ] else ...[
                // --- DELETED HISTORY SLIVERS ---
                // 2. Calendar / Date Filter Chips for Deleted Bills
                SliverToBoxAdapter(
                  child: Container(
                    color: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildDeletedFilterChip('All Time', HistoryDateFilter.all),
                          const SizedBox(width: 8),
                          _buildDeletedFilterChip('Today', HistoryDateFilter.today),
                          const SizedBox(width: 8),
                          _buildDeletedFilterChip('Yesterday', HistoryDateFilter.yesterday),
                          const SizedBox(width: 8),
                          _buildDeletedFilterChip('This Week', HistoryDateFilter.thisWeek),
                          const SizedBox(width: 8),
                          _buildDeletedFilterChip('This Month', HistoryDateFilter.thisMonth),
                          const SizedBox(width: 8),
                          _buildSingleDateChip(isSales: false),
                          const SizedBox(width: 8),
                          _buildDateRangeChip(isSales: false),
                        ],
                      ),
                    ),
                  ),
                ),

                // 3. Deleted Summary Card
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.red.shade900, Colors.red.shade700],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.red.withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(Icons.event_note, color: Colors.white, size: 16),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _getDeletedDateFilterLabel(),
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              if (deletedInvoices.isNotEmpty)
                                InkWell(
                                  onTap: () => _confirmClearAllDeleted(context),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.25),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.delete_forever, size: 13, color: Colors.white),
                                        SizedBox(width: 3),
                                        Text(
                                          'Clear All',
                                          style: TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const Divider(color: Colors.white24, height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Deleted Revenue',
                                    style: TextStyle(color: Colors.white70, fontSize: 12.5),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '₹${totalDeletedAmount.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                ],
                              ),
                              Container(height: 36, width: 1, color: Colors.white24),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Deleted Bills',
                                    style: TextStyle(color: Colors.white70, fontSize: 12.5),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${filteredDeleted.length}',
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
                        ],
                      ),
                    ),
                  ),
                ),

                // 4. Search bar for deleted bills
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: TextField(
                      controller: _deletedSearchController,
                      onChanged: (val) => setState(() => _deletedSearchQuery = val),
                      decoration: InputDecoration(
                        hintText: 'Search deleted bill #, customer name...',
                        hintStyle: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                        prefixIcon: const Icon(Icons.search, size: 20, color: Colors.red),
                        suffixIcon: _deletedSearchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  _deletedSearchController.clear();
                                  setState(() => _deletedSearchQuery = '');
                                },
                              )
                            : null,
                        isDense: true,
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.red, width: 1.5),
                        ),
                      ),
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 6)),

                // 5. Deleted Bills List or Empty State (Scrolls seamlessly together!)
                if (filteredDeleted.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.delete_outline_rounded, size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              _deletedSearchQuery.isNotEmpty
                                  ? 'No deleted bills match "$_deletedSearchQuery"'
                                  : 'No deleted bills in this date range',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Bills deleted from bill invoice dialog will appear here',
                              style: TextStyle(fontSize: 12.5, color: Colors.grey),
                            ),
                            if (_deletedDateFilter != HistoryDateFilter.all) ...[
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade700),
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text('Show All Deleted Bills'),
                                onPressed: () {
                                  setState(() {
                                    _deletedDateFilter = HistoryDateFilter.all;
                                    _deletedCustomDateRange = null;
                                    _deletedSearchController.clear();
                                    _deletedSearchQuery = '';
                                  });
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                    sliver: SliverList.separated(
                      itemCount: filteredDeleted.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        return _buildDeletedInvoiceCard(context, filteredDeleted[index]);
                      },
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilterChip(String label, HistoryDateFilter filter) {
    final isSelected = _selectedFilter == filter;
    return InkWell(
      onTap: () => setState(() => _selectedFilter = filter),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? Colors.teal.shade800 : Colors.teal.shade50,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? Colors.teal.shade800 : Colors.teal.shade300,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
            color: isSelected ? Colors.white : Colors.teal.shade900,
          ),
        ),
      ),
    );
  }

  Widget _buildDeletedFilterChip(String label, HistoryDateFilter filter) {
    final isSelected = _deletedDateFilter == filter;
    return InkWell(
      onTap: () => setState(() => _deletedDateFilter = filter),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? Colors.red.shade800 : Colors.red.shade50,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? Colors.red.shade800 : Colors.red.shade300,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
            color: isSelected ? Colors.white : Colors.red.shade900,
          ),
        ),
      ),
    );
  }

  bool _isSingleDateSelected({required bool isSales}) {
    final range = isSales ? _customDateRange : _deletedCustomDateRange;
    final filter = isSales ? _selectedFilter : _deletedDateFilter;
    if (filter != HistoryDateFilter.custom || range == null) return false;
    return range.start.year == range.end.year &&
        range.start.month == range.end.month &&
        range.start.day == range.end.day;
  }

  bool _isDateRangeSelected({required bool isSales}) {
    final range = isSales ? _customDateRange : _deletedCustomDateRange;
    final filter = isSales ? _selectedFilter : _deletedDateFilter;
    if (filter != HistoryDateFilter.custom || range == null) return false;
    return !(range.start.year == range.end.year &&
        range.start.month == range.end.month &&
        range.start.day == range.end.day);
  }

  Widget _buildSingleDateChip({required bool isSales}) {
    final isSelected = _isSingleDateSelected(isSales: isSales);
    final range = isSales ? _customDateRange : _deletedCustomDateRange;
    final activeBg = isSales ? Colors.teal.shade800 : Colors.red.shade800;
    final inactiveBg = isSales ? Colors.teal.shade50 : Colors.red.shade50;
    final activeBorder = isSales ? Colors.teal.shade800 : Colors.red.shade800;
    final inactiveBorder = isSales ? Colors.teal.shade300 : Colors.red.shade300;
    final activeText = Colors.white;
    final inactiveText = isSales ? Colors.teal.shade900 : Colors.red.shade900;

    return InkWell(
      onTap: () => _pickSingleDate(isSales: isSales),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? activeBg : inactiveBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? activeBorder : inactiveBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.calendar_month_rounded,
              size: 16,
              color: isSelected ? activeText : inactiveText,
            ),
            const SizedBox(width: 6),
            Text(
              isSelected && range != null ? _formatDateOnly(range.start) : 'Pick Date...',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                color: isSelected ? activeText : inactiveText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateRangeChip({required bool isSales}) {
    final isSelected = _isDateRangeSelected(isSales: isSales);
    final range = isSales ? _customDateRange : _deletedCustomDateRange;
    final activeBg = isSales ? Colors.teal.shade800 : Colors.red.shade800;
    final inactiveBg = isSales ? Colors.teal.shade50 : Colors.red.shade50;
    final activeBorder = isSales ? Colors.teal.shade800 : Colors.red.shade800;
    final inactiveBorder = isSales ? Colors.teal.shade300 : Colors.red.shade300;
    final activeText = Colors.white;
    final inactiveText = isSales ? Colors.teal.shade900 : Colors.red.shade900;

    return InkWell(
      onTap: () => _pickCustomDateRange(isSales: isSales),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? activeBg : inactiveBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? activeBorder : inactiveBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.date_range_rounded,
              size: 16,
              color: isSelected ? activeText : inactiveText,
            ),
            const SizedBox(width: 6),
            Text(
              isSelected && range != null
                  ? '${_formatDateOnly(range.start)} - ${_formatDateOnly(range.end)}'
                  : 'Date Range...',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                color: isSelected ? activeText : inactiveText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentMiniStat(String label, double amount) {
    return Row(
      children: [
        Text(
          '$label: ',
          style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w600),
        ),
        Text(
          '₹${amount.toStringAsFixed(0)}',
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildInvoiceCard(BuildContext context, Invoice inv) {
    Color payColor;
    IconData payIcon;
    switch (inv.paymentMethod.toLowerCase()) {
      case 'upi':
        payColor = Colors.purple.shade700;
        payIcon = Icons.qr_code_2;
        break;
      case 'card':
        payColor = Colors.blue.shade700;
        payIcon = Icons.credit_card;
        break;
      case 'split':
        payColor = Colors.orange.shade800;
        payIcon = Icons.call_split_rounded;
        break;
      case 'cash':
      default:
        payColor = const Color(0xFF059669);
        payIcon = Icons.payments_outlined;
        break;
    }

    return Card(
      elevation: 0.8,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          showDialog(
            context: context,
            builder: (ctx) => BillReceiptDialog(invoice: inv),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left Avatar / Icon
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.teal.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.teal.shade200),
                ),
                child: const Icon(Icons.receipt_long, color: Colors.teal, size: 22),
              ),
              const SizedBox(width: 12),

              // Center Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          inv.id,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: payColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: payColor.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(payIcon, size: 12, color: payColor),
                              const SizedBox(width: 3),
                              Text(
                                inv.paymentMethod,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: payColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      inv.customerName.isEmpty ? 'Walk-in Customer' : inv.customerName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: Colors.black87,
                      ),
                    ),
                    if (inv.customerPhone.isNotEmpty) ...[
                      Text(
                        'Ph: ${inv.customerPhone}',
                        style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(Icons.schedule, size: 12, color: Colors.grey.shade600),
                        const SizedBox(width: 3),
                        Text(
                          _formatDateTime(inv.dateTime),
                          style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '• ${inv.totalItemCount} items',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.teal.shade800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Right Price & Action
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '₹${inv.grandTotal.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 17.5,
                      color: Colors.teal.shade900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: Colors.teal.shade50,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.teal.shade200),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'View',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.teal,
                          ),
                        ),
                        SizedBox(width: 2),
                        Icon(Icons.chevron_right, size: 14, color: Colors.teal),
                      ],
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

  // --- Deleted Invoice Card (NO RESTORE BUTTON) ---
  Widget _buildDeletedInvoiceCard(BuildContext context, Invoice inv) {
    return Card(
      elevation: 0.8,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.red.shade100),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          showDialog(
            context: context,
            builder: (ctx) => BillReceiptDialog(invoice: inv, isDeleted: true),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Red Avatar / Icon
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Icon(Icons.receipt_long, color: Colors.red.shade700, size: 22),
              ),
              const SizedBox(width: 12),

              // Center Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          inv.id,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.red.shade300),
                          ),
                          child: Text(
                            'DELETED',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: Colors.red.shade800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      inv.customerName.isEmpty ? 'Walk-in Customer' : inv.customerName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: Colors.black87,
                      ),
                    ),
                    if (inv.customerPhone.isNotEmpty) ...[
                      Text(
                        'Ph: ${inv.customerPhone}',
                        style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(Icons.schedule, size: 12, color: Colors.grey.shade600),
                        const SizedBox(width: 3),
                        Text(
                          _formatDateTime(inv.dateTime),
                          style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '• ${inv.totalItemCount} items',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Right Price & View Action (NO RESTORE OPTION)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '₹${inv.grandTotal.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 17.5,
                      color: Colors.red.shade700,
                      decoration: TextDecoration.lineThrough,
                      decorationColor: Colors.red.shade400,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'View',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.red.shade800,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(Icons.chevron_right, size: 14, color: Colors.red.shade800),
                      ],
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
