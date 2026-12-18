import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../db/database_helper.dart';
import '../printer_helper.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../db/database_helper.dart';
import '../printer_helper.dart';

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});
  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  List<Map<String, dynamic>> _products = []; // penambahan kode 
  final Map<int, int> _cart = {};
  final List<Map<String, dynamic>> _manualItems = [];
  final _fmt = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  // akhir penambahan kode

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('products', orderBy: 'name');
    setState(() {
      _products = rows;
      _cart.removeWhere((id, _) => !rows.any((p) => p['id'] == id));
    });
  }

  double get _total {
    double t = 0;
    _cart.forEach((id, qty) {
      final p = _products.firstWhere((e) => e['id'] == id);
      t += (p['price'] as num).toDouble() * qty;
    });
    for (final item in _manualItems) {
      t += (item['price'] as num).toDouble();
    }
    return t;
  }

  int get _itemCount {
    int count = _cart.values.fold(0, (a, b) => a + b);
    count += _manualItems.length;
    return count;
  }

  void _add(Map<String, dynamic> p) {
    final current = _cart[p['id']] ?? 0;
    if (current >= (p['stock'] as int)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stok habis')));
      return;
    }
    setState(() => _cart[p['id']] = current + 1);
  }

  void _remove(Map<String, dynamic> p) {
    final current = _cart[p['id']] ?? 0;
    if (current <= 1) {
      setState(() => _cart.remove(p['id']));
    } else {
      setState(() => _cart[p['id']] = current - 1);
    }
  }

  Future<void> _addManualItem() async {
    String itemType = 'dompet';
    String wallet = 'ShopeePay';
    final walletCustomCtrl = TextEditingController();
    final nominalCtrl = TextEditingController();
    final adminCtrl = TextEditingController();
    final tokenCtrl = TextEditingController();
    final phoneCtrl = TextEditingController(); // penambahan kode baru
    final descCtrl = TextEditingController(); // penambahan kode baru 

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Tambah Jasa'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Jenis Jasa:', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  // awal perbaikan dan penambahan 
                   Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Dompet Digital'),
                        selected: itemType == 'dompet',
                        onSelected: (_) => setDialogState(() => itemType = 'dompet'),
                      ),
                      ChoiceChip(
                        label: const Text('Token Listrik'),
                        selected: itemType == 'token',
                        onSelected: (_) => setDialogState(() => itemType = 'token'),
                      ),
                      ChoiceChip(
                        label: const Text('Pulsa HP'),
                        selected: itemType == 'pulsa',
                        onSelected: (_) => setDialogState(() => itemType = 'pulsa'),
                      ),
                      ChoiceChip(
                        label: const Text('Jasa Perbaikan'),
                        selected: itemType == 'perbaikan',
                        onSelected: (_) => setDialogState(() => itemType = 'perbaikan'),
                      ),
                    ],
                  ),
                  // perbaikan dan penambahan berkhir di sini 

                  const SizedBox(height: 12),
                  if (itemType == 'dompet') ...[
                    const Text('Pilih Dompet:', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      children: ['ShopeePay', 'DANA', 'Lainnya'].map((w) => ChoiceChip(
                        label: Text(w),
                        selected: wallet == w,
                        onSelected: (_) => setDialogState(() => wallet = w),
                      )).toList(),
                    ),
                    if (wallet == 'Lainnya')
                      TextField(
                        controller: walletCustomCtrl,
                        decoration: const InputDecoration(labelText: 'Nama Dompet Digital'),
                      ),
                  ],
                  // perbaikan dan penambahan  di sini 
                  if (itemType == 'token')
                    TextField(
                      controller: tokenCtrl,
                      decoration: const InputDecoration(labelText: 'Nomor Token'),
                    ),
                  if (itemType == 'pulsa')
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Nomor HP'),
                    ),
                  if (itemType == 'perbaikan')
                    TextField(
                      controller: descCtrl,
                      decoration: const InputDecoration(labelText: 'Keterangan Perbaikan'),
                    ),
                    // perbaikan dan penambahan berakhir di sini 
                  TextField(
                    controller: nominalCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Nominal'),
                  ),
                  TextField(
                    controller: adminCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Biaya Admin (opsional)'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Tambah'),
              ),
            ],
          );
        },
      ),
    );

    if (ok != true) return;
    if (!mounted) return;

    final nominal = double.tryParse(nominalCtrl.text) ?? 0;
    final admin = double.tryParse(adminCtrl.text) ?? 0;

    if (nominal <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nominal harus diisi lebih dari 0')));
      return;
    }

    // awal perbaikan dan penambahan di sini
    String cleanName = '';
    String tokenStr = '';
    if (itemType == 'dompet') {
      final walletName = wallet == 'Lainnya' ? walletCustomCtrl.text.trim() : wallet;
      if (walletName.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nama dompet digital harus diisi')));
        return;
      }
      cleanName = 'Top Up $walletName';
    } else if (itemType == 'token') {
      tokenStr = tokenCtrl.text.trim();
      if (tokenStr.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nomor token harus diisi')));
        return;
      }
      cleanName = 'Token Listrik';
    } else if (itemType == 'pulsa') {
      tokenStr = phoneCtrl.text.trim();
      if (tokenStr.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nomor HP harus diisi')));
        return;
      }
      cleanName = 'Top Up Pulsa';
    } else if (itemType == 'perbaikan') {
      tokenStr = descCtrl.text.trim();
      if (tokenStr.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Keterangan perbaikan harus diisi')));
        return;
      }
      cleanName = 'Jasa Perbaikan';
    }
    // perbaikan dan penambahan berakhir di sini

    setState(() {
      _manualItems.add({
        'name': cleanName,
        'token': tokenStr,
        'price': nominal + admin,
        'nominal': nominal,
        'admin': admin,
        'type': itemType,
        'qty': 1,
      });
    });
  }

  void _removeManual(int index) {
    setState(() => _manualItems.removeAt(index));
  }

    Future<void> _checkout() async {
    if (_cart.isEmpty && _manualItems.isEmpty) return;

    final method = await showDialog<String>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('Metode Pembayaran'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'tunai'),
            child: const ListTile(leading: Icon(Icons.payments), title: Text('Tunai')),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'qris'),
            child: const ListTile(leading: Icon(Icons.qr_code), title: Text('QRIS / Non-Tunai')),
          ),
        ],
      ),
    );
    if (method == null) return;
    if (!mounted) return;

    // Dialog input uang tunai & hitung kembalian otomatis
    double? cashPaid;
    double? changeAmount;
    // Penambahan baru di sini 
     bool isDebt = false;  
    String debtCustomerName = '';
    String debtCustomerAddress = '';
    String debtCustomerPhone = '';
    String debtCustomerNote = '';

    // sampai sini 

    if (method == 'tunai') {
      final cashCtrl = TextEditingController();
      final cashResult = await showDialog<String>(
        context: context,
        builder: (_) => StatefulBuilder(
          builder: (context, setDialogState) {
            final cash = double.tryParse(cashCtrl.text.trim()) ?? 0;
            final isEnough = cashCtrl.text.trim().isNotEmpty && cash >= _total;
            return AlertDialog(
              title: const Text('Pembayaran Tunai'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Total: ${_fmt.format(_total)}'),
                  TextField(
                    controller: cashCtrl,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    decoration: const InputDecoration(labelText: 'Uang Diterima'),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 12),
                  if (cashCtrl.text.trim().isNotEmpty)
                    if (cash < _total)
                      Text('Uang kurang: ${_fmt.format(_total - cash)}',
                        style: const TextStyle(color: Colors.red))
                    else
                      Text('Kembalian: ${_fmt.format(cash - _total)}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, null),
                  child: const Text('Batal'),
                ),
                if (!isEnough)
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context, 'hutang'),
                    child: const Text('Bayar dengan Hutang'),
                  ),
                FilledButton(
                  onPressed: isEnough ? () => Navigator.pop(context, 'bayar') : null,
                  child: const Text('Bayar'),
                ),
              ],
            );
          },
        ),
      );
      if (cashResult == null) return;
      if (!mounted) return;

      if (cashResult == 'hutang') {
        isDebt = true;
        cashPaid = double.tryParse(cashCtrl.text.trim()) ?? 0;
        changeAmount = 0;

        // penambahan ke 2 di sini 
         final namaCtrl = TextEditingController();
        final alamatCtrl = TextEditingController();
        final phoneCtrl = TextEditingController();
        final noteCtrl = TextEditingController();
        // sampai di sini 

        // Ambil limit hutang & daftar hutang yang belum lunas
        final debtPrefs = await SharedPreferences.getInstance();
        final double? debtLimit = debtPrefs.getDouble('debt_limit');
        final debtDb = await DatabaseHelper.instance.database;
        final activeDebts = await debtDb.query(
          'debts',
          where: 'status = ?',
          whereArgs: ['belum_lunas'],
        );

        if (!mounted) return;
        final debtOk = await showDialog<bool>(
          context: context,
          builder: (_) => StatefulBuilder(
            builder: (context, setDialogState) {
              final cleanName = namaCtrl.text.trim();
              final cleanAddr = alamatCtrl.text.trim();
              final cleanPhone = phoneCtrl.text.trim();
              final validName = cleanName.isNotEmpty;

              // Hitung total sisa hutang orang yang sama (Nama + Alamat + Telepon)
              double existingDebt = 0;
              for (final d in activeDebts) {
                if ((d['customer_name']?.toString().trim() ?? '') == cleanName &&
                    (d['customer_address']?.toString().trim() ?? '') == cleanAddr &&
                    (d['customer_phone']?.toString().trim() ?? '') == cleanPhone) {
                  existingDebt += (d['remaining'] as num).toDouble();
                }
              }

              final double newDebt = _total - (cashPaid ?? 0);
              final bool hasLimit = debtLimit != null && debtLimit > 0;
              final double totalAfter = existingDebt + newDebt;
              final bool isOverLimit = hasLimit && totalAfter > debtLimit;

              return AlertDialog(
                title: const Text('Data Penghutang'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Sisa Hutang Baru: ${_fmt.format(newDebt)}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                      if (hasLimit && existingDebt > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Hutang berjalan: ${_fmt.format(existingDebt)}',
                            style: const TextStyle(fontSize: 12, color: Colors.orange),
                          ),
                        ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: namaCtrl,
                        decoration: const InputDecoration(labelText: 'Nama Penghutang'),
                        onChanged: (_) => setDialogState(() {}),
                      ),
                      TextField(
                        controller: alamatCtrl,
                        decoration: const InputDecoration(labelText: 'Alamat'),
                        onChanged: (_) => setDialogState(() {}),
                      ),

                      // Penambahan baru ke 3 di sini 
                       TextField(
                        controller: phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: 'Nomor Telepon'),
                        onChanged: (_) => setDialogState(() {}),
                      ),
                      TextField(
                        controller: noteCtrl,
                        decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
                      ),
                      // sampai di sini 
                      if (isOverLimit)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            'Melebihi limit hutang!\nTotal menjadi ${_fmt.format(totalAfter)} (Limit: ${_fmt.format(debtLimit)})',
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Batal'),
                  ),
                  FilledButton(
                    onPressed: (validName && !isOverLimit)
                        ? () => Navigator.pop(context, true)
                        : null,
                    child: const Text('Simpan'),
                  ),
                ],
              );
            },
          ),
        );
        // penambahan ke 4 di sini 
        if (debtOk != true) return;
        if (!mounted) return;
        debtCustomerName = namaCtrl.text.trim();
        debtCustomerAddress = alamatCtrl.text.trim();
        debtCustomerPhone = phoneCtrl.text.trim();
        debtCustomerNote = noteCtrl.text.trim();

        // sampai di sini 
            } else {
        cashPaid = double.tryParse(cashCtrl.text.trim()) ?? 0;
        changeAmount = cashPaid - _total;
      }
    }

    if (method == 'qris') {
      final db = await DatabaseHelper.instance.database;
      final settings = await db.query('settings', where: 'id = 1');
      final qrisPath = settings.isNotEmpty ? (settings.first['qris_path']?.toString() ?? '') : '';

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
    final code = 'TRX${now.millisecondsSinceEpoch}';

    final Map<int, int> currentCart = Map.from(_cart);
    final List<Map<String, dynamic>> currentManual = List<Map<String, dynamic>>.from(_manualItems);
    final double currentTotal = _total;

    // Jika hutang, metode transaksi dicatat sebagai 'hutang'
    final String finalMethod = isDebt ? 'hutang' : method;

    final txId = await db.insert('transactions', {
      'code': code,
      'total': currentTotal,
      'payment_method': finalMethod,
      'cashier': cashier,
      'created_at': now.toIso8601String(),
    });

    for (final entry in currentCart.entries) {
      final p = _products.firstWhere((e) => e['id'] == entry.key);
      await db.insert('transaction_items', {
        'transaction_id': txId,
        'product_id': p['id'],
        'product_name': p['name'],
        'price': p['price'],
        'qty': entry.value,
        'subtotal': (p['price'] as num) * entry.value,
      });
      if (p['type'] == 'barang') {
        await db.rawUpdate('UPDATE products SET stock = stock - ? WHERE id = ?',
          [entry.value, p['id']]);
      }
    }

    // Gunakan product_id: 0 agar tidak error NOT NULL constraint
    for (final item in currentManual) {
      await db.insert('transaction_items', {
        'transaction_id': txId,
        'product_id': 0,
        'product_name': item['name'],
        'price': item['price'],
        'qty': 1,
        'subtotal': item['price'],
      });
    }

    // Simpan data hutang ke tabel debts
    if (isDebt) {
      final double paid = cashPaid ?? 0;
      final double debt = currentTotal - paid;
      // penamhan baru di sini 
        await db.insert('debts', {
        'transaction_id': txId,
        'customer_name': debtCustomerName,
        'customer_address': debtCustomerAddress,
        'customer_phone': debtCustomerPhone,
        'customer_note': debtCustomerNote,
        'total_bill': currentTotal,
        'cash_paid': paid,
        'debt_amount': debt,
        'remaining': debt,
        'status': 'belum_lunas',
        'created_at': now.toIso8601String(),
      });
      // sampai di sini 
    }

    setState(() {
      _cart.clear();
      _manualItems.clear();
    });
    await _load();
    if (!mounted) return;

    // Dialog Cetak Struk
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Transaksi Berhasil'),
        content: Text(
          'Total: ${_fmt.format(currentTotal)}\nKode: $code'
          '${isDebt ? '\nHutang: ${_fmt.format(currentTotal - (cashPaid ?? 0))}\nNama: $debtCustomerName' : ''}',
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

              List<Map<String, dynamic>> printItems = [];
              for (final entry in currentCart.entries) {
                final p = _products.firstWhere((e) => e['id'] == entry.key);
                printItems.add({
                  'name': p['name'],
                  'price': p['price'],
                  'qty': entry.value,
                  'subtotal': (p['price'] as num) * entry.value,
                });
              }

              // awal penambahan 
              // Format cetak struk untuk jasa (Token, Top Up, Pulsa, Perbaikan)
              for (final item in currentManual) {
                String printName = item['name'];

                if (item['type'] == 'token' || item['type'] == 'pulsa') {
                  printName += '\nNo: ${item['token']}';
                } else if (item['type'] == 'perbaikan') {
                  printName += '\nKet: ${item['token']}';
                }

                printName += '\nNom: ${_fmt.format(item['nominal'])}';

                if ((item['admin'] as double) > 0) {
                  printName += '\nAdm: ${_fmt.format(item['admin'])}';
                }

                printItems.add({
                  'name': printName,
                  'price': item['price'],
                  'qty': 1,
                  'subtotal': item['price'],
                });
              }
              // akhir penambahan

              if (!mounted) return;
              await PrinterHelper().printReceipt(
                storeName: settings.first['store_name']?.toString() ?? 'Toko',
                storeAddress: settings.first['store_address']?.toString() ?? '',
                cashierName: cashier,
                trxCode: code,
                date: DateFormat('dd/MM/yyyy HH:mm').format(now),
                items: printItems,
                total: currentTotal,
                paymentMethod: finalMethod,
                deviceAddress: printerAddress,
                cashPaid: cashPaid,
                change: changeAmount,
              );
            },
            child: const Text('Cetak Struk'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final background = Stack(
      children: [
        Positioned.fill(
          child: Image.asset('assets/bg_transaksi.png', fit: BoxFit.cover),
        ),
        Positioned.fill(
          child: ColoredBox(color: Colors.white.withValues(alpha: 0)),
        ),
      ],
    );

    final listChildren = <Widget>[];
    // penambahan kode baru ke 2 
        // Filter produk berdasarkan kata kunci pencarian
    final filteredProducts = _searchQuery.trim().isEmpty
        ? _products
        : _products.where((p) {
            final name = (p['name'] ?? '').toString().toLowerCase();
            return name.contains(_searchQuery.trim().toLowerCase());
          }).toList();
          // akhir penambahan kode baru ke 2

      
      for (int i = 0; i < _manualItems.length; i++) {
      final item = _manualItems[i];

      String uiName = item['name'];
      if (item['type'] == 'token' || item['type'] == 'pulsa' || item['type'] == 'perbaikan') {
        uiName = '${item['name']} [${item['token']}]';
      }
      if ((item['admin'] as double) > 0) {
        uiName = '$uiName (+admin ${_fmt.format(item['admin'])})';
      }

      listChildren.add(
        Card(
          color: Colors.amber.shade50,
          child: ListTile(
            leading: Icon(
              item['type'] == 'token'
                  ? Icons.bolt
                  : item['type'] == 'pulsa'
                      ? Icons.phone_android
                      : item['type'] == 'perbaikan'
                          ? Icons.build
                          : Icons.account_balance_wallet,
              color: Colors.orange.shade700,
            ),
            title: Text(uiName),
            subtitle: Text(_fmt.format(item['price'])),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _removeManual(i),
            ),
          ),
        ),
      );
      listChildren.add(const SizedBox(height: 8));
    }
    // penambahan kode ke 3
        if (_products.isEmpty) {
      if (_manualItems.isEmpty) {
        listChildren.add(const Padding(
          padding: EdgeInsets.all(32),
          child: Center(
            child: Text('Belum ada produk. Tambahkan dulu di tab Produk, '
                'atau gunakan tombol Jasa / Top Up di bawah.'),
          ),
        ));
      }
    } else if (filteredProducts.isEmpty) {
      listChildren.add(const Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: Text('Produk tidak ditemukan.'),
        ),
      ));
    } else {
      for (final p in filteredProducts) {  
        // akhir penambahan kode ke 3

        final qty = _cart[p['id']] ?? 0;
        final outOfStock = p['type'] == 'barang' && (p['stock'] as int) <= 0;
        listChildren.add(
          Card(
            child: ListTile(
              title: Text(p['name']),
              subtitle: Text(
                  '${_fmt.format(p['price'])} • ${p['type'] == 'barang' ? 'Stok: ${p['stock']}' : 'Jasa'}'),
              trailing: qty == 0
                ? FilledButton.tonal(
                    onPressed: outOfStock ? null : () => _add(p),
                    child: const Icon(Icons.add),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () => _remove(p)),
                      Text('$qty', style: const TextStyle(fontWeight: FontWeight.bold)),
                      IconButton(icon: const Icon(Icons.add_circle_outline),
                        onPressed: outOfStock ? null : () => _add(p)),
                    ],
                  ),
            ),
          ),
        );
        listChildren.add(const SizedBox(height: 8));
      }
    }

    return Stack(
      children: [
        Positioned.fill(child: background),
        // awal penambahan kode ke 4
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: 'Cari produk...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.85),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: listChildren,
              ),
            ),
            // akhir penambahan kode ke 4
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _addManualItem,
                      icon: const Icon(Icons.add_card),
                      label: const Text('Jasa / Top Up'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Total', style: TextStyle(fontSize: 12)),
                            Text(_fmt.format(_total),
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: (_cart.isEmpty && _manualItems.isEmpty) ? null : _checkout,
                        icon: const Icon(Icons.point_of_sale),
                        label: Text('Bayar ($_itemCount)'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
class PosScreen extends StatefulWidget {
  const PosScreen({super.key});
  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  List<Map<String, dynamic>> _products = []; // penambahan kode 
  final Map<int, int> _cart = {};
  final List<Map<String, dynamic>> _manualItems = [];
  final _fmt = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  // akhir penambahan kode

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('products', orderBy: 'name');
    setState(() {
      _products = rows;
      _cart.removeWhere((id, _) => !rows.any((p) => p['id'] == id));
    });
  }

  double get _total {
    double t = 0;
    _cart.forEach((id, qty) {
      final p = _products.firstWhere((e) => e['id'] == id);
      t += (p['price'] as num).toDouble() * qty;
    });
    for (final item in _manualItems) {
      t += (item['price'] as num).toDouble();
    }
    return t;
  }

  int get _itemCount {
    int count = _cart.values.fold(0, (a, b) => a + b);
    count += _manualItems.length;
    return count;
  }

  void _add(Map<String, dynamic> p) {
    final current = _cart[p['id']] ?? 0;
    if (current >= (p['stock'] as int)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stok habis')));
      return;
    }
    setState(() => _cart[p['id']] = current + 1);
  }

  void _remove(Map<String, dynamic> p) {
    final current = _cart[p['id']] ?? 0;
    if (current <= 1) {
      setState(() => _cart.remove(p['id']));
    } else {
      setState(() => _cart[p['id']] = current - 1);
    }
  }

  Future<void> _addManualItem() async {
    String itemType = 'dompet';
    String wallet = 'ShopeePay';
    final walletCustomCtrl = TextEditingController();
    final nominalCtrl = TextEditingController();
    final adminCtrl = TextEditingController();
    final tokenCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Tambah Jasa'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Jenis Jasa:', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Dompet Digital'),
                        selected: itemType == 'dompet',
                        onSelected: (_) => setDialogState(() => itemType = 'dompet'),
                      ),
                      ChoiceChip(
                        label: const Text('Token Listrik'),
                        selected: itemType == 'token',
                        onSelected: (_) => setDialogState(() => itemType = 'token'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (itemType == 'dompet') ...[
                    const Text('Pilih Dompet:', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      children: ['ShopeePay', 'DANA', 'Lainnya'].map((w) => ChoiceChip(
                        label: Text(w),
                        selected: wallet == w,
                        onSelected: (_) => setDialogState(() => wallet = w),
                      )).toList(),
                    ),
                    if (wallet == 'Lainnya')
                      TextField(
                        controller: walletCustomCtrl,
                        decoration: const InputDecoration(labelText: 'Nama Dompet Digital'),
                      ),
                  ],
                  if (itemType == 'token')
                    TextField(
                      controller: tokenCtrl,
                      decoration: const InputDecoration(labelText: 'Nomor Token'),
                    ),
                  TextField(
                    controller: nominalCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Nominal'),
                  ),
                  TextField(
                    controller: adminCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Biaya Admin (opsional)'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Tambah'),
              ),
            ],
          );
        },
      ),
    );

    if (ok != true) return;
    if (!mounted) return;

    final nominal = double.tryParse(nominalCtrl.text) ?? 0;
    final admin = double.tryParse(adminCtrl.text) ?? 0;

    if (nominal <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nominal harus diisi lebih dari 0')));
      return;
    }

    String cleanName;
    String tokenStr = '';
    if (itemType == 'dompet') {
      final walletName = wallet == 'Lainnya' ? walletCustomCtrl.text.trim() : wallet;
      if (walletName.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nama dompet digital harus diisi')));
        return;
      }
      cleanName = 'Top Up $walletName';
    } else {
      tokenStr = tokenCtrl.text.trim();
      if (tokenStr.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nomor token harus diisi')));
        return;
      }
      cleanName = 'Token Listrik';
    }

    setState(() {
      _manualItems.add({
        'name': cleanName,
        'token': tokenStr,
        'price': nominal + admin,
        'nominal': nominal,
        'admin': admin,
        'type': itemType,
        'qty': 1,
      });
    });
  }

  void _removeManual(int index) {
    setState(() => _manualItems.removeAt(index));
  }

    Future<void> _checkout() async {
    if (_cart.isEmpty && _manualItems.isEmpty) return;

    final method = await showDialog<String>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('Metode Pembayaran'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'tunai'),
            child: const ListTile(leading: Icon(Icons.payments), title: Text('Tunai')),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'qris'),
            child: const ListTile(leading: Icon(Icons.qr_code), title: Text('QRIS / Non-Tunai')),
          ),
        ],
      ),
    );
    if (method == null) return;
    if (!mounted) return;

    // Dialog input uang tunai & hitung kembalian otomatis
    double? cashPaid;
    double? changeAmount;
    // Penambahan baru di sini 
     bool isDebt = false;  
    String debtCustomerName = '';
    String debtCustomerAddress = '';
    String debtCustomerPhone = '';
    String debtCustomerNote = '';

    // sampai sini 

    if (method == 'tunai') {
      final cashCtrl = TextEditingController();
      final cashResult = await showDialog<String>(
        context: context,
        builder: (_) => StatefulBuilder(
          builder: (context, setDialogState) {
            final cash = double.tryParse(cashCtrl.text.trim()) ?? 0;
            final isEnough = cashCtrl.text.trim().isNotEmpty && cash >= _total;
            return AlertDialog(
              title: const Text('Pembayaran Tunai'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Total: ${_fmt.format(_total)}'),
                  TextField(
                    controller: cashCtrl,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    decoration: const InputDecoration(labelText: 'Uang Diterima'),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 12),
                  if (cashCtrl.text.trim().isNotEmpty)
                    if (cash < _total)
                      Text('Uang kurang: ${_fmt.format(_total - cash)}',
                        style: const TextStyle(color: Colors.red))
                    else
                      Text('Kembalian: ${_fmt.format(cash - _total)}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, null),
                  child: const Text('Batal'),
                ),
                if (!isEnough)
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context, 'hutang'),
                    child: const Text('Bayar dengan Hutang'),
                  ),
                FilledButton(
                  onPressed: isEnough ? () => Navigator.pop(context, 'bayar') : null,
                  child: const Text('Bayar'),
                ),
              ],
            );
          },
        ),
      );
      if (cashResult == null) return;
      if (!mounted) return;

      if (cashResult == 'hutang') {
        isDebt = true;
        cashPaid = double.tryParse(cashCtrl.text.trim()) ?? 0;
        changeAmount = 0;

        // penambahan ke 2 di sini 
         final namaCtrl = TextEditingController();
        final alamatCtrl = TextEditingController();
        final phoneCtrl = TextEditingController();
        final noteCtrl = TextEditingController();
        // sampai di sini 

        // Ambil limit hutang & daftar hutang yang belum lunas
        final debtPrefs = await SharedPreferences.getInstance();
        final double? debtLimit = debtPrefs.getDouble('debt_limit');
        final debtDb = await DatabaseHelper.instance.database;
        final activeDebts = await debtDb.query(
          'debts',
          where: 'status = ?',
          whereArgs: ['belum_lunas'],
        );

        if (!mounted) return;
        final debtOk = await showDialog<bool>(
          context: context,
          builder: (_) => StatefulBuilder(
            builder: (context, setDialogState) {
              final cleanName = namaCtrl.text.trim();
              final cleanAddr = alamatCtrl.text.trim();
              final cleanPhone = phoneCtrl.text.trim();
              final validName = cleanName.isNotEmpty;

              // Hitung total sisa hutang orang yang sama (Nama + Alamat + Telepon)
              double existingDebt = 0;
              for (final d in activeDebts) {
                if ((d['customer_name']?.toString().trim() ?? '') == cleanName &&
                    (d['customer_address']?.toString().trim() ?? '') == cleanAddr &&
                    (d['customer_phone']?.toString().trim() ?? '') == cleanPhone) {
                  existingDebt += (d['remaining'] as num).toDouble();
                }
              }

              final double newDebt = _total - (cashPaid ?? 0);
              final bool hasLimit = debtLimit != null && debtLimit > 0;
              final double totalAfter = existingDebt + newDebt;
              final bool isOverLimit = hasLimit && totalAfter > debtLimit;

              return AlertDialog(
                title: const Text('Data Penghutang'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Sisa Hutang Baru: ${_fmt.format(newDebt)}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                      if (hasLimit && existingDebt > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Hutang berjalan: ${_fmt.format(existingDebt)}',
                            style: const TextStyle(fontSize: 12, color: Colors.orange),
                          ),
                        ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: namaCtrl,
                        decoration: const InputDecoration(labelText: 'Nama Penghutang'),
                        onChanged: (_) => setDialogState(() {}),
                      ),
                      TextField(
                        controller: alamatCtrl,
                        decoration: const InputDecoration(labelText: 'Alamat'),
                        onChanged: (_) => setDialogState(() {}),
                      ),

                      // Penambahan baru ke 3 di sini 
                       TextField(
                        controller: phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: 'Nomor Telepon'),
                        onChanged: (_) => setDialogState(() {}),
                      ),
                      TextField(
                        controller: noteCtrl,
                        decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
                      ),
                      // sampai di sini 
                      if (isOverLimit)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            'Melebihi limit hutang!\nTotal menjadi ${_fmt.format(totalAfter)} (Limit: ${_fmt.format(debtLimit)})',
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Batal'),
                  ),
                  FilledButton(
                    onPressed: (validName && !isOverLimit)
                        ? () => Navigator.pop(context, true)
                        : null,
                    child: const Text('Simpan'),
                  ),
                ],
              );
            },
          ),
        );
        // penambahan ke 4 di sini 
        if (debtOk != true) return;
        if (!mounted) return;
        debtCustomerName = namaCtrl.text.trim();
        debtCustomerAddress = alamatCtrl.text.trim();
        debtCustomerPhone = phoneCtrl.text.trim();
        debtCustomerNote = noteCtrl.text.trim();

        // sampai di sini 
            } else {
        cashPaid = double.tryParse(cashCtrl.text.trim()) ?? 0;
        changeAmount = cashPaid - _total;
      }
    }

    if (method == 'qris') {
      final db = await DatabaseHelper.instance.database;
      final settings = await db.query('settings', where: 'id = 1');
      final qrisPath = settings.isNotEmpty ? (settings.first['qris_path']?.toString() ?? '') : '';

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
    final code = 'TRX${now.millisecondsSinceEpoch}';

    final Map<int, int> currentCart = Map.from(_cart);
    final List<Map<String, dynamic>> currentManual = List<Map<String, dynamic>>.from(_manualItems);
    final double currentTotal = _total;

    // Jika hutang, metode transaksi dicatat sebagai 'hutang'
    final String finalMethod = isDebt ? 'hutang' : method;

    final txId = await db.insert('transactions', {
      'code': code,
      'total': currentTotal,
      'payment_method': finalMethod,
      'cashier': cashier,
      'created_at': now.toIso8601String(),
    });

    for (final entry in currentCart.entries) {
      final p = _products.firstWhere((e) => e['id'] == entry.key);
      await db.insert('transaction_items', {
        'transaction_id': txId,
        'product_id': p['id'],
        'product_name': p['name'],
        'price': p['price'],
        'qty': entry.value,
        'subtotal': (p['price'] as num) * entry.value,
      });
      if (p['type'] == 'barang') {
        await db.rawUpdate('UPDATE products SET stock = stock - ? WHERE id = ?',
          [entry.value, p['id']]);
      }
    }

    // Gunakan product_id: 0 agar tidak error NOT NULL constraint
    for (final item in currentManual) {
      await db.insert('transaction_items', {
        'transaction_id': txId,
        'product_id': 0,
        'product_name': item['name'],
        'price': item['price'],
        'qty': 1,
        'subtotal': item['price'],
      });
    }

    // Simpan data hutang ke tabel debts
    if (isDebt) {
      final double paid = cashPaid ?? 0;
      final double debt = currentTotal - paid;
      // penamhan baru di sini 
        await db.insert('debts', {
        'transaction_id': txId,
        'customer_name': debtCustomerName,
        'customer_address': debtCustomerAddress,
        'customer_phone': debtCustomerPhone,
        'customer_note': debtCustomerNote,
        'total_bill': currentTotal,
        'cash_paid': paid,
        'debt_amount': debt,
        'remaining': debt,
        'status': 'belum_lunas',
        'created_at': now.toIso8601String(),
      });
      // sampai di sini 
    }

    setState(() {
      _cart.clear();
      _manualItems.clear();
    });
    await _load();
    if (!mounted) return;

    // Dialog Cetak Struk
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Transaksi Berhasil'),
        content: Text(
          'Total: ${_fmt.format(currentTotal)}\nKode: $code'
          '${isDebt ? '\nHutang: ${_fmt.format(currentTotal - (cashPaid ?? 0))}\nNama: $debtCustomerName' : ''}',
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

              List<Map<String, dynamic>> printItems = [];
              for (final entry in currentCart.entries) {
                final p = _products.firstWhere((e) => e['id'] == entry.key);
                printItems.add({
                  'name': p['name'],
                  'price': p['price'],
                  'qty': entry.value,
                  'subtotal': (p['price'] as num) * entry.value,
                });
              }

              // Format cetak struk untuk jasa (Token & Top Up)
              for (final item in currentManual) {
                String printName = item['name'];

                if (item['type'] == 'token') {
                  printName += '\nNo: ${item['token']}';
                }

                printName += '\nNom: ${_fmt.format(item['nominal'])}';

                if ((item['admin'] as double) > 0) {
                  printName += '\nAdm: ${_fmt.format(item['admin'])}';
                }

                printItems.add({
                  'name': printName,
                  'price': item['price'],
                  'qty': 1,
                  'subtotal': item['price'],
                });
              }

              if (!mounted) return;
              await PrinterHelper().printReceipt(
                storeName: settings.first['store_name']?.toString() ?? 'Toko',
                storeAddress: settings.first['store_address']?.toString() ?? '',
                cashierName: cashier,
                trxCode: code,
                date: DateFormat('dd/MM/yyyy HH:mm').format(now),
                items: printItems,
                total: currentTotal,
                paymentMethod: finalMethod,
                deviceAddress: printerAddress,
                cashPaid: cashPaid,
                change: changeAmount,
              );
            },
            child: const Text('Cetak Struk'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final background = Stack(
      children: [
        Positioned.fill(
          child: Image.asset('assets/bg_transaksi.png', fit: BoxFit.cover),
        ),
        Positioned.fill(
          child: ColoredBox(color: Colors.white.withValues(alpha: 0)),
        ),
      ],
    );

    final listChildren = <Widget>[];
    // penambahan kode baru ke 2 
        // Filter produk berdasarkan kata kunci pencarian
    final filteredProducts = _searchQuery.trim().isEmpty
        ? _products
        : _products.where((p) {
            final name = (p['name'] ?? '').toString().toLowerCase();
            return name.contains(_searchQuery.trim().toLowerCase());
          }).toList();
          // akhir penambahan kode baru ke 2

    for (int i = 0; i < _manualItems.length; i++) {
      final item = _manualItems[i];

      String uiName = item['name'];
      if (item['type'] == 'token') {
        uiName = '${item['name']} [${item['token']}]';
      }
      if ((item['admin'] as double) > 0) {
        uiName = '$uiName (+admin ${_fmt.format(item['admin'])})';
      }

      listChildren.add(
        Card(
          color: Colors.amber.shade50,
          child: ListTile(
            leading: Icon(
              item['type'] == 'token' ? Icons.bolt : Icons.account_balance_wallet,
              color: Colors.orange.shade700,
            ),
            title: Text(uiName),
            subtitle: Text(_fmt.format(item['price'])),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _removeManual(i),
            ),
          ),
        ),
      );
      listChildren.add(const SizedBox(height: 8));
    }
    // penambahan kode ke 3
        if (_products.isEmpty) {
      if (_manualItems.isEmpty) {
        listChildren.add(const Padding(
          padding: EdgeInsets.all(32),
          child: Center(
            child: Text('Belum ada produk. Tambahkan dulu di tab Produk, '
                'atau gunakan tombol Jasa / Top Up di bawah.'),
          ),
        ));
      }
    } else if (filteredProducts.isEmpty) {
      listChildren.add(const Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: Text('Produk tidak ditemukan.'),
        ),
      ));
    } else {
      for (final p in filteredProducts) {  
        // akhir penambahan kode ke 3

        final qty = _cart[p['id']] ?? 0;
        final outOfStock = p['type'] == 'barang' && (p['stock'] as int) <= 0;
        listChildren.add(
          Card(
            child: ListTile(
              title: Text(p['name']),
              subtitle: Text(
                  '${_fmt.format(p['price'])} • ${p['type'] == 'barang' ? 'Stok: ${p['stock']}' : 'Jasa'}'),
              trailing: qty == 0
                ? FilledButton.tonal(
                    onPressed: outOfStock ? null : () => _add(p),
                    child: const Icon(Icons.add),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () => _remove(p)),
                      Text('$qty', style: const TextStyle(fontWeight: FontWeight.bold)),
                      IconButton(icon: const Icon(Icons.add_circle_outline),
                        onPressed: outOfStock ? null : () => _add(p)),
                    ],
                  ),
            ),
          ),
        );
        listChildren.add(const SizedBox(height: 8));
      }
    }

    return Stack(
      children: [
        Positioned.fill(child: background),
        // awal penambahan kode ke 4
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: 'Cari produk...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.85),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: listChildren,
              ),
            ),
            // akhir penambahan kode ke 4
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _addManualItem,
                      icon: const Icon(Icons.add_card),
                      label: const Text('Jasa / Top Up'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Total', style: TextStyle(fontSize: 12)),
                            Text(_fmt.format(_total),
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: (_cart.isEmpty && _manualItems.isEmpty) ? null : _checkout,
                        icon: const Icon(Icons.point_of_sale),
                        label: Text('Bayar ($_itemCount)'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
