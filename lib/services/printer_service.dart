import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/invoice.dart';

class PrinterService {
  static final PrinterService _instance = PrinterService._internal();
  factory PrinterService() => _instance;
  PrinterService._internal();

  static const String _prefKeyLastPrinterMac = 'last_thermal_printer_mac';
  static const String _prefKeyLastPrinterName = 'last_thermal_printer_name';

  String? _connectedMac;
  String? _connectedName;

  String? get connectedMac => _connectedMac;
  String? get connectedName => _connectedName;

  /// Request Bluetooth & Location permissions required for thermal printing
  Future<bool> requestPermissions() async {
    try {
      // Request Bluetooth runtime permissions for Android 12+ (Nearby Devices)
      final connectStatus = await Permission.bluetoothConnect.request();
      final scanStatus = await Permission.bluetoothScan.request();

      // Request location for Android <= 11 if needed
      await Permission.locationWhenInUse.request();

      final granted = (connectStatus.isGranted || scanStatus.isGranted) ||
          (await PrintBluetoothThermal.isPermissionBluetoothGranted);
      return granted;
    } catch (_) {
      return true;
    }
  }

  /// Check if Bluetooth is turned on
  Future<bool> isBluetoothEnabled() async {
    try {
      final enabled = await PrintBluetoothThermal.bluetoothEnabled;
      if (enabled) return true;

      // Fallback: If plugin reports false but paired devices exist, Bluetooth IS active
      final paired = await PrintBluetoothThermal.pairedBluetooths;
      return paired.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Check if currently connected to a printer
  Future<bool> isConnected() async {
    try {
      return await PrintBluetoothThermal.connectionStatus;
    } catch (_) {
      return false;
    }
  }

  /// Get paired Bluetooth devices list
  Future<List<BluetoothInfo>> getPairedDevices() async {
    await requestPermissions();
    try {
      return await PrintBluetoothThermal.pairedBluetooths;
    } catch (_) {
      return [];
    }
  }

  /// Connect to a Bluetooth printer by MAC address
  Future<bool> connect(String macAddress, {String? name}) async {
    final bool connected = await PrintBluetoothThermal.connect(
      macPrinterAddress: macAddress,
    );

    if (connected) {
      _connectedMac = macAddress;
      _connectedName = name;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKeyLastPrinterMac, macAddress);
      if (name != null) {
        await prefs.setString(_prefKeyLastPrinterName, name);
      }
    }
    return connected;
  }

  /// Disconnect current printer
  Future<bool> disconnect() async {
    final status = await PrintBluetoothThermal.disconnect;
    _connectedMac = null;
    _connectedName = null;
    return status;
  }

  /// Try to auto-connect to the last saved printer
  Future<bool> autoConnect() async {
    final alreadyConnected = await isConnected();
    if (alreadyConnected) return true;

    final prefs = await SharedPreferences.getInstance();
    final savedMac = prefs.getString(_prefKeyLastPrinterMac);
    final savedName = prefs.getString(_prefKeyLastPrinterName);

    if (savedMac != null && savedMac.isNotEmpty) {
      return await connect(savedMac, name: savedName);
    }
    return false;
  }

  /// Format date time helper
  String _formatDateTime(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final year = dt.year;
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$day-$month-$year $hour:$minute';
  }

  /// Generate ESC/POS receipt bytes for 80mm paper
  Future<List<int>> generate80mmReceiptBytes(Invoice invoice) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(PaperSize.mm80, profile);
    List<int> bytes = [];

    // Set standard line spacing directly without ESC @ reset (prevents printer from advancing blank paper)
    bytes += [27, 50]; // ESC 2: default line spacing, zero top feed

    // Header - Store Name
    bytes += generator.text(
      'PLATANO AVIL MILK',
      styles: const PosStyles(
        align: PosAlign.center,
        height: PosTextSize.size2,
        width: PosTextSize.size2,
        bold: true,
      ),
    );

    // Subtitle & Address
    bytes += generator.text(
      'Kollanpadi, Ponnani',
      styles: const PosStyles(align: PosAlign.center, bold: true),
    );
    bytes += generator.text(
      'Mob: +91 9605067612',
      styles: const PosStyles(align: PosAlign.center),
    );

    // Separator line (80mm is 48 chars wide in standard Font A)
    bytes += generator.text(
      '------------------------------------------------',
      styles: const PosStyles(align: PosAlign.center),
    );

    if (invoice.isDelivery) {
      bytes += generator.text(
        '*** DELIVERY ORDER ***',
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size1,
          width: PosTextSize.size1,
        ),
      );
      bytes += generator.text(
        '------------------------------------------------',
        styles: const PosStyles(align: PosAlign.center),
      );
    }

    // Bill info
    bytes += generator.row([
      PosColumn(
        text: 'Bill No: ${invoice.id}',
        width: 6,
        styles: const PosStyles(bold: true),
      ),
      PosColumn(
        text: _formatDateTime(invoice.dateTime),
        width: 6,
        styles: const PosStyles(align: PosAlign.right),
      ),
    ]);

    bytes += generator.row([
      PosColumn(
        text: 'Cust: ${invoice.customerName}',
        width: 7,
      ),
      PosColumn(
        text: 'Mode: ${invoice.paymentMethod}',
        width: 5,
        styles: const PosStyles(align: PosAlign.right, bold: true),
      ),
    ]);

