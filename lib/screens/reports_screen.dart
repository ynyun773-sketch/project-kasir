import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:fl_chart/fl_chart.dart';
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

  Map<Object?, List<Map<String, dynamic>>> _itemsByTxId = {};
  Map<Object?, double> _cashPaidByTxId = {};
  Map<Object?, double> _debtAmountByTxId = {};
  Map<Object?, Map<String, dynamic>> _debtByTxId = {};
  double _totalPendapatan = 0;
  double _totalHutangHariIni = 0;

    // ignore: prefer_final_fields
  DateTime _selectedDate = DateTime.now(); // Digunakan untuk filter laporan berdasarkan tanggal (jika diperlukan)

  String _chartPeriod = 'harian';
  List<String> _chartLabels = [];
  List<double> _chartValues = [];
  double _chartMaxValue = 0;

  @override
  void initState() {
    super.initState();
    _loadTodayTransactions();
  }

    bool get _isToday {
    final now = DateTime.now();
    return _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;
  }

  bool get _isYesterday {
    final y = DateTime.now().subtract(const Duration(days: 1));
    return _selectedDate.year == y.year &&
        _selectedDate.month == y.month &&
        _selectedDate.day == y.day;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (picked == null) return;
    setState(() => _selectedDate = picked);
    await _loadTodayTransactions();
  }

  Future<void> _setSelectedDate(DateTime dt) async {
    setState(() => _selectedDate = dt);
    await _loadTodayTransactions();
  }

  Future<void> _loadTodayTransactions() async {
    final db = await DatabaseHelper.instance.database;
    final target = _selectedDate;
    final startOfDay = DateTime(target.year, target.month, target.day).toIso8601String();
    final endOfDay = DateTime(target.year, target.month, target.day, 23, 59, 59).toIso8601String();

    final rows = await db.query(
      'transactions',
      where: 'created_at >= ? AND created_at <= ?',
      whereArgs: [startOfDay, endOfDay],
      orderBy: 'created_at DESC',
    );

    final debtRows = await db.query(
      'debts',
      where: 'created_at >= ? AND created_at <= ?',
      whereArgs: [startOfDay, endOfDay],
    );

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
    await _loadChartData();
  }

  String _compactRupiah(double v) {
    if (v >= 1000000000) {
      return '${(v / 1000000000).toStringAsFixed(1)}M';
    } else if (v >= 1000000) {
      final jt = v / 1000000;
      return '${jt == jt.roundToDouble() ? jt.toStringAsFixed(0) : jt.toStringAsFixed(1)}jt';
    } else if (v >= 1000) {
      final rb = v / 1000;
      return '${rb == rb.roundToDouble() ? rb.toStringAsFixed(0) : rb.toStringAsFixed(1)}rb';
    }
    return v.toStringAsFixed(0);
  }

  Future<void> _loadChartData([String? period]) async {
    if (period != null) _chartPeriod = period;
    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now();

    late DateTime startDt;
    late DateTime endDt;
    late List<DateTime> bucketDates;
    late List<String> labels;

    if (_chartPeriod == 'harian') {
      final today = DateTime(now.year, now.month, now.day);
      startDt = today.subtract(const Duration(days: 6));
      endDt = DateTime(now.year, now.month, now.day, 23, 59, 59);
      bucketDates = List.generate(7, (i) => startDt.add(Duration(days: i)));
      labels = bucketDates.map((d) => DateFormat('dd/MM').format(d)).toList();
    } else if (_chartPeriod == 'bulanan') {
      final startMonth = DateTime(now.year, now.month - 5, 1);
      startDt = startMonth;
      endDt = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
      bucketDates = List.generate(6, (i) => DateTime(now.year, now.month - 5 + i, 1));
      labels = bucketDates.map((d) => DateFormat('MM/yy').format(d)).toList();
    } else {
      final startYear = now.year - 4;
      startDt = DateTime(startYear, 1, 1);
      endDt = DateTime(now.year, 12, 31, 23, 59, 59);
      bucketDates = List.generate(5, (i) => DateTime(startYear + i, 1, 1));
      labels = bucketDates.map((d) => d.year.toString()).toList();
    }

    final rows = await db.query(
      'transactions',
      where: 'created_at >= ? AND created_at <= ?',
      whereArgs: [startDt.toIso8601String(), endDt.toIso8601String()],
    );

    final Map<Object?, double> cashPaidMap = {};
    if (rows.isNotEmpty) {
      final txIds = rows.map((t) => t['id']).toList();
      final placeholders = List.filled(txIds.length, '?').join(',');
      final debtRows = await db.query(
        'debts',
        where: 'transaction_id IN ($placeholders)',
        whereArgs: txIds,
      );
      for (final d in debtRows) {
        final tid = d['transaction_id'];
        if (tid != null) {
          cashPaidMap[tid] = (d['cash_paid'] as num).toDouble();
        }
      }
    }

    final values = List<double>.filled(bucketDates.length, 0);

    for (final tx in rows) {
      final method = tx['payment_method'].toString().toLowerCase();
      final total = (tx['total'] as num).toDouble();
      double rev;
      if (method == 'hutang') {
        rev = cashPaidMap[tx['id']] ?? 0;
      } else {
        rev = total;
      }
      if (rev <= 0) continue;

      final dt = DateTime.tryParse(tx['created_at'].toString());
      if (dt == null) continue;

      int idx = -1;
      if (_chartPeriod == 'harian') {
        final day = DateTime(dt.year, dt.month, dt.day);
        idx = day.difference(startDt).inDays;
      } else if (_chartPeriod == 'bulanan') {
        idx = (dt.year - bucketDates.first.year) * 12 + (dt.month - bucketDates.first.month);
      } else {
        idx = dt.year - bucketDates.first.year;
      }

      if (idx >= 0 && idx < values.length) {
        values[idx] += rev;
      }
    }

    double maxVal = 0;
    for (final v in values) {
      if (v > maxVal) maxVal = v;
    }

    if (!mounted) return;
    setState(() {
      _chartLabels = labels;
      _chartValues = values;
      _chartMaxValue = maxVal;
    });
  }

    Future<void> _sharePdf() async {
    if (_transactions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada transaksi pada tanggal ini.')),
      );
      return;
    }

    final db = await DatabaseHelper.instance.database;
    final settings = await db.query('settings', where: 'id = 1');
    final storeName = settings.first['store_name']?.toString() ?? 'Toko';
    final storeAddress = settings.first['store_address']?.toString() ?? '';

    final now = _selectedDate; // perubahan di sini 
    final startOfDay = DateTime(now.year, now.month, now.day).toIso8601String();
    final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59).toIso8601String();

    final debtRows = await db.query(
      'debts',
      where: 'created_at >= ? AND created_at <= ?',
      whereArgs: [startOfDay, endOfDay],
    );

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

    // Data grafik untuk PDF (mengikuti periode yang sedang dipilih di layar)
    final maxChartVal = _chartValues.fold<double>(0, (a, b) => a > b ? a : b);
    final totalChartVal = _chartValues.fold<double>(0, (a, b) => a + b);
    String periodTitle = '7 Hari Terakhir';
    if (_chartPeriod == 'bulanan') periodTitle = '6 Bulan Terakhir';
    if (_chartPeriod == 'tahunan') periodTitle = 'Tahunan';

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
                  pw.Text('Laporan Harian',
                      style: const pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
                  pw.Text(storeName, style: const pw.TextStyle(fontSize: 16)),
                  pw.Text(storeAddress, style: const pw.TextStyle(fontSize: 12)),
                  pw.SizedBox(height: 10),
                  pw.Text('Tanggal: ${DateFormat('dd MMMM yyyy').format(now)}'),
                  pw.Divider(),
                ],
              ),
            ),
            // TAMBAHAN: Grafik Penjualan di PDF
            if (_chartValues.isNotEmpty && maxChartVal > 0) ...[
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400),
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                          pw.Text(
                          'Grafik Penjualan ($periodTitle)',
                          style: const pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                        ),
                          pw.Text(
                          'Total: ${_fmt.format(totalChartVal)}',
                          style: const pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 10),
                    pw.SizedBox(
                      height: 110,
                      child: pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: List.generate(_chartValues.length, (i) {
                          final val = _chartValues[i];
                          final barHeight = maxChartVal > 0 ? (val / maxChartVal) * 70.0 : 0.0;
                          return pw.Expanded(
                            child: pw.Column(
                              mainAxisAlignment: pw.MainAxisAlignment.end,
                              children: [
                                pw.Text(
                                  val > 0 ? _compactRupiah(val) : '',
                                  style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700),
                                ),
                                pw.SizedBox(height: 2),
                                pw.Container(
                                  height: barHeight < 2 && val > 0 ? 2 : barHeight,
                                  margin: const pw.EdgeInsets.symmetric(horizontal: 6),
                                decoration: pw.BoxDecoration(
                                  border: pw.Border.all(color: PdfColors.grey400),
                                    borderRadius: pw.BorderRadius.circular(6),
                                  color: PdfColors.green600,  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ),
                    pw.Divider(color: PdfColors.grey400, thickness: 0.5),
                    pw.Row(
                      children: List.generate(_chartLabels.length, (i) {
                        return pw.Expanded(
                          child: pw.Text(
                            _chartLabels[i],
                            textAlign: pw.TextAlign.center,
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              ),
            pw.SizedBox(height: 16),
            ],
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
                  totalText =
                      '${_fmt.format(paid)}\n(DP ${_fmt.format(paid)}, Hutang ${_fmt.format(debt)})';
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
                  pw. Text(
                    'Total Hutang${_isToday ? ' Hari Ini' : ''}: ${_fmt.format(totalHutangHariIni)}', // update perubahan kode di baris ini 
                    style: const pw.TextStyle(
                        fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.red),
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
            // TAMBAHAN: Kartu Filter Tanggal
            Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.calendar_today, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              DateFormat('dd MMMM yyyy').format(_selectedDate),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _pickDate,
                            icon: const Icon(Icons.edit_calendar, size: 16),
                            label: const Text('Pilih Tanggal'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('Hari Ini'),
                            selected: _isToday,
                            onSelected: (_) => _setSelectedDate(DateTime.now()),
                          ),
                          ChoiceChip(
                            label: const Text('Kemarin'),
                            selected: _isYesterday,
                            onSelected: (_) => _setSelectedDate(
                              DateTime.now().subtract(const Duration(days: 1)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Kartu Grafik Penjualan
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Grafik Penjualan',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          ChoiceChip(
                            label: const Text('7 Hari Terakhir'),
                            selected: _chartPeriod == 'harian',
                            onSelected: (_) => _loadChartData('harian'),
                          ),
                          ChoiceChip(
                            label: const Text('6 Bulan Terakhir'),
                            selected: _chartPeriod == 'bulanan',
                            onSelected: (_) => _loadChartData('bulanan'),
                          ),
                          ChoiceChip(
                            label: const Text('Tahunan'),
                            selected: _chartPeriod == 'tahunan',
                            onSelected: (_) => _loadChartData('tahunan'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (_chartValues.isEmpty || _chartMaxValue <= 0)
                        const SizedBox(
                          height: 120,
                          child: Center(child: Text('Belum ada data penjualan pada periode ini.')),
                        )
                      else
                        SizedBox(
                          height: 200,
                          child: BarChart(
                            BarChartData(
                              maxY: _chartMaxValue * 1.25,
                              minY: 0,
                              gridData: const FlGridData(
                                show: true,
                                drawVerticalLine: false,
                              ),
                              borderData: FlBorderData(show: false),
                              titlesData: FlTitlesData(
                                topTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                rightTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                leftTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 44,
                                    getTitlesWidget: (value, meta) {
                                      return Text(
                                        _compactRupiah(value),
                                        style: const TextStyle(fontSize: 9),
                                      );
                                    },
                                  ),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 24,
                                    getTitlesWidget: (value, meta) {
                                      final idx = value.toInt();
                                      if (idx < 0 || idx >= _chartLabels.length) {
                                        return const SizedBox.shrink();
                                      }
                                      return Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          _chartLabels[idx],
                                          style: const TextStyle(fontSize: 9),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              barGroups: List.generate(_chartValues.length, (i) {
                                return BarChartGroupData(
                                  x: i,
                                  barRods: [
                                    BarChartRodData(
                                      toY: _chartValues[i],
                                      color: Colors.green.shade600,
                                      width: 14,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ],
                                );
                              }),
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'Total Periode: ${_fmt.format(_chartValues.fold<double>(0, (a, b) => a + b))}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Ringkasan atas (memakai _totalPendapatan & _totalHutangHariIni)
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
                  child: Center(child: Text('Belum ada transaksi pada tanggal ini.')), // kode di perbarui di sini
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
                            const Text('Barang:',
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                            Text(itemText, style: const TextStyle(fontSize: 12)),
                            if (dInfo != null) ...[
                              const Divider(),
                              const Text('Penghutang:',
                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                              if ((dInfo['customer_name']?.toString().trim() ?? '').isNotEmpty)
                                Text('Nama: ${dInfo['customer_name']}',
                                    style: const TextStyle(fontSize: 12)),
                              if ((dInfo['customer_address']?.toString().trim() ?? '').isNotEmpty)
                                Text('Alamat: ${dInfo['customer_address']}',
                                    style: const TextStyle(fontSize: 12)),
                              if ((dInfo['customer_note']?.toString().trim() ?? '').isNotEmpty)
                                Text('Catatan: ${dInfo['customer_note']}',
                                    style: const TextStyle(fontSize: 12)),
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
