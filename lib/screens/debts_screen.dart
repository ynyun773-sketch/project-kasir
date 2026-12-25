import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../db/database_helper.dart';
import '../printer_helper.dart';

class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key});
  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  List<Map<String, dynamic>> _debts = [];
  double? _debtLimit; // TAMBAHAN: limit hutang per orang (null = tanpa batas)
  final _fmt = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  final _dateFmt = DateFormat('dd/MM/yyyy HH:mm');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query(
      'debts',
      orderBy: 'status ASC, created_at DESC',
    );
    // TAMBAHAN: muat limit hutang dari SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    final limit = prefs.getDouble('debt_limit');
    setState(() {
      _debts = rows;
      _debtLimit = limit;
    });
  }

  // TAMBAHAN: dialog untuk mengatur limit hutang
  Future<void> _setDebtLimit() async {
    final ctrl = TextEditingController(
      text: _debtLimit != null ? _debtLimit!.toStringAsFixed(0) : '',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Atur Limit Hutang'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Batas maksimal sisa hutang per orang.'),
            const SizedBox(height: 8),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Limit Hutang (Rp)'),
            ),
            const SizedBox(height: 8),
            const Text(
              'Kosongkan atau isi 0 = tanpa batas.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (!mounted) return;

    final val = double.tryParse(ctrl.text.trim()) ?? 0;
    final prefs = await SharedPreferences.getInstance();
    if (val <= 0) {
      await prefs.remove('debt_limit');
      if (!mounted) return;
      setState(() => _debtLimit = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Limit hutang dihapus (tanpa batas)')),
      );
    } else {
      await prefs.setDouble('debt_limit', val);
      if (!mounted) return;
      setState(() => _debtLimit = val);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Limit hutang disimpan: ${_fmt.format(val)}')),
      );
    }
  }

  Future<void> _payDebt(Map<String, dynamic> debt) async {
    final remaining = (debt['remaining'] as num).toDouble();

    final amountCtrl = TextEditingController(text: remaining.toStringAsFixed(0));
    final amountResult = await showDialog<double>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialogState) {
          final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
          final valid = amount > 0 && amount <= remaining;
          return AlertDialog(
            title: Text('Bayar Hutang - ${debt['customer_name']}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Sisa Hutang: ${_fmt.format(remaining)}'),
                const SizedBox(height: 8),
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Jumlah Bayar'),
                  onChanged: (_) => setDialogState(() {}),
                ),
                const SizedBox(height: 8),
                if (amountCtrl.text.trim().isNotEmpty && !valid)
                  Text(
                    amount <= 0
                        ? 'Jumlah harus lebih dari 0'
                        : 'Melebihi sisa hutang',
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: valid ? () => Navigator.pop(context, amount) : null,
                child: const Text('Lanjut'),
              ),
            ],
          );
        },
      ),
    );
    if (amountResult == null) return;
    if (!mounted) return;
    final amount = amountResult;

    final method = await showDialog<String>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('Metode Pembayaran'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'tunai'),
            child: const ListTile(
                leading: Icon(Icons.payments), title: Text('Tunai')),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'qris'),
            child: const ListTile(
                leading: Icon(Icons.qr_code),
                title: Text('QRIS / Non-Tunai')),
          ),
        ],
      ),
    );
    if (method == null) return;
    if (!mounted) return;

    double? cashPaid;
    double? changeAmount;
    if (method == 'tunai') {
      final cashCtrl = TextEditingController();
      final cashOk = await showDialog<bool>(
        context: context,
        builder: (_) => StatefulBuilder(
          builder: (context, setDialogState) {
            final cash = double.tryParse(cashCtrl.text.trim()) ?? 0;
            final valid =
                cashCtrl.text.trim().isNotEmpty && cash >= amount;
            return AlertDialog(
              title: const Text('Pembayaran Tunai'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Jumlah Bayar: ${_fmt.format(amount)}'),
                  TextField(
                    controller: cashCtrl,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    decoration:
                        const InputDecoration(labelText: 'Uang Diterima'),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 12),
                  if (cashCtrl.text.trim().isNotEmpty)
                    if (cash < amount)
                      Text('Uang kurang: ${_fmt.format(amount - cash)}',
                          style: const TextStyle(color: Colors.red))
                    else
                      Text('Kembalian: ${_fmt.format(cash - amount)}',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold)),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: valid ? () => Navigator.pop(context, true) : null,
                  child: const Text('Bayar'),
                ),
              ],
            );
          },
        ),
      );
      if (cashOk != true) return;
      if (!mounted) return;
      cashPaid = double.tryParse(cashCtrl.text.trim()) ?? 0;
      changeAmount = cashPaid - amount;
    }

    if (method == 'qris') {
      final db = await DatabaseHelper.instance.database;
      final settings = await db.query('settings', where: 'id = 1');
      final qrisPath = settings.isNotEmpty
          ? (settings.first['qris_path']?.toString() ?? '')
          : '';
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Scan QRIS'),
          content: qrisPath.isNotEmpty
              ? Image.file(File(qrisPath), height: 300, fit: BoxFit.contain)
              : const Text('Gambar QRIS belum diatur di menu Advanced.'),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Selesai Bayar'),
            ),
          ],
        ),
      );
    }

    final db = await DatabaseHelper.instance.database;
    final prefs = await SharedPreferences.getInstance();
    final cashier = prefs.getString('current_user') ?? 'admin';
    final now = DateTime.now();
    final code = 'HUTANG${now.millisecondsSinceEpoch}';
    final newRemaining = remaining - amount;
    final newStatus = newRemaining <= 0.001 ? 'lunas' : 'belum_lunas';

    final txId = await db.insert('transactions', {
      'code': code,
      'total': amount,
      'payment_method': 'bayar_hutang',
      'cashier': cashier,
      'created_at': now.toIso8601String(),
    });

    await db.insert('transaction_items', {
      'transaction_id': txId,
      'product_id': 0,
      'product_name': 'Bayar Hutang - ${debt['customer_name']}',
      'price': amount,
      'qty': 1,
      'subtotal': amount,
    });

    await db.update(
      'debts',
      {
        'remaining': newRemaining < 0 ? 0 : newRemaining,
        'status': newStatus,
      },
      where: 'id = ?',
      whereArgs: [debt['id']],
    );

    if (!mounted) return;
    _load();

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Pembayaran Berhasil'),
        content: Text(
          'Jumlah: ${_fmt.format(amount)}\nKode: $code'
          '${newStatus == 'lunas' ? '\nHutang LUNAS' : '\nSisa: ${_fmt.format(newRemaining)}'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tidak Cetak'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(context);

              final prefs = await SharedPreferences.getInstance();
              final printerAddress = prefs.getString('printer_address');

              if (printerAddress == null) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Printer belum diatur di menu Advanced!')));
                return;
              }

              final db = await DatabaseHelper.instance.database;
              final settings = await db.query('settings', where: 'id = 1');

              final printItems = [
                {
                  'name': 'Bayar Hutang - ${debt['customer_name']}',
                  'price': amount,
                  'qty': 1,
                  'subtotal': amount,
                }
              ];

              if (!mounted) return;
              await PrinterHelper().printReceipt(
                storeName: settings.first['store_name']?.toString() ?? 'Toko',
                storeAddress: settings.first['store_address']?.toString() ?? '',
                cashierName: cashier,
                trxCode: code,
                date: DateFormat('dd/MM/yyyy HH:mm').format(now),
                items: printItems,
                total: amount,
                paymentMethod: method,
                deviceAddress: printerAddress,
                cashPaid: cashPaid,
                change: changeAmount,
                receiptFooter: settings.first['receipt_footer']?.toString(), // penambahan baru 
                showAddress: ((settings.first['print_address'] ?? 1) == 1), // penambahan baru
              );
            },
            child: const Text('Cetak Struk'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteDebt(Map<String, dynamic> debt) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus Data Penghutang?'),
        content: Text('Hapus data hutang "${debt['customer_name']}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (!mounted) return;

    final db = await DatabaseHelper.instance.database;
    await db.delete('debts', where: 'id = ?', whereArgs: [debt['id']]);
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
              'assets/bg_hutang.png', // Penambahan background 
              fit: BoxFit.cover,
            ),
          ),
          Column(
            children: [
              // Baris info limit hutang
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Row(
                  children: [
                    Icon(Icons.tune, size: 16, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _debtLimit != null
                            ? 'Limit hutang per orang: ${_fmt.format(_debtLimit!)}'
                            : 'Limit hutang: tanpa batas',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _debts.isEmpty
                    ? const Center(child: Text('Belum ada data penghutang.'))
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
                        itemCount: _debts.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final d = _debts[i];
                          final isLunas = d['status'] == 'lunas';
                          final remaining = (d['remaining'] as num).toDouble();
                          final created = DateTime.tryParse(d['created_at']?.toString() ?? '');
                          return Card(
                            color: isLunas ? Colors.green.shade50 : Colors.red.shade50,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          d['customer_name']?.toString() ?? '-',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: isLunas ? Colors.green : Colors.red,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          isLunas ? 'LUNAS' : 'BELUM LUNAS',
                                          style: const TextStyle(
                                              color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  if ((d['customer_address']?.toString() ?? '').isNotEmpty)
                                    Text('Alamat: ${d['customer_address']}'),
                                  if ((d['customer_phone']?.toString() ?? '').isNotEmpty)
                                    Text('Telepon: ${d['customer_phone']}'),
                                  if ((d['customer_note']?.toString() ?? '').isNotEmpty)
                                    Text('Catatan: ${d['customer_note']}'),
                                  if (created != null)
                                    Text('Tanggal: ${_dateFmt.format(created)}',
                                        style: const TextStyle(fontSize: 12)),
                                  const Divider(),
                                  Text('Total Belanja: ${_fmt.format(d['total_bill'])}',
                                      style: const TextStyle(fontSize: 12)),
                                  Text('Dibayar: ${_fmt.format(d['cash_paid'])}',
                                      style: const TextStyle(fontSize: 12)),
                                  Text(
                                    'Sisa Hutang: ${_fmt.format(remaining)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: isLunas ? Colors.green.shade700 : Colors.red.shade700,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      if (!isLunas)
                                        FilledButton.icon(
                                          onPressed: () => _payDebt(d),
                                          icon: const Icon(Icons.payments, size: 18),
                                          label: const Text('Bayar'),
                                        ),
                                      if (isLunas)
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                                          onPressed: () => _deleteDebt(d),
                                          tooltip: 'Hapus',
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _setDebtLimit,
        icon: const Icon(Icons.tune),
        label: const Text('Atur Limit'),
      ),
    );
  }
}
