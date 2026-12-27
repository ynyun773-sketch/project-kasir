import 'dart:typed_data';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:intl/intl.dart';

class PrinterHelper {
  BlueThermalPrinter bluetooth = BlueThermalPrinter.instance;
  final _fmt = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

  // Cetak Struk
  Future<void> printReceipt({
    required String storeName,
    required String storeAddress,
    required String cashierName,
    required String trxCode,
    required String date,
    required List<Map<String, dynamic>> items,
    required double total,
    required String paymentMethod,
    required String deviceAddress, // MAC Address printer
    double? cashPaid, // Tambahan: uang diterima (khusus tunai)
    double? change, // Tambahan: kembalian (khusus tunai)
    String? receiptFooter, // Tambahan: teks footer struk
    bool showAddress = true, // Tambahan: tampilkan alamat toko?
    double? subtotal, // Tambahan: subtotal sebelum diskon & pajak
    double? discountAmount, // Tambahan: nominal diskon
    bool taxEnabled = false, // Tambahan: apakah pajak aktif?
    double? taxAmount, // Tambahan: nominal pajak
  }) async {
    try {
      bool? isConnected = await bluetooth.isConnected;
      if (isConnected != true) {
        BluetoothDevice device = BluetoothDevice(deviceAddress, 'Printer');
        await bluetooth.connect(device);
      }

      // Mulai Cetak
      bluetooth.printCustom(storeName, 2, 1);
      if (showAddress && storeAddress.trim().isNotEmpty) {
        bluetooth.printCustom(storeAddress, 1, 1);
      }
      bluetooth.printNewLine();
      bluetooth.printCustom('--------------------------------', 1, 1);

      bluetooth.printLeftRight('Kasir: $cashierName', trxCode, 1);
      bluetooth.printCustom('Waktu: $date', 1, 0);
      bluetooth.printCustom('--------------------------------', 1, 1);

      // Cetak Item
      for (var item in items) {
        bluetooth.printLeftRight(item['name'], _fmt.format(item['price']), 1);
        bluetooth.printLeftRight('  ${item['qty']} x', _fmt.format(item['subtotal']), 1);
      }

      bluetooth.printCustom('--------------------------------', 1, 1);

      // Cetak rincian Subtotal, Diskon, Pajak (jika subtotal dikirim)
      if (subtotal != null) {
        bluetooth.printLeftRight('SUBTOTAL', _fmt.format(subtotal), 1);
        bluetooth.printLeftRight('DISKON', '-${_fmt.format(discountAmount ?? 0)}', 1);
        if (taxEnabled) {
          bluetooth.printLeftRight('PAJAK', _fmt.format(taxAmount ?? 0), 1);
        }
      }

      bluetooth.printLeftRight('TOTAL', _fmt.format(total), 1);
      bluetooth.printLeftRight('BAYAR', paymentMethod.toUpperCase(), 1);

      // Cetak uang tunai dan kembalian jika metode tunai
      if (paymentMethod.toLowerCase() == 'tunai' && cashPaid != null && change != null) {
        bluetooth.printLeftRight('TUNAI', _fmt.format(cashPaid), 1);
        bluetooth.printLeftRight('KEMBALI', _fmt.format(change), 1);
      }

      bluetooth.printNewLine();

      // Cetak footer struk (bisa multi-baris)
      final footer = receiptFooter ?? 'Terima Kasih Atas Kunjungan Anda';
      if (footer.trim().isNotEmpty) {
        for (final line in footer.split('\n')) {
          bluetooth.printCustom(line, 1, 1);
        }
      }

      bluetooth.printNewLine();
      bluetooth.printNewLine();
    } catch (e) {
      // ignore: avoid_print
      print("Error print: $e");
    }
  }

  // Cetak gambar (barcode / QR) ke printer thermal
  Future<void> printImage({
    required Uint8List imageBytes,
    required String deviceAddress,
  }) async {
    try {
      bool? isConnected = await bluetooth.isConnected;
      if (isConnected != true) {
        BluetoothDevice device = BluetoothDevice(deviceAddress, 'Printer');
        await bluetooth.connect(device);
      }
      await bluetooth.printImageBytes(imageBytes);
      bluetooth.printNewLine();
      bluetooth.printNewLine();
    } catch (e) {
      // ignore: avoid_print
      print("Error print image: $e");
    }
  }
}
