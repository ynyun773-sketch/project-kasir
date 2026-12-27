import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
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
                  subtitle: const Text('Nama toko, alamat, nama kasir, footer, preview'),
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

              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.manage_accounts, color: Colors.purple),
                  title: const Text('Akun Saya (Admin)', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Ganti username & password sendiri'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const _MyAccountPage()),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8), //menambahkan menu dan halaman Pengaturan Pajak & Diskon
              Card(
                child: ListTile(
                  leading: const Icon(Icons.percent, color: Colors.redAccent),
                  title: const Text('Pengaturan Pajak & Diskon', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Atur persentase pajak dan diskon transaksi'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const _TaxDiscountPage()),
                    );
                  },
                ),
              ),

              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.backup, color: Colors.indigo),
                  title: const Text('Backup & Restore Database', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Cadangkan atau pulihkan data kasir'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const _BackupRestorePage()),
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
// HALAMAN KOP STRUK (DENGAN FOOTER, ON/OFF ALAMAT, PREVIEW)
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
  final _footerCtrl = TextEditingController();
  bool _printAddress = true;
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
    _footerCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('settings', where: 'id = 1');
    if (!mounted) return;
    if (rows.isNotEmpty) {
      final r = rows.first;
      _nameCtrl.text = r['store_name']?.toString() ?? '';
      _addressCtrl.text = r['store_address']?.toString() ?? '';
      _cashierCtrl.text = r['cashier_name']?.toString() ?? '';
      _footerCtrl.text = (r['receipt_footer']?.toString() ?? '').isEmpty
          ? 'Terima Kasih Atas Kunjungan Anda'
          : r['receipt_footer'].toString();
      _printAddress = (r['print_address'] ?? 1) == 1;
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
        'receipt_footer': _footerCtrl.text.trim(),
        'print_address': _printAddress ? 1 : 0,
      },
      where: 'id = 1',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Pengaturan Kop Struk disimpan!')),
    );
  }

  void _showPreview() {
    showDialog(
      context: context,
      builder: (_) => _ReceiptPreviewDialog(
        storeName: _nameCtrl.text.trim().isEmpty ? 'Nama Toko' : _nameCtrl.text.trim(),
        storeAddress: _addressCtrl.text.trim(),
        cashierName: _cashierCtrl.text.trim().isEmpty ? 'Kasir' : _cashierCtrl.text.trim(),
        footer: _footerCtrl.text.trim(),
        showAddress: _printAddress,
      ),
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
                const SizedBox(height: 12),
                TextField(
                  controller: _footerCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Teks Footer Struk (bisa multi-baris)',
                    border: OutlineInputBorder(),
                    hintText: 'Terima Kasih Atas Kunjungan Anda',
                  ),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tampilkan Alamat Toko di Struk'),
                  value: _printAddress,
                  onChanged: (v) => setState(() => _printAddress = v),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _showPreview,
                  icon: const Icon(Icons.receipt_long),
                  label: const Text('Preview Struk'),
                ),
                const SizedBox(height: 12),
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
// DIALOG PREVIEW STRUK
// ============================================================
class _ReceiptPreviewDialog extends StatelessWidget {
  final String storeName;
  final String storeAddress;
  final String cashierName;
  final String footer;
  final bool showAddress;

  const _ReceiptPreviewDialog({
    required this.storeName,
    required this.storeAddress,
    required this.cashierName,
    required this.footer,
    required this.showAddress,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Preview Struk'),
      content: SingleChildScrollView(
        child: Container(
          width: 280,
          color: Colors.white,
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                storeName,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black),
              ),
              if (showAddress && storeAddress.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  storeAddress,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: Colors.black87),
                ),
              ],
              const SizedBox(height: 8),
              const Divider(color: Colors.black54, height: 1),
              const SizedBox(height: 8),
              Text('Kasir: $cashierName',
                  style: const TextStyle(fontSize: 12, color: Colors.black87)),
              const Text('Waktu: 01/01/2025 10:00',
                  style: TextStyle(fontSize: 12, color: Colors.black87)),
              const SizedBox(height: 8),
              const Divider(color: Colors.black54, height: 1),
              const SizedBox(height: 8),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children:[
                  Expanded(
                    child: Text('Contoh Barang 1', style: TextStyle(fontSize: 12, color: Colors.black87)),
                  ),
                  Text('Rp 10.000', style: TextStyle(fontSize: 12, color: Colors.black87)),
                ],
              ),
              const SizedBox(height: 4),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children:[
                  Expanded(
                    child: Text('Contoh Barang 2', style: TextStyle(fontSize: 12, color: Colors.black87)),
                  ),
                  Text('Rp 5.000', style: TextStyle(fontSize: 12, color: Colors.black87)),
                ],
              ),
              const SizedBox(height: 8),
              const Divider(color: Colors.black54, height: 1),
              const SizedBox(height: 8),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('TOTAL', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black87)),
                  Text('Rp 15.000', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black87)),
                ],
              ),
              const SizedBox(height: 4),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('BAYAR', style: TextStyle(fontSize: 12, color: Colors.black87)),
                  Text('TUNAI', style: TextStyle(fontSize: 12, color: Colors.black87)),
                ],
              ),
              const SizedBox(height: 4),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('TUNAI', style: TextStyle(fontSize: 12, color: Colors.black87)),
                  Text('Rp 20.000', style: TextStyle(fontSize: 12, color: Colors.black87)),
                ],
              ),
              const SizedBox(height: 4),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('KEMBALI', style: TextStyle(fontSize: 12, color: Colors.black87)),
                  Text('Rp 5.000', style: TextStyle(fontSize: 12, color: Colors.black87)),
                ],
              ),
              const SizedBox(height: 10),
              if (footer.trim().isNotEmpty)
                Text(
                  footer.trim(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: Colors.black87),
                ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
      ],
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

