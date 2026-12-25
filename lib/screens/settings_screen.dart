import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'user_management_screen.dart';
import '../db/database_helper.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _appVersion = 'Memuat versi...';

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
  }

  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() => _appVersion = '${info.version}+${info.buildNumber}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _appVersion = 'Unknown');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/bg_advanced.png',
              fit: BoxFit.cover,
            ),
          ),
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.storefront, color: Colors.green),
                  title: const Text('Kop Struk', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Nama toko, alamat, nama kasir'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const _StoreInfoPage()),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.print, color: Colors.blueGrey),
                  title: const Text('Pengaturan Printer Bluetooth', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Pilih printer thermal yang terhubung'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const _PrinterPage()),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.qr_code_2, color: Colors.teal),
                  title: const Text('QR Code Pembayaran (QRIS)', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Atur gambar QRIS dari galeri'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const _QrisPage()),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.people, color: Colors.orange),
                  title: const Text('Manajemen Pengguna', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Kelola akun kasir & admin'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const UserManagementScreen()),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.info_outline, color: Colors.grey),
                  title: const Text('Versi Aplikasi'),
                  subtitle: Text(_appVersion),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================
// HALAMAN KOP STRUK
// ============================================================
class _StoreInfoPage extends StatefulWidget {
  const _StoreInfoPage();
  @override
  State<_StoreInfoPage> createState() => _StoreInfoPageState();
}

class _StoreInfoPageState extends State<_StoreInfoPage> {
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _cashierCtrl = TextEditingController();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _cashierCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('settings', where: 'id = 1');
    if (!mounted) return;
    if (rows.isNotEmpty) {
      _nameCtrl.text = rows.first['store_name']?.toString() ?? '';
      _addressCtrl.text = rows.first['store_address']?.toString() ?? '';
      _cashierCtrl.text = rows.first['cashier_name']?.toString() ?? '';
    }
    setState(() => _loading = false);
  }

  Future<void> _saveStoreInfo() async {
    final db = await DatabaseHelper.instance.database;
    await db.update(
      'settings',
      {
        'store_name': _nameCtrl.text.trim(),
        'store_address': _addressCtrl.text.trim(),
        'cashier_name': _cashierCtrl.text.trim(),
      },
      where: 'id = 1',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kop struk disimpan!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kop Struk'),
        actions: [
          IconButton(icon: const Icon(Icons.save), onPressed: _saveStoreInfo, tooltip: 'Simpan'),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Toko', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _addressCtrl,
                  decoration: const InputDecoration(labelText: 'Alamat Toko', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _cashierCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Kasir', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _saveStoreInfo,
                  icon: const Icon(Icons.save),
                  label: const Text('Simpan Perubahan'),
                ),
              ],
            ),
    );
  }
}

// ============================================================
// HALAMAN PRINTER BLUETOOTH
// ============================================================
class _PrinterPage extends StatefulWidget {
  const _PrinterPage();
  @override
  State<_PrinterPage> createState() => _PrinterPageState();
}

class _PrinterPageState extends State<_PrinterPage> {
  BlueThermalPrinter bluetooth = BlueThermalPrinter.instance;
  List<BluetoothDevice> _devices = [];
  BluetoothDevice? _selectedDevice;
  bool _loadingDevices = false;

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  Future<void> _loadDevices() async {
    setState(() => _loadingDevices = true);
    try {
      List<BluetoothDevice> devices = await bluetooth.getBondedDevices();
      if (!mounted) return;
      setState(() => _devices = devices);

      final prefs = await SharedPreferences.getInstance();
      final savedAddress = prefs.getString('printer_address');
      if (savedAddress != null && mounted) {
        for (var dev in devices) {
          if (dev.address == savedAddress) {
            setState(() => _selectedDevice = dev);
            break;
          }
        }
      }
    } catch (e) {
      debugPrint("Gagal memuat printer: $e");
    } finally {
      if (mounted) setState(() => _loadingDevices = false);
    }
  }

  Future<void> _savePrinter() async {
    if (_selectedDevice == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih printer terlebih dahulu.')),
      );
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('printer_address', _selectedDevice!.address!);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Printer disimpan: ${_selectedDevice!.name ?? _selectedDevice!.address}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan Printer'),
        actions: [
          IconButton(icon: const Icon(Icons.save), onPressed: _savePrinter, tooltip: 'Simpan'),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Pastikan Bluetooth menyala dan printer sudah di-pairing di pengaturan HP.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 16),
          if (_loadingDevices)
            const Center(child: CircularProgressIndicator())
          else if (_devices.isEmpty)
            const Text('Tidak ada printer ditemukan.')
          else
            DropdownButtonFormField<BluetoothDevice>(
              initialValue: _selectedDevice,
              decoration: const InputDecoration(labelText: 'Pilih Printer', border: OutlineInputBorder()),
              items: _devices.map((dev) {
                return DropdownMenuItem(
                  value: dev,
                  child: Text(dev.name ?? 'Unknown Device'),
                );
              }).toList(),
              onChanged: (val) => setState(() => _selectedDevice = val),
            ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _loadDevices,
            icon: const Icon(Icons.refresh),
            label: const Text('Muat Ulang Daftar Printer'),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _savePrinter,
            icon: const Icon(Icons.save),
            label: const Text('Simpan Printer'),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// HALAMAN QRIS
// ============================================================
class _QrisPage extends StatefulWidget {
  const _QrisPage();
  @override
  State<_QrisPage> createState() => _QrisPageState();
}

class _QrisPageState extends State<_QrisPage> {
  String _qrisPath = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadQris();
  }

  Future<void> _loadQris() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('settings', where: 'id = 1');
    if (!mounted) return;
    if (rows.isNotEmpty) {
      _qrisPath = rows.first['qris_path']?.toString() ?? '';
    }
    setState(() => _loading = false);
  }

  Future<void> _pickQris() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    final dir = await getApplicationDocumentsDirectory();
    final newPath = '${dir.path}/qris.jpg';
    final file = File(picked.path);
    await file.copy(newPath);

    final db = await DatabaseHelper.instance.database;
    await db.update(
      'settings',
      {'qris_path': newPath},
      where: 'id = 1',
    );

    if (!mounted) return;
    setState(() => _qrisPath = newPath);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Gambar QRIS disimpan!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('QR Code Pembayaran (QRIS)')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_qrisPath.isNotEmpty)
                  Container(
                    height: 250,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(8),
                      image: DecorationImage(
                        image: FileImage(File(_qrisPath)),
                        fit: BoxFit.contain,
                      ),
                    ),
                  )
                else
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: Text('Belum ada gambar QRIS.'),
                    ),
                  ),
                FilledButton.icon(
                  onPressed: _pickQris,
                  icon: const Icon(Icons.photo),
                  label: Text(_qrisPath.isEmpty
                      ? 'Pilih Foto QRIS dari Galeri'
                      : 'Ganti Foto QRIS'),
                ),
              ],
            ),
    );
  }
}
