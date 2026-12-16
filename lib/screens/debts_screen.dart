import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../db/database_helper.dart';

class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key});
  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  List<Map<String, dynamic>> _debts = [];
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
    setState(() => _debts = rows);
  }

  Future<void> _payDebt(Map<String, dynamic> debt) async {
    final remaining = (debt['remaining'] as num).toDouble();
    final amountCtrl = TextEditingController(text: remaining.toStringAsFixed(0));

    final ok = await showDialog<bool>(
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
                    amount <= 0 ? 'Jumlah harus lebih dari 0' : 'Melebihi sisa hutang',
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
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
    if (ok != true) return;
    if (!mounted) return;

    final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
    final newRemaining = remaining - amount;
    final newStatus = newRemaining <= 0.001 ? 'lunas' : 'belum_lunas';

    final db = await DatabaseHelper.instance.database;
    final prefs = await SharedPreferences.getInstance();
    final cashier = prefs.getString('current_user') ?? 'admin';
    final now = DateTime.now();
    final code = 'HUTANG${now.millisecondsSinceEpoch}';

    // Catat pembayaran hutang sebagai transaksi baru di laporan harian
    await db.insert('transactions', {
      'code': code,
      'total': amount,
      'payment_method': 'bayar_hutang',
      'cashier': cashier,
      'created_at': now.toIso8601String(),
    });

    // Update sisa hutang & status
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(newStatus == 'lunas'
        ? 'Hutang ${debt['customer_name']} LUNAS'
        : 'Pembayaran dicatat. Sisa: ${_fmt.format(newRemaining)}')),
    );
    _load();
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
    if (_debts.isEmpty) {
      return const Center(child: Text('Belum ada data penghutang.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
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
    );
  }
}