// ============================================================
// HALAMAN BACKUP & RESTORE
// ============================================================
class _BackupRestorePage extends StatefulWidget {
  const _BackupRestorePage();
  @override
  State<_BackupRestorePage> createState() => _BackupRestorePageState();
}

class _BackupRestorePageState extends State<_BackupRestorePage> {
  bool _processing = false;

  void _showPopup(String title, String message, {bool isError = false}) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: isError ? Colors.red : Colors.green,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(title)),
          ],
        ),
        content: Text(message),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _backupDatabase() async {
    setState(() => _processing = true);
    try {
      final dbPath = await DatabaseHelper.instance.getDatabasePath();
      await DatabaseHelper.instance.closeDatabase();

      final dir = await getApplicationDocumentsDirectory();
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final backupPath = '${dir.path}/kasir_backup_$stamp.db';

      await File(dbPath).copy(backupPath);

      await DatabaseHelper.instance.database;

      if (!mounted) return;
      // ignore: deprecated_member_use
      await Share.shareXFiles(
        [XFile(backupPath)],
        subject: 'Backup Database Kasir',
        text: 'File backup database kasir ($stamp).',
      );

      _showPopup(
        'Backup Berhasil',
        'File backup disimpan di:\n$backupPath\n\nAnda juga dapat mengirimkannya ke WhatsApp/Drive melalui menu share.',
      );
    } catch (e) {
      _showPopup('Gagal Backup', 'Terjadi kesalahan: $e', isError: true);
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<bool> _isValidSqliteFile(File file) async {
    try {
      final raf = await file.open();
      final header = await raf.read(16);
      await raf.close();
      final text = String.fromCharCodes(header);
      return text.startsWith('SQLite format 3');
    } catch (_) {
      return false;
    }
  }

  Future<void> _restoreDatabase() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Restore Database?'),
        content: const Text(
          'Semua data saat ini (produk, transaksi, hutang, pengaturan) akan ditimpa dengan isi file backup. Lanjutkan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    if (!mounted) return;

    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.any);
      if (result == null || result.files.single.path == null) return;

      setState(() => _processing = true);
      final pickedPath = result.files.single.path!;
      final pickedFile = File(pickedPath);

      if (!await _isValidSqliteFile(pickedFile)) {
        _showPopup(
          'File Tidak Valid',
          'File yang dipilih bukan file database SQLite yang valid.',
          isError: true,
        );
        return;
      }

      final dbPath = await DatabaseHelper.instance.getDatabasePath();
      await DatabaseHelper.instance.closeDatabase();

      for (final suffix in ['-journal', '-wal', '-shm']) {
        final f = File('$dbPath$suffix');
        if (await f.exists()) {
          await f.delete();
        }
      }

      await pickedFile.copy(dbPath);

      await DatabaseHelper.instance.database;

      _showPopup(
        'Restore Berhasil',
        'Data berhasil dipulihkan dari backup. Silakan buka kembali tab lain untuk melihat data terbaru.',
      );
    } catch (e) {
      _showPopup('Gagal Restore', 'Terjadi kesalahan: $e', isError: true);
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Restore')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Backup akan menyalin seluruh data aplikasi (produk, transaksi, hutang, pengaturan) ke sebuah file .db yang dapat dibagikan atau disimpan.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.backup, color: Colors.blue),
              title: const Text('Backup Database', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Salin dan bagikan file database'),
              trailing: _processing
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.chevron_right),
              onTap: _processing ? null : _backupDatabase,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.restore, color: Colors.deepOrange),
              title: const Text('Restore Database', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Pulihkan data dari file backup .db'),
              trailing: _processing
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.chevron_right),
              onTap: _processing ? null : _restoreDatabase,
            ),
          ),
          if (_processing) ...[
            const SizedBox(height: 16),
            const Center(child: Text('Sedang memproses...')),
          ],
        ],
      ),
    );
  }
}

