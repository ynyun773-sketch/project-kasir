import 'package:barcode_widget/barcode_widget.dart';// tambahan baru
import 'package:gal/gal.dart';// tambahan baru
import 'package:flutter/rendering.dart'; // tambahan baru
import 'dart:typed_data'; // tambahan baru 
import 'dart:ui' as ui; // tambahan baru  
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobile_scanner/mobile_scanner.dart' hide Barcode; // tambahan baru
import '../db/database_helper.dart';
import '../printer_helper.dart'; // tambahan baru untuk cetak barcode
class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  List<Map<String, dynamic>> _items = [];
  final _fmt = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

  @override
  void initState() {
    super.initState();
    _load();
  }
    // penambahan method untuk scan barcode
    Future<String?> _scanBarcode() async {
    return Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const _BarcodeScannerPage()),
    );
  }
  // kode tambahan baru di bawah ini untuk menampilkan dialog preview barcode perubahan terjadi di sini 
  Future<String?> _generateBarcode(
      Map<String, dynamic>? item, String currentName, String currentPriceText) async {
    final type = await showDialog<String>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('Pilih Jenis Kode'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'code128'),
            child: const ListTile(
              leading: Icon(Icons.view_week),
              title: Text('Barcode (Code 128)'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'qr'),
            child: const ListTile(
              leading: Icon(Icons.qr_code_2),
              title: Text('QR Code'),
            ),
          ),
        ],
      ),
    );
    if (type == null) return null;
    if (!mounted) return null;

    String code;
    if (item != null && item['id'] != null) {
      code = 'PRD${(item['id'] as int).toString().padLeft(5, '0')}';
    } else {
      code = 'PRD${DateTime.now().millisecondsSinceEpoch}';
    }

    final priceVal = double.tryParse(currentPriceText.trim()) ?? 0;
    final priceFormatted = _fmt.format(priceVal);

    await showDialog(
      context: context,
      builder: (_) => _BarcodePreviewDialog(
        code: code,
        productName: currentName.trim().isEmpty ? 'Produk Baru' : currentName.trim(),
        priceText: priceFormatted,
        isQR: type == 'qr',
      ),
    );

    return code;
  }

  Future<void> _load() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('products', orderBy: 'name');
    setState(() => _items = rows);
  }

  Future<void> _edit([Map<String, dynamic>? item]) async {
    final nameCtrl = TextEditingController(text: item?['name'] ?? '');
    final priceCtrl = TextEditingController(text: (item?['price'] ?? '').toString());
    final stockCtrl = TextEditingController(text: (item?['stock'] ?? '').toString());
    final barcodeCtrl = TextEditingController(text: item?['barcode']?.toString() ?? '');
    
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(item == null ? 'Tambah Produk' : 'Edit Produk'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama')),
                TextField(controller: priceCtrl, keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Harga')),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: barcodeCtrl,
                        readOnly: true,
                        decoration: const InputDecoration(
                          labelText: 'Barcode / QR',
                          hintText: 'Hasil scan muncul di sini',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final result = await _scanBarcode();
                        if (result != null && result.isNotEmpty) {
                          barcodeCtrl.text = result;
                          setDialogState(() {});
                        }
                      },
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('Scan'),
                    ),
                  ],
                ), 
                // tambahan baru di bawah ini 
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,

                    child: OutlinedButton.icon( //tambahan sekaligus perbaikan di sini 
                    onPressed: () async {
                      final generated = await _generateBarcode(item, nameCtrl.text, priceCtrl.text);
                      if (generated != null && generated.isNotEmpty) {
                        barcodeCtrl.text = generated;
                        setDialogState(() {});
                      }
                    },
                    icon: const Icon(Icons.qr_code),
                    label: const Text('Generate Barcode / QR'),
                  ),
                ),
              
               
                 
                  TextField(controller: stockCtrl, keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Stok')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (result != true) return;
    final db = await DatabaseHelper.instance.database;
    final data = {
      'name': nameCtrl.text.trim(),
      'price': double.tryParse(priceCtrl.text) ?? 0,
      'stock': int.tryParse(stockCtrl.text) ?? 0,
      'type': 'barang',
      'barcode': barcodeCtrl.text.trim().isEmpty ? null : barcodeCtrl.text.trim(),
    };
    if (item == null) {
      await db.insert('products', data);
    } else {
      await db.update('products', data, where: 'id = ?', whereArgs: [item['id']]);
    }
    _load();
  }

  Future<void> _delete(int id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus Produk?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    final db = await DatabaseHelper.instance.database;
    await db.delete('products', where: 'id = ?', whereArgs: [id]);
    _load();
  }

    @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/bg_produk.png',
              fit: BoxFit.cover,
            ),
          ),
                    if (_items.isEmpty)
            const Center(child: Text('Belum ada produk. Tambahkan dengan tombol +'))
          else
            ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: _items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) { // pergantian di sini untuk menambahkan indikator stok habis
                    final p = _items[i];
                    final isOutOfStock = (p['stock'] as int) <= 0;
                    return Card(
                      color: isOutOfStock ? Colors.red.shade50 : null,
                      child: ListTile(
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                p['name'].toString(),
                                style: TextStyle(
                                  fontWeight: isOutOfStock ? FontWeight.bold : null,
                                ),
                              ),
                            ),
                            if (isOutOfStock)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.red,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'STOK HABIS',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_fmt.format(p['price'])} • Stok: ${p['stock']}',
                              style: TextStyle(
                                color: isOutOfStock ? Colors.red.shade700 : null,
                              ),
                            ),
                            if (isOutOfStock)
                              const Padding(
                                padding: EdgeInsets.only(top: 2),
                                child: Text(
                                  'Update stok atau hapus produk',
                                  style: TextStyle(
                                    color: Colors.red,
                                    fontSize: 11,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(p)),
                            IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(p['id'])),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _edit(),
        child: const Icon(Icons.add),
      ),
    );
  } 
}
// penambahan class untuk halaman scan barcode
class _BarcodeScannerPage extends StatefulWidget {
  const _BarcodeScannerPage();
  @override
  State<_BarcodeScannerPage> createState() => _BarcodeScannerPageState();
}

