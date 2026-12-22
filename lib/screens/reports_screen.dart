import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../db/database_helper.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  List<Map<String, dynamic>> _transactions = [];
  final _fmt = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  final _dateFmt = DateFormat('dd/MM/yyyy HH:mm');

  // Data tambahan untuk tampilan layar (sama seperti PDF)
  Map<Object?, List<Map<String, dynamic>>> _itemsByTxId = {};
  Map<Object?, double> _cashPaidByTxId = {};
  Map<Object?, double> _debtAmountByTxId = {};
  Map<Object?, Map<String, dynamic>> _debtByTxId = {};
  double _totalPendapatan = 0;
  double _totalHutangHariIni = 0;

  @override
  void initState() {
    super.initState();
    _loadTodayTransactions();
  }

  Future<void> _loadTodayTransactions() async {
    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day).toIso8601String();
    final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59).toIso8601String();

    final rows = await db.query(
      'transactions',
      where: 'created_at >= ? AND created_at <= ?',
      whereArgs: [startOfDay, endOfDay],
      orderBy: 'created_at DESC',
    );

    // Ambil data hutang hari ini
    final debtRows = await db.query(
      'debts',
      where: 'created_at >= ? AND created_at <= ?',
      whereArgs: [startOfDay, endOfDay],
    );

    // Ambil item transaksi hari ini
    final Map<Object?, List<Map<String, dynamic>>> itemsMap = {};
    if (rows.isNotEmpty) {
      final txIds = rows.map((t) => t['id']).toList();
      final placeholders = List.filled(txIds.length, '?').join(',');
      final itemRows = await db.query(
        'transaction_items',
        where: 'transaction_id IN ($placeholders)',
        whereArgs: txIds,
        orderBy: 'id ASC',
      );
      for (final item in itemRows) {
        final tid = item['transaction_id'];
        itemsMap.putIfAbsent(tid, () => []).add(item);
      }
    }

    final Map<Object?, double> cashMap = {};
    final Map<Object?, double> debtMap = {};
    final Map<Object?, Map<String, dynamic>> debtInfoMap = {};
    double totalHutang = 0;

    for (var d in debtRows) {
      final txId = d['transaction_id'];
      if (txId != null) {
        cashMap[txId] = (d['cash_paid'] as num).toDouble();
        debtMap[txId] = (d['debt_amount'] as num).toDouble();
        debtInfoMap[txId] = d;
      }
      totalHutang += (d['remaining'] as num).toDouble();
    }

    double totalPendapatan = 0;
    for (var tx in rows) {
      final method = tx['payment_method'].toString().toLowerCase();
      final total = (tx['total'] as num).toDouble();
      if (method == 'hutang') {
        final txId = tx['id'];
        if (txId != null) {
          totalPendapatan += cashMap[txId] ?? 0;
        }
      } else {
        totalPendapatan += total;
      }
    }

    setState(() {
      _transactions = rows;
      _itemsByTxId = itemsMap;
      _cashPaidByTxId = cashMap;
      _debtAmountByTxId = debtMap;
      _debtByTxId = debtInfoMap;
      _totalPendapatan = totalPendapatan;
      _totalHutangHariIni = totalHutang;
    });
  }

  Future<void> _sharePdf() async {
    if (_transactions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Belum ada transaksi hari ini.')));
      return;
    }

    final db = await DatabaseHelper.instance.database;
    final settings = await db.query('settings', where: 'id = 1');
    final storeName = settings.first['store_name']?.toString() ?? 'Toko';
    final storeAddress = settings.first['store_address']?.toString() ?? '';

    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day).toIso8601String();
    final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59).toIso8601String();

    // Ambil data hutang yang dibuat hari ini
    final debtRows = await db.query(
      'debts',
      where: 'created_at >= ? AND created_at <= ?',
      whereArgs: [startOfDay, endOfDay],
    );

    // Ambil semua item transaksi hari ini (dikelompokkan per transaction_id)
    final Map<Object?, List<Map<String, dynamic>>> itemsByTxId = {};
    if (_transactions.isNotEmpty) {
      final txIds = _transactions.map((t) => t['id']).toList();
      final placeholders = List.filled(txIds.length, '?').join(',');
      final itemRows = await db.query(
        'transaction_items',
        where: 'transaction_id IN ($placeholders)',
        whereArgs: txIds,
        orderBy: 'id ASC',
      );
      for (final item in itemRows) {
        final tid = item['transaction_id'];
        itemsByTxId.putIfAbsent(tid, () => []).add(item);
      }
    }

    final Map<Object?, double> cashPaidByTxId = {};
    final Map<Object?, double> debtAmountByTxId = {};
    final Map<Object?, Map<String, dynamic>> debtByTxId = {};
    double totalHutangHariIni = 0;

    for (var d in debtRows) {
      final txId = d['transaction_id'];
      if (txId != null) {
        cashPaidByTxId[txId] = (d['cash_paid'] as num).toDouble();
        debtAmountByTxId[txId] = (d['debt_amount'] as num).toDouble();
        debtByTxId[txId] = d;
      }
      // Sisa hutang yang belum lunas saja
      totalHutangHariIni += (d['remaining'] as num).toDouble();
    }

    final pdf = pw.Document();
    double totalPendapatan = 0;

    for (var tx in _transactions) {
      final method = tx['payment_method'].toString().toLowerCase();
      final total = (tx['total'] as num).toDouble();
      if (method == 'hutang') {
        final txId = tx['id'];
        if (txId != null) {
          totalPendapatan += cashPaidByTxId[txId] ?? 0;
        }
      } else {
        totalPendapatan += total;
      }
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return [
            pw.Header(
              level: 0,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Laporan Harian', style: const pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
                  pw.Text(storeName, style: const pw.TextStyle(fontSize: 16)),
                  pw.Text(storeAddress, style: const pw.TextStyle(fontSize: 12)),
                  pw.SizedBox(height: 10),
                  pw.Text('Tanggal: ${DateFormat('dd MMMM yyyy').format(now)}'),
                  pw.Divider(),
                ],
              ),
            ),
            pw.TableHelper.fromTextArray(
              headers: ['Waktu', 'Kode', 'Kasir', 'Metode', 'Barang', 'Penghutang', 'Total'],
              cellStyle: const pw.TextStyle(fontSize: 9),
              headerStyle: const pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
              data: _transactions.map((tx) {
                final date = DateTime.parse(tx['created_at'].toString());
                final method = tx['payment_method'].toString().toLowerCase();
                final txId = tx['id'];

                String totalText = _fmt.format(tx['total']);
                if (method == 'hutang' && txId != null) {
                  final paid = cashPaidByTxId[txId] ?? 0;
                  final debt = debtAmountByTxId[txId] ?? 0;
                  totalText = '${_fmt.format(paid)}\n(DP ${_fmt.format(paid)}, Hutang ${_fmt.format(debt)})';
                }

                final txItems = itemsByTxId[txId] ?? [];
                final itemText = txItems.isEmpty
                    ? '-'
                    : txItems.map((it) {
                        final name = it['product_name'].toString();
                        final qty = it['qty'];
                        return '$name (${qty}x)';
                      }).join('\n');

                String debtorText = '-';
                if (method == 'hutang' && txId != null) {
                  final dInfo = debtByTxId[txId];
                  if (dInfo != null) {
                    final name = dInfo['customer_name']?.toString().trim() ?? '';
                    final address = dInfo['customer_address']?.toString().trim() ?? '';
                    final note = dInfo['customer_note']?.toString().trim() ?? '';
                    final parts = <String>[];
                    if (name.isNotEmpty) parts.add('Nama: $name');
                    if (address.isNotEmpty) parts.add('Alamat: $address');
                    if (note.isNotEmpty) parts.add('Catatan: $note');
                    if (parts.isNotEmpty) debtorText = parts.join('\n');
                  }
                }

                return [
                  _dateFmt.format(date),
                  tx['code'].toString(),
                  tx['cashier'].toString(),
                  tx['payment_method'].toString().toUpperCase(),
                  itemText,
                  debtorText,
                  totalText,
                ];
              }).toList(),
            ),
            pw.SizedBox(height: 20),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Total Pendapatan: ${_fmt.format(totalPendapatan)}',
                    style: const pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Total Hutang Hari Ini: ${_fmt.format(totalHutangHariIni)}',
                    style: const pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.red),
                  ),
                ],
              ),
            ),
          ];
        },
      ),
    );

    final output = await getTemporaryDirectory();
    final file = File("${output.path}/laporan_harian.pdf");
    await file.writeAsBytes(await pdf.save());

    // ignore: deprecated_member_use
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Laporan Harian $storeName',
      text: 'Berikut adalah laporan transaksi tanggal ${DateFormat('dd/MM/yyyy').format(now)}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/bg_laporan.png',
              fit: BoxFit.cover,
            ),
          ),
          ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
            children: [
              // Ringkasan atas (sama seperti PDF)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Total Pendapatan: ${_fmt.format(_totalPendapatan)}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Total Hutang Hari Ini: ${_fmt.format(_totalHutangHariIni)}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.red,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (_transactions.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: Text('Belum ada transaksi hari ini.')),
                )
              else
                ..._transactions.map((tx) {
                  final date = DateTime.parse(tx['created_at'].toString());
                  final method = tx['payment_method'].toString().toLowerCase();
                  final txId = tx['id'];

                  String totalText = _fmt.format(tx['total']);
                  if (method == 'hutang' && txId != null) {
                    final paid = _cashPaidByTxId[txId] ?? 0;
                    final debt = _debtAmountByTxId[txId] ?? 0;
                    totalText = '${_fmt.format(paid)}\n(DP ${_fmt.format(paid)}, Hutang ${_fmt.format(debt)})';
                  }

                  final txItems = _itemsByTxId[txId] ?? [];
                  final itemText = txItems.isEmpty
                      ? '-'
                      : txItems.map((it) {
                          final name = it['product_name'].toString();
                          final qty = it['qty'];
                          return '$name (${qty}x)';
                        }).join('\n');

                  final dInfo = (method == 'hutang' && txId != null) ? _debtByTxId[txId] : null;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    tx['code'].toString(),
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                                Text(
                                  totalText,
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${_dateFmt.format(date)} • Kasir: ${tx['cashier']} • ${tx['payment_method'].toString().toUpperCase()}',
                              style: const TextStyle(fontSize: 12, color: Colors.black87),
                            ),
                            const Divider(),
                            const Text('Barang:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                            Text(itemText, style: const TextStyle(fontSize: 12)),
                            if (dInfo != null) ...[
                              const Divider(),
                              const Text('Penghutang:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                              if ((dInfo['customer_name']?.toString().trim() ?? '').isNotEmpty)
                                Text('Nama: ${dInfo['customer_name']}', style: const TextStyle(fontSize: 12)),
                              if ((dInfo['customer_address']?.toString().trim() ?? '').isNotEmpty)
                                Text('Alamat: ${dInfo['customer_address']}', style: const TextStyle(fontSize: 12)),
                              if ((dInfo['customer_note']?.toString().trim() ?? '').isNotEmpty)
                                Text('Catatan: ${dInfo['customer_note']}', style: const TextStyle(fontSize: 12)),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _sharePdf,
        icon: const Icon(Icons.picture_as_pdf),
        label: const Text('Ekspor PDF & Share'),
      ),
    );
  }
}