    if (invoice.paymentMethod.toLowerCase() == 'split' ||
        ((invoice.cashAmount > 0 ? 1 : 0) +
                (invoice.upiAmount > 0 ? 1 : 0) +
                (invoice.cardAmount > 0 ? 1 : 0)) >
            1) {
      final List<String> parts = [];
      if (invoice.cashAmount > 0) parts.add('Cash: ${invoice.cashAmount.toStringAsFixed(2)}');
      if (invoice.upiAmount > 0) parts.add('UPI: ${invoice.upiAmount.toStringAsFixed(2)}');
      if (invoice.cardAmount > 0) parts.add('Card: ${invoice.cardAmount.toStringAsFixed(2)}');
      bytes += generator.text(
        parts.join(' | '),
        styles: const PosStyles(align: PosAlign.center, fontType: PosFontType.fontB),
      );
    }

    if (invoice.customerPhone.isNotEmpty) {
      bytes += generator.text('Phone: ${invoice.customerPhone}');
    }
    if (invoice.customerAddress.isNotEmpty) {
      bytes += generator.text('Address: ${invoice.customerAddress}');
    }

    bytes += generator.text(
      '------------------------------------------------',
      styles: const PosStyles(align: PosAlign.center),
    );

    // Items Table Header (Total width = 12 columns in esc_pos_utils)
    bytes += generator.row([
      PosColumn(
        text: 'Item',
        width: 6,
        styles: const PosStyles(bold: true),
      ),
      PosColumn(
        text: 'Qty',
        width: 2,
        styles: const PosStyles(align: PosAlign.center, bold: true),
      ),
      PosColumn(
        text: 'Rate',
        width: 2,
        styles: const PosStyles(align: PosAlign.right, bold: true),
      ),
      PosColumn(
        text: 'Total',
        width: 2,
        styles: const PosStyles(align: PosAlign.right, bold: true),
      ),
    ]);

    bytes += generator.text(
      '------------------------------------------------',
      styles: const PosStyles(align: PosAlign.center),
    );

    // Items List
    for (final item in invoice.items) {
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

      bytes += generator.row([
        PosColumn(
          text: itemDisplayName,
          width: 6,
          styles: const PosStyles(bold: true),
        ),
        PosColumn(
          text: qtyStr,
          width: 2,
          styles: const PosStyles(align: PosAlign.center),
        ),
        PosColumn(
          text: item.customPrice.toStringAsFixed(2),
          width: 2,
          styles: const PosStyles(align: PosAlign.right),
        ),
        PosColumn(
          text: item.totalPrice.toStringAsFixed(2),
          width: 2,
          styles: const PosStyles(align: PosAlign.right, bold: true),
        ),
      ]);
    }

    bytes += generator.text(
      '------------------------------------------------',
      styles: const PosStyles(align: PosAlign.center),
    );

    // Subtotal & Discount
    bytes += generator.row([
      PosColumn(text: 'Subtotal:', width: 7),
      PosColumn(
        text: invoice.subtotal.toStringAsFixed(2),
        width: 5,
        styles: const PosStyles(align: PosAlign.right, bold: true),
      ),
    ]);

    if (invoice.discount > 0) {
      bytes += generator.row([
        PosColumn(text: 'Discount:', width: 7),
        PosColumn(
          text: '-${invoice.discount.toStringAsFixed(2)}',
          width: 5,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]);
    }

    if (invoice.paymentMethod.toLowerCase() == 'split' ||
        ((invoice.cashAmount > 0 ? 1 : 0) +
                (invoice.upiAmount > 0 ? 1 : 0) +
                (invoice.cardAmount > 0 ? 1 : 0)) >
            1) {
      if (invoice.cashAmount > 0) {
        bytes += generator.row([
          PosColumn(text: 'Cash:', width: 7),
          PosColumn(
            text: invoice.cashAmount.toStringAsFixed(2),
            width: 5,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]);
      }
      if (invoice.upiAmount > 0) {
        bytes += generator.row([
          PosColumn(text: 'UPI / GPay:', width: 7),
          PosColumn(
            text: invoice.upiAmount.toStringAsFixed(2),
            width: 5,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]);
      }
      if (invoice.cardAmount > 0) {
        bytes += generator.row([
          PosColumn(text: 'Card:', width: 7),
          PosColumn(
            text: invoice.cardAmount.toStringAsFixed(2),
            width: 5,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]);
      }
    }

    bytes += generator.text(
      '================================================',
      styles: const PosStyles(align: PosAlign.center),
    );

    // Grand Total (Large/Emphasized)
    bytes += generator.row([
      PosColumn(
        text: 'GRAND TOTAL',
        width: 6,
        styles: const PosStyles(
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size2,
        ),
      ),
      PosColumn(
        text: invoice.grandTotal.toStringAsFixed(2),
        width: 6,
        styles: const PosStyles(
          align: PosAlign.right,
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size2,
        ),
      ),
    ]);

    bytes += generator.text(
      '================================================',
      styles: const PosStyles(align: PosAlign.center),
    );

    // Footer
    bytes += generator.text(
      '--- Thank You! Visit Again ---',
      styles: const PosStyles(align: PosAlign.center, bold: true),
    );
    // Cut paper without extra blank feed lines
    bytes += generator.cut(mode: PosCutMode.partial);

    return bytes;
  }

  /// Print invoice on connected Bluetooth thermal printer
  Future<bool> printInvoice(Invoice invoice) async {
    final connected = await isConnected();
    if (!connected) {
      final reconnected = await autoConnect();
      if (!reconnected) {
        return false;
      }
    }

    final bytes = await generate80mmReceiptBytes(invoice);
    final result = await PrintBluetoothThermal.writeBytes(bytes);
    return result;
  }
}