// ============================================================
// HALAMAN AKUN SAYA (ADMIN)
// ============================================================
class _MyAccountPage extends StatefulWidget {
  const _MyAccountPage();
  @override
  State<_MyAccountPage> createState() => _MyAccountPageState();
}

class _MyAccountPageState extends State<_MyAccountPage> {
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _obscurePass = true;
  bool _obscureConfirm = true;
  int? _userId;
  String _oldUsername = '';
  String _oldPassword = '';

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
  }

  @override
  void dispose() {
    _userCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final currentUser = prefs.getString('current_user') ?? '';
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query(
      'users',
      where: 'username = ?',
      whereArgs: [currentUser],
    );
    if (!mounted) return;
    if (rows.isNotEmpty) {
      final u = rows.first;
      _userId = u['id'] as int?;
      _oldUsername = u['username']?.toString() ?? '';
      _oldPassword = u['password']?.toString() ?? '';
      _userCtrl.text = _oldUsername;
    }
    setState(() => _loading = false);
  }

  void _showPopup(String title, String message, {bool isError = false}) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: isError ? Colors.red : Colors.green,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(title)),
          ],
        ),
        content: Text(message),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveAccount() async {
    final newUsername = _userCtrl.text.trim();
    if (newUsername.isEmpty) {
      _showPopup('Gagal', 'Username tidak boleh kosong.', isError: true);
      return;
    }
    if (_userId == null) {
      _showPopup('Gagal', 'Data akun tidak ditemukan.', isError: true);
      return;
    }

    final newPassInput = _passCtrl.text;
    final confirmInput = _confirmCtrl.text;
    String finalPassword = _oldPassword;

    if (newPassInput.isNotEmpty || confirmInput.isNotEmpty) {
      if (newPassInput.length < 4) {
        _showPopup('Gagal', 'Password baru minimal 4 karakter.', isError: true);
        return;
      }
      if (newPassInput != confirmInput) {
        _showPopup('Gagal', 'Konfirmasi password tidak sama.', isError: true);
        return;
      }
      finalPassword = newPassInput;
    }

    setState(() => _saving = true);
    try {
      final db = await DatabaseHelper.instance.database;
      await db.update(
        'users',
        {
          'username': newUsername,
          'password': finalPassword,
        },
        where: 'id = ?',
        whereArgs: [_userId],
      );

      // Perbarui current_user jika username diganti
      if (newUsername != _oldUsername) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('current_user', newUsername);
      }

      _oldUsername = newUsername;
      _oldPassword = finalPassword;
      _passCtrl.clear();
      _confirmCtrl.clear();
      if (!mounted) return;
      setState(() => _saving = false);

      _showPopup(
        'Berhasil',
        'Username/password berhasil diperbarui.'
        '${newUsername != _oldUsername ? '' : ''}',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showPopup(
        'Gagal',
        'Username mungkin sudah dipakai, atau terjadi kesalahan: $e',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Akun Saya (Admin)')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Ganti username dan/atau password akun Admin yang sedang login.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _userCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passCtrl,
                  obscureText: _obscurePass,
                  decoration: InputDecoration(
                    labelText: 'Password Baru (kosongkan jika tidak ganti)',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePass ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscurePass = !_obscurePass),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _confirmCtrl,
                  obscureText: _obscureConfirm,
                  decoration: InputDecoration(
                    labelText: 'Konfirmasi Password Baru',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(_obscureConfirm ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _saving ? null : _saveAccount,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.save),
                  label: Text(_saving ? 'Menyimpan...' : 'Simpan Perubahan'),
                ),
              ],
            ),
    );
  }
}

