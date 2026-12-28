import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const MarketplaceApp());
}

class MarketplaceApp extends StatelessWidget {
  const MarketplaceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'อีคอมเมิร์ซหลายผู้ขาย',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
      ),
      home: const MainMarketplaceScreen(),
    );
  }
}

class Product {
  final String id;
  final String name;
  final String sellerName;
  final int price;
  final String imageUrl;

  const Product({
    required this.id,
    required this.name,
    required this.sellerName,
    required this.price,
    this.imageUrl = '',
  });
}

class CartItem {
  final Product product;
  int quantity;

  CartItem({required this.product, this.quantity = 1});
}

class MainMarketplaceScreen extends StatefulWidget {
  const MainMarketplaceScreen({super.key});

  @override
  State<MainMarketplaceScreen> createState() => _MainMarketplaceScreenState();
}

class _MainMarketplaceScreenState extends State<MainMarketplaceScreen> {
  int _currentIndex = 0;

  final List<Product> _products = [
    Product(id: '1', name: 'บอลไล่นก (แพ็ก 10)', sellerName: 'ร้านต้นหน', price: 180),
    Product(id: '2', name: 'ลูกไล่กระรอก', sellerName: 'ร้าน ส.วัฒนา', price: 120),
    Product(id: '3', name: 'ไข่ลูกก้อง', sellerName: 'ร้านป้านิด', price: 150),
  ];

  final List<CartItem> _cart = [];

  double? _lat;
  double? _lng;
  bool _loadingGps = false;
  String _gpsStatus = 'ยังไม่ได้ปักหมุด GPS';

  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _sellerController = TextEditingController();
  final TextEditingController _productNameController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _affiliateCodeController = TextEditingController();

  String _paymentMethod = 'เงินสด';

  void _addToCart(Product product) {
    setState(() {
      final existing = _cart.where((e) => e.product.id == product.id).toList();
      if (existing.isNotEmpty) {
        existing.first.quantity += 1;
      } else {
        _cart.add(CartItem(product: product));
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('เพิ่ม "${product.name}" ลงตะกร้าแล้ว')),
    );
  }

  Future<void> _fetchCurrentGps() async {
    setState(() {
      _loadingGps = true;
      _gpsStatus = 'กำลังดึงพิกัด GPS...';
    });

    try {
      setState(() {
        _loadingGps = false;
        _gpsStatus = 'GPS Failed';
      });
    } catch (e) {
      setState(() {
        _loadingGps = false;
        _gpsStatus = 'GPS Failed';
      });
    }
  }

  void _addSellerProduct() {
    final seller = _sellerController.text.trim();
    final name = _productNameController.text.trim();
    final price = int.tryParse(_priceController.text.trim());

    if (seller.isEmpty || name.isEmpty || price == null || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรอกชื่อร้าน ชื่อสินค้า และราคาให้ถูกต้อง')),
      );
      return;
    }

    setState(() {
      _products.insert(
        0,
        Product(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          name: name,
          sellerName: seller,
          price: price,
        ),
      );
      _sellerController.clear();
      _productNameController.clear();
      _priceController.clear();
      _currentIndex = 0;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('ลงขาย "$name" โดย $seller เรียบร้อย')),
    );
  }

  int get _totalPrice =>
      _cart.fold(0, (sum, item) => sum + (item.product.price * item.quantity));