class _BarcodeScannerPageState extends State<_BarcodeScannerPage> {
  final MobileScannerController _controller = MobileScannerController();
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Barcode / QR')),
      body: MobileScanner(
        controller: _controller,
        onDetect: (capture) {
          if (_handled) return;
          final barcodes = capture.barcodes;
          if (barcodes.isNotEmpty) {
            final value = barcodes.first.rawValue;
            if (value != null && value.isNotEmpty) {
              _handled = true;
              Navigator.pop(context, value);
            }
          }
        },
      ),
    );
  }
}
class _BarcodePreviewDialog extends StatefulWidget {
  final String code;
  final String productName;
  final String priceText; // sedikit tambahan 
  final bool isQR;

  const _BarcodePreviewDialog({
    required this.code,
    required this.productName,
    required this.priceText, // sedikit tambahan
    required this.isQR,
  });

  @override
  State<_BarcodePreviewDialog> createState() => _BarcodePreviewDialogState();
}

class _BarcodePreviewDialogState extends State<_BarcodePreviewDialog> {
  final GlobalKey _boundaryKey = GlobalKey();
  bool _processing = false;
  // tambahan method baru di bawah ini 
  void _showPopupMessage(String title, String message, {bool isError = false}) {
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

  Future<Uint8List?> _captureImage() async {
    try {
      final boundary = _boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (e) {
      debugPrint('Capture error: $e');
      return null;
    }
  }
  
  // mengganti  SnackBar di _saveToGallery()
  Future<void> _saveToGallery() async {
    setState(() => _processing = true);
    try {
      final bytes = await _captureImage();
      if (bytes == null) throw Exception('Gagal membuat gambar');

      if (!await Gal.hasAccess()) {
        await Gal.requestAccess();
      }
      await Gal.putImageBytes(bytes, name: 'barcode_${widget.code}.png');

      _showPopupMessage(
        'Berhasil Disimpan',
        'Gambar barcode/QR berhasil disimpan ke Galeri.',
      );
    } catch (e) {
      _showPopupMessage(
        'Gagal Menyimpan',
        'Gagal simpan ke galeri: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

    // mengganti SnackBar di _printToPrinter()
  Future<void> _printToPrinter() async {
    setState(() => _processing = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final printerAddress = prefs.getString('printer_address');
      if (printerAddress == null) {
        _showPopupMessage(
          'Printer Belum Diatur',
          'Silakan atur printer Bluetooth terlebih dahulu di menu Advanced.',
          isError: true,
        );
        return;
      }

      final bytes = await _captureImage();
      if (bytes == null) throw Exception('Gagal membuat gambar');

      await PrinterHelper().printImage(
        imageBytes: bytes,
        deviceAddress: printerAddress,
      );

      _showPopupMessage(
        'Perintah Cetak Dikirim',
        'Gambar barcode/QR telah dikirim ke printer.',
      );
    } catch (e) {
      _showPopupMessage(
        'Gagal Mencetak',
        'Gagal cetak: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.isQR ? 'Preview QR Code' : 'Preview Barcode'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              key: _boundaryKey,
              child: Container(
                width: 384,
                color: Colors.white,
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.productName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    
                    const SizedBox(height: 2),//menambahkan Tampilkan harga di dalam kotak putih
                    Text(
                      widget.priceText,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (widget.isQR)
                      BarcodeWidget(
                        barcode: Barcode.qrCode(),
                        data: widget.code,
                        width: 180,
                        height: 180,
                        drawText: false,
                        color: Colors.black,
                        backgroundColor: Colors.white,
                      )
                    else
                      BarcodeWidget(
                        barcode: Barcode.code128(),
                        data: widget.code,
                        width: 280,
                        height: 80,
                        drawText: true,
                        style: const TextStyle(color: Colors.black, fontSize: 12),
                        color: Colors.black,
                        backgroundColor: Colors.white,
                      ),
                    if (widget.isQR) ...[
                      const SizedBox(height: 8),
                      Text(
                        widget.code,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Kode: ${widget.code}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _processing ? null : () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
        OutlinedButton.icon(
          onPressed: _processing ? null : _saveToGallery,
          icon: const Icon(Icons.save_alt, size: 18),
          label: const Text('Simpan Galeri'),
        ),
        FilledButton.icon(
          onPressed: _processing ? null : _printToPrinter,
          icon: const Icon(Icons.print, size: 18),
          label: const Text('Cetak'),
        ),
      ],
    );
  }
}