// ============================================================
// HALAMAN PENGATURAN PAJAK & DISKON
// ============================================================
class _TaxDiscountPage extends StatefulWidget {
  const _TaxDiscountPage();
  @override
  State<_TaxDiscountPage> createState() => _TaxDiscountPageState();
}

class _TaxDiscountPageState extends State<_TaxDiscountPage> {
  final _taxCtrl = TextEditingController();
  final _discountCtrl = TextEditingController();

  bool _taxEnabled = false;
  bool _discountEnabled = false;
  String _discountType = 'percent'; // 'percent' atau 'nominal'
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _taxCtrl.dispose();
    _discountCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('settings', where: 'id = 1');
    if (!mounted) return;
    if (rows.isNotEmpty) {
      final s = rows.first;
      _taxEnabled = (s['tax_enabled'] ?? 0) == 1;
      _taxCtrl.text = ((s['tax_percent'] ?? 0) as num).toString();
      _discountEnabled = (s['discount_enabled'] ?? 0) == 1;
      _discountType = s['discount_type']?.toString() ?? 'percent';
      _discountCtrl.text = ((s['discount_value'] ?? 0) as num).toString();
    }
    setState(() => _loading = false);
  }

  Future<void> _saveSettings() async {
    final taxPercent = double.tryParse(_taxCtrl.text.trim()) ?? 0;
    final discountValue = double.tryParse(_discountCtrl.text.trim()) ?? 0;

    if (_taxEnabled && (taxPercent < 0 || taxPercent > 100)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Persentase pajak harus antara 0 - 100')),
      );
      return;
    }

    setState(() => _saving = true);
    final db = await DatabaseHelper.instance.database;
    await db.update(
      'settings',
      {
        'tax_enabled': _taxEnabled ? 1 : 0,
        'tax_percent': taxPercent,
        'discount_enabled': _discountEnabled ? 1 : 0,
        'discount_type': _discountType,
        'discount_value': discountValue,
      },
      where: 'id = 1',
    );

    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Pengaturan Pajak & Diskon disimpan!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pajak & Diskon'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _saving ? null : _saveSettings,
            tooltip: 'Simpan',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Pajak', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Aktifkan Pajak'),
                  value: _taxEnabled,
                  onChanged: (v) => setState(() => _taxEnabled = v),
                ),
                TextField(
                  controller: _taxCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Persentase Pajak (%)',
                    border: OutlineInputBorder(),
                    hintText: 'Contoh: 11',
                  ),
                ),
                const SizedBox(height: 24),
                const Text('Diskon', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Aktifkan Diskon'),
                  value: _discountEnabled,
                  onChanged: (v) => setState(() => _discountEnabled = v),
                ),
                const SizedBox(height: 8),
                const Text('Jenis Diskon', style: TextStyle(fontSize: 13, color: Colors.grey)),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Persen (%)'),
                      selected: _discountType == 'percent',
                      onSelected: (_) => setState(() => _discountType = 'percent'),
                    ),
                    ChoiceChip(
                      label: const Text('Nominal (Rp)'),
                      selected: _discountType == 'nominal',
                      onSelected: (_) => setState(() => _discountType = 'nominal'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _discountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: _discountType == 'percent'
                        ? 'Nilai Diskon (%)'
                        : 'Nilai Diskon (Rp)',
                    border: const OutlineInputBorder(),
                    hintText: _discountType == 'percent' ? 'Contoh: 10' : 'Contoh: 5000',
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _saving ? null : _saveSettings,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.save),
                  label: Text(_saving ? 'Menyimpan...' : 'Simpan Pengaturan'),
                ),
              ],
            ),
    );
  }
}