  Future<void> _submitOrder() async {
    final gpsText = (_lat != null && _lng != null) ? '$_lat, $_lng' : _gpsStatus;
    final orderRef = FirebaseFirestore.instance.collection('orders').doc();

    await orderRef.set({
      'items': _cart
          .map((item) => {
                'name': item.product.name,
                'sellerName': item.product.sellerName,
                'price': item.product.price,
                'quantity': item.quantity,
              })
          .toList(),
      'totalPrice': _totalPrice,
      'paymentMethod': _paymentMethod,
      'address': _addressController.text.trim(),
      'gps': gpsText,
      'affiliateCode': _affiliateCodeController.text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });

    if (!mounted) return;
    setState(() {
      _cart.clear();
      _affiliateCodeController.clear();
    });
    Navigator.pop(context);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const OrderHistoryScreen()),
    );
  }

  @override
  void dispose() {
    _addressController.dispose();
    _sellerController.dispose();
    _productNameController.dispose();
    _priceController.dispose();
    _affiliateCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildCatalogTab(),
      _buildCartTab(),
      _buildSellerTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('อีคอมเมิร์ซหลายผู้ขาย'),
        actions: [
          IconButton(
            icon: const Icon(Icons.receipt_long),
            tooltip: 'ประวัติคำสั่งซื้อ',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const OrderHistoryScreen()),
              );
            },
          ),
        ],
      ),
      body: pages[_currentIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.storefront), label: 'สินค้า'),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _cart.isNotEmpty,
              label: Text('${_cart.length}'),
              child: const Icon(Icons.shopping_cart),
            ),
            label: 'ตะกร้า',
          ),
          const NavigationDestination(icon: Icon(Icons.add_business), label: 'เปิดร้าน'),
        ],
      ),
    );
  }

  Widget _buildCatalogTab() {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _products.length,
      itemBuilder: (context, index) {
        final p = _products[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('ผู้ขาย: ${p.sellerName}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('฿${p.price}', style: const TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => _addToCart(p),
                  child: const Text('ใส่ตะกร้า'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCartTab() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (_cart.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: Text('ยังไม่มีสินค้าในตะกร้า')),
          )
        else
          ..._cart.map(
            (item) => Card(
              child: ListTile(
                title: Text(item.product.name),
                subtitle: Text('ร้าน: ${item.product.sellerName} • ฿${item.product.price}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove),
                      onPressed: () {
                        setState(() {
                          if (item.quantity > 1) {
                            item.quantity -= 1;
                          } else {
                            _cart.remove(item);
                          }
                        });
                      },
                    ),
                    Text('${item.quantity}'),
                    IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: () => setState(() => item.quantity += 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ที่อยู่จัดส่ง & หมุด GPS', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: _addressController,
                  decoration: const InputDecoration(
                    labelText: 'รายละเอียดที่อยู่ / จุดสังเกต',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _affiliateCodeController,
                  decoration: const InputDecoration(
                    labelText: 'รหัสผู้แนะนำ / Affiliate (ถ้ามี)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _paymentMethod,
                  decoration: const InputDecoration(
                    labelText: 'วิธีชำระเงิน',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'เงินสด', child: Text('เงินสด')),
                    DropdownMenuItem(value: 'โอนเงิน / PromptPay', child: Text('โอนเงิน / PromptPay')),
                    DropdownMenuItem(value: 'เก็บเงินปลายทาง (COD)', child: Text('เก็บเงินปลายทาง (COD)')),
                  ],
                  onChanged: (v) => setState(() => _paymentMethod = v ?? 'เงินสด'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: Text(_gpsStatus)),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _loadingGps ? null : _fetchCurrentGps,
                      child: Text(_loadingGps ? 'กำลังดึง...' : 'ดึง GPS'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('ยอดรวม', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text('฿$_totalPrice', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _cart.isEmpty
              ? null
              : () {
                  final gpsText = (_lat != null && _lng != null) ? '$_lat, $_lng' : 'ไม่ได้ระบุพิกัด';
                  showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('ยืนยันคำสั่งซื้อ'),
                      content: Text(
                        'ยอดรวม: ฿$_totalPrice\n'
                        'ชำระเงิน: $_paymentMethod\n'
                        'ที่อยู่: ${_addressController.text.isEmpty ? "-" : _addressController.text}\n'
                        'พิกัด GPS: $gpsText',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('ยกเลิก'),
                        ),
                        FilledButton(
                          onPressed: _submitOrder,
                          child: const Text('ยืนยันและบันทึก'),
                        ),
                      ],
                    ),
                  );
                },
          child: const Text('สั่งซื้อสินค้า'),
        ),
      ],
    );
  }

  Widget _buildSellerTab() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text('ลงทะเบียนร้านค้า / เพิ่มสินค้าเข้าระบบ', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        TextField(
          controller: _sellerController,
          decoration: const InputDecoration(labelText: 'ชื่อร้านผู้ขาย', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _productNameController,
          decoration: const InputDecoration(labelText: 'ชื่อสินค้า', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _priceController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'ราคา (บาท)', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _addSellerProduct,
          icon: const Icon(Icons.upload),
          label: const Text('ลงขายในแอปทันที'),
        ),
      ],
    );
  }
}

class OrderHistoryScreen extends StatelessWidget {
  const OrderHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ประวัติคำสั่งซื้อ')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('orders')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('โหลดข้อมูลไม่สำเร็จ: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text('ยังไม่มีรายการคำสั่งซื้อ'));
          }
          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final rawItems = (data['items'] as List?) ?? [];
              final items = rawItems
                  .map((item) => '${item['name']} x${item['quantity']} (${item['price']} บาท)')
                  .join('\n');
              return Card(
                margin: const EdgeInsets.all(8),
                child: ListTile(
                  title: Text('ยอดรวม: ${data['totalPrice'] ?? 0} บาท • ${data['paymentMethod'] ?? '-'}'),
                  subtitle: Text(
                    'สินค้า:\n$items\n\nที่อยู่จัดส่ง: ${data['address'] ?? '-'}\nพิกัด: ${data['gps'] ?? '-'}',
                  ),
                  isThreeLine: true,
                ),
              );
            },
          );
        },
      ),
    );
  }
}
