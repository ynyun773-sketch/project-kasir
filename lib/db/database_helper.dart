import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._();
  static Database? _db;
  DatabaseHelper._();

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<String> getDatabasePath() async {
    return join(await getDatabasesPath(), 'kasir.db');
  }

  Future<void> closeDatabase() async {
    if (_db != null) {
      await _db!.close();
      _db = null;
    }
  }

  Future<Database> _initDb() async {
    final path = join(await getDatabasesPath(), 'kasir.db');
    return openDatabase(
      path,
      version: 7, // Naikkan versi untuk pengaturan pajak & diskon
      onCreate: _onCreate,
      onUpgrade: (db, oldV, newV) async {
        if (oldV < 2) {
          await db.execute('''
            CREATE TABLE settings(
              id INTEGER PRIMARY KEY,
              store_name TEXT,
              store_address TEXT,
              cashier_name TEXT,
              qris_path TEXT
            )
          ''');
          await db.insert('settings', {
            'id': 1,
            'store_name': 'Nama Toko Anda',
            'store_address': 'Alamat Toko',
            'cashier_name': 'Admin',
            'qris_path': '',
          });
        }
        if (oldV < 3) {
          await db.execute('''
            CREATE TABLE debts(
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              transaction_id INTEGER,
              customer_name TEXT NOT NULL,
              customer_address TEXT,
              customer_phone TEXT,
              total_bill REAL NOT NULL,
              cash_paid REAL NOT NULL,
              debt_amount REAL NOT NULL,
              remaining REAL NOT NULL,
              status TEXT NOT NULL DEFAULT 'belum_lunas',
              created_at TEXT NOT NULL
            )
          ''');
        }
        if (oldV < 4) {
          await db.execute('ALTER TABLE debts ADD COLUMN customer_note TEXT');
        }
        if (oldV < 5) {
          await db.execute('ALTER TABLE products ADD COLUMN barcode TEXT');
        }
        if (oldV < 6) {
          await db.execute("ALTER TABLE settings ADD COLUMN receipt_footer TEXT DEFAULT ''");
          await db.execute('ALTER TABLE settings ADD COLUMN print_address INTEGER NOT NULL DEFAULT 1');
        }
        // TAMBAHAN: kolom pajak & diskon di tabel settings
        if (oldV < 7) {
          await db.execute('ALTER TABLE settings ADD COLUMN tax_enabled INTEGER NOT NULL DEFAULT 0');
          await db.execute('ALTER TABLE settings ADD COLUMN tax_percent REAL NOT NULL DEFAULT 0');
          await db.execute('ALTER TABLE settings ADD COLUMN discount_enabled INTEGER NOT NULL DEFAULT 0');
          await db.execute("ALTER TABLE settings ADD COLUMN discount_type TEXT NOT NULL DEFAULT 'percent'");
          await db.execute('ALTER TABLE settings ADD COLUMN discount_value REAL NOT NULL DEFAULT 0');
        }
      },
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT UNIQUE NOT NULL,
        password TEXT NOT NULL,
        role TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE products(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        price REAL NOT NULL,
        stock INTEGER NOT NULL,
        type TEXT NOT NULL DEFAULT 'barang',
        barcode TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE transactions(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        code TEXT NOT NULL,
        total REAL NOT NULL,
        payment_method TEXT NOT NULL,
        cashier TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE transaction_items(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        transaction_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        product_name TEXT NOT NULL,
        price REAL NOT NULL,
        qty INTEGER NOT NULL,
        subtotal REAL NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE settings(
        id INTEGER PRIMARY KEY,
        store_name TEXT,
        store_address TEXT,
        cashier_name TEXT,
        qris_path TEXT,
        receipt_footer TEXT DEFAULT '',
        print_address INTEGER NOT NULL DEFAULT 1,
        tax_enabled INTEGER NOT NULL DEFAULT 0,
        tax_percent REAL NOT NULL DEFAULT 0,
        discount_enabled INTEGER NOT NULL DEFAULT 0,
        discount_type TEXT NOT NULL DEFAULT 'percent',
        discount_value REAL NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE debts(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        transaction_id INTEGER,
        customer_name TEXT NOT NULL,
        customer_address TEXT,
        customer_phone TEXT,
        customer_note TEXT,
        total_bill REAL NOT NULL,
        cash_paid REAL NOT NULL,
        debt_amount REAL NOT NULL,
        remaining REAL NOT NULL,
        status TEXT NOT NULL DEFAULT 'belum_lunas',
        created_at TEXT NOT NULL
      )
    ''');
    await db.insert('users', {'username': 'admin', 'password': 'admin', 'role': 'admin'});
    await db.insert('settings', {
      'id': 1,
      'store_name': 'Nama Toko Anda',
      'store_address': 'Alamat Toko',
      'cashier_name': 'Admin',
      'qris_path': '',
      'receipt_footer': 'Terima Kasih Atas Kunjungan Anda',
      'print_address': 1,
      'tax_enabled': 0,
      'tax_percent': 0,
      'discount_enabled': 0,
      'discount_type': 'percent',
      'discount_value': 0,
    });
  }
}
