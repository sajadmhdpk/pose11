import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/printer_service.dart';

class PrinterSelectionDialog extends StatefulWidget {
  const PrinterSelectionDialog({super.key});

  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => const PrinterSelectionDialog(),
    );
  }

  @override
  State<PrinterSelectionDialog> createState() => _PrinterSelectionDialogState();
}

class _PrinterSelectionDialogState extends State<PrinterSelectionDialog> {
  final PrinterService _printerService = PrinterService();
  List<BluetoothInfo> _devices = [];
  bool _isLoading = true;
  bool _isBluetoothOn = true;
  String? _connectingMac;
  bool _isConnected = false;

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  Future<void> _loadDevices() async {
    setState(() => _isLoading = true);

    // 1. Request Bluetooth / Nearby Devices permissions
    await _printerService.requestPermissions();

    // 2. Fetch paired devices and status
    final connected = await _printerService.isConnected();
    final devices = await _printerService.getPairedDevices();
    final btEnabled = await _printerService.isBluetoothEnabled();

    // If paired devices exist or btEnabled is true, Bluetooth is working!
    final isBtActive = btEnabled || devices.isNotEmpty;

    if (mounted) {
      setState(() {
        _isBluetoothOn = isBtActive;
        _devices = devices;
        _isLoading = false;
        _isConnected = connected;
      });
    }
  }

  Future<void> _connectToDevice(BluetoothInfo device) async {
    setState(() => _connectingMac = device.macAdress);

    final success = await _printerService.connect(
      device.macAdress,
      name: device.name,
    );

    if (mounted) {
      setState(() {
        _connectingMac = null;
        _isConnected = success;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Connected to ${device.name.isNotEmpty ? device.name : device.macAdress} 🖨️'
                : 'Failed to connect. Check printer is turned ON and paired.',
          ),
          backgroundColor: success ? Colors.teal.shade800 : Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );

      if (success) {
        Navigator.of(context).pop(true);
      }
    }
  }

  Future<void> _disconnect() async {
    await _printerService.disconnect();
    if (mounted) {
      setState(() => _isConnected = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Printer disconnected'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.teal.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.print_rounded, color: Colors.teal.shade800, size: 24),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Thermal Printer',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: 'Refresh devices',
                    onPressed: _isLoading ? null : _loadDevices,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Current Connection status
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: _isConnected ? Colors.green.shade50 : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _isConnected ? Colors.green.shade300 : Colors.grey.shade300,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _isConnected ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                      size: 20,
                      color: _isConnected ? Colors.green.shade700 : Colors.grey.shade700,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _isConnected
                            ? 'Connected: ${_printerService.connectedName ?? _printerService.connectedMac ?? "Active"}'
                            : 'No printer connected',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: _isConnected ? Colors.green.shade900 : Colors.grey.shade800,
                        ),
                      ),
                    ),
                    if (_isConnected)
                      TextButton(
                        onPressed: _disconnect,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red.shade700,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text('Disconnect', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 16),
              const Text(
                'Paired Bluetooth Devices (80mm Thermal):',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.black87),
              ),
              const SizedBox(height: 8),

              // Device list or Status
              if (!_isBluetoothOn)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.amber.shade300),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.bluetooth_disabled_rounded, color: Colors.amber.shade900),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Bluetooth is turned OFF or "Nearby Devices" permission is not allowed.',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.amber.shade900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: Colors.amber.shade900,
                                side: BorderSide(color: Colors.amber.shade800),
                              ),
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: const Text('Retry', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              onPressed: _loadDevices,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.tonal(
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              child: const Text('App Settings', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              onPressed: () => openAppSettings(),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_devices.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.bluetooth_searching_rounded, size: 36, color: Colors.grey.shade500),
                      const SizedBox(height: 8),
                      const Text(
                        'No paired Bluetooth printers found.',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '1. Open Phone Settings > Bluetooth\n2. Pair with your Thermal Printer\n3. Tap Refresh here',
                        style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _devices.length,
                    separatorBuilder: (ctx, i) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final device = _devices[index];
                      final isConnecting = _connectingMac == device.macAdress;
                      final isCurrent = _printerService.connectedMac == device.macAdress && _isConnected;

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        leading: CircleAvatar(
                          backgroundColor: isCurrent ? Colors.green.shade100 : Colors.teal.shade50,
                          child: Icon(
                            Icons.print_rounded,
                            color: isCurrent ? Colors.green.shade800 : Colors.teal.shade800,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          device.name.isNotEmpty ? device.name : 'Unknown Device',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: isCurrent ? Colors.green.shade900 : Colors.black87,
                          ),
                        ),
                        subtitle: Text(
                          device.macAdress,
                          style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                        ),
                        trailing: isConnecting
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : isCurrent
                                ? Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade100,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      'Connected',
                                      style: TextStyle(
                                        color: Colors.green.shade900,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  )
                                : FilledButton.tonal(
                                    onPressed: () => _connectToDevice(device),
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    child: const Text('Connect', style: TextStyle(fontSize: 12)),
                                  ),
                        onTap: isCurrent ? null : () => _connectToDevice(device),
                      );
                    },
                  ),
                ),

              const SizedBox(height: 16),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
