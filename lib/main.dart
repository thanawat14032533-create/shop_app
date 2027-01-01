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
      title: 'Shop App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.orange,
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

  CartItem({
    required this.product,
    this.quantity = 1,
  });
}

class MainMarketplaceScreen extends StatefulWidget {
  const MainMarketplaceScreen({super.key});

  @override
  State<MainMarketplaceScreen> createState() => _MainMarketplaceScreenState();
}

class _MainMarketplaceScreenState extends State<MainMarketplaceScreen> {
  int _currentIndex = 0;
  final List<CartItem> _cart = [];

  final List<Product> _products = [
    const Product(
      id: '1',
      name: 'บอลไล่นก (แพ็คใหญ่)',
      sellerName: 'ร้านค้าหลัก',
      price: 150,
    ),
    const Product(
      id: '2',
      name: 'ธูปไล่นก (สูตรเข้มข้น)',
      sellerName: 'ร้านค้าหลัก',
      price: 80,
    ),
    const Product(
      id: '3',
      name: 'รองเท้าบูทกันน้ำ',
      sellerName: 'ร้านค้าหลัก',
      price: 199,
    ),
  ];

  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _sellerController = TextEditingController();
  final TextEditingController _productNameController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _affiliateCodeController = TextEditingController();

  String _paymentMethod = 'เงินสด';
  double? _lat;
  double? _lng;
  bool _loadingGps = false;
  String _gpsStatus = 'ยังไม่ได้ระบุพิกัด';

  int get _totalPrice =>
      _cart.fold(0, (sum, item) => sum + (item.product.price * item.quantity));

  void _addToCart(Product product) {
    setState(() {
      final index = _cart.indexWhere((e) => e.product.id == product.id);
      if (index >= 0) {
        _cart[index].quantity++;
      } else {
        _cart.add(CartItem(product: product));
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('เพิ่ม ${product.name} ลงตะกร้าแล้ว'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _addSellerProduct() {
    final name = _productNameController.text.trim();
    final seller = _sellerController.text.trim().isEmpty
        ? 'ร้านค้าทั่วไป'
        : _sellerController.text.trim();
    final price = int.tryParse(_priceController.text.trim()) ?? 0;

    if (name.isEmpty || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรุณากรอกชื่อสินค้าและราคาให้ถูกต้อง')),
      );
      return;
    }

    setState(() {
      _products.add(
        Product(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          name: name,
          sellerName: seller,
          price: price,
        ),
      );
      _productNameController.clear();
      _priceController.clear();
      _currentIndex = 0;
    });
  }

  Future<void> _submitOrder() async {
    final gpsText = (_lat != null && _lng != null)
        ? '$_lat, $_lng'
        : _gpsStatus;

    try {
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
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('บันทึกคำสั่งซื้อไม่สำเร็จ: $e')),
      );
    }
  }

  void _showConfirmDialog() {
    final gpsText = (_lat != null && _lng != null)
        ? '$_lat, $_lng'
        : _gpsStatus;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('ยืนยันคำสั่งซื้อ'),
        content: Text(
          'ยอดรวม: ฿$_totalPrice\n'
          'วิธีชำระ: $_paymentMethod\n'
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
            child: const Text('ยืนยันสั่งซื้อ'),
          ),
        ],
      ),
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

  Widget _buildProductListPage() {
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: _products.length,
      itemBuilder: (context, index) {
        final p = _products[index];
        return Card(
          child: ListTile(
            title: Text(p.name),
            subtitle: Text('ร้าน: ${p.sellerName}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '฿${p.price}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => _addToCart(p),
                  child: const Text('เพิ่ม'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCartPage() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Expanded(
            child: _cart.isEmpty
                ? const Center(child: Text('ตะกร้าสินค้ายังว่างอยู่'))
                : ListView.builder(
                    itemCount: _cart.length,
                    itemBuilder: (context, index) {
                      final item = _cart[index];
                      return Card(
                        child: ListTile(
                          title: Text(item.product.name),
                          subtitle: Text(
                            'ร้าน: ${item.product.sellerName} • ฿${item.product.price}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () {
                                  setState(() {
                                    if (item.quantity > 1) {
                                      item.quantity--;
                                    } else {
                                      _cart.removeAt(index);
                                    }
                                  });
                                },
                              ),
                              Text('${item.quantity}'),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () {
                                  setState(() {
                                    item.quantity++;
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _addressController,
            decoration: const InputDecoration(
              labelText: 'ที่อยู่จัดส่ง',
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
              DropdownMenuItem(
                value: 'โอนเงิน / PromptPay',
                child: Text('โอนเงิน / PromptPay'),
              ),
              DropdownMenuItem(
                value: 'เก็บเงินปลายทาง (COD)',
                child: Text('เก็บเงินปลายทาง (COD)'),
              ),
            ],
            onChanged: (v) => setState(() => _paymentMethod = v ?? 'เงินสด'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: Text('พิกัด: $_gpsStatus')),
              if (_loadingGps)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'ยอดรวมทั้งหมด',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Text(
                '฿$_totalPrice',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _cart.isEmpty ? null : _showConfirmDialog,
              child: const Text('สั่งซื้อสินค้า'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddProductPage() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          TextField(
            controller: _sellerController,
            decoration: const InputDecoration(
              labelText: 'ชื่อร้านค้า',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _productNameController,
            decoration: const InputDecoration(
              labelText: 'ชื่อสินค้า',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _priceController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'ราคา (บาท)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _addSellerProduct,
              icon: const Icon(Icons.upload),
              label: const Text('ลงขายสินค้า'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildProductListPage(),
      _buildCartPage(),
      _buildAddProductPage(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('ตลาดสินค้าออนไลน์'),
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
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.store), label: 'สินค้า'),
          NavigationDestination(
            icon: Icon(Icons.shopping_cart),
            label: 'ตะกร้า',
          ),
          NavigationDestination(icon: Icon(Icons.add_box), label: 'ลงขาย'),
        ],
      ),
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
            return Center(
              child: Text('โหลดข้อมูลไม่สำเร็จ: ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text('ยังไม่มีประวัติคำสั่งซื้อ'));
          }
          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final rawItems = (data['items'] as List?) ?? [];
              final itemsText = rawItems
                  .map((item) =>
                      '${item['name']} x${item['quantity']} (${item['price']} บาท)')
                  .join('\n');
              return Card(
                margin: const EdgeInsets.all(8),
                child: ListTile(
                  title: Text(
                    'ยอดรวม: ${data['totalPrice'] ?? 0} บาท • ${data['paymentMethod'] ?? '-'}',
                  ),
                  subtitle: Text(
                    'สินค้า:\n$itemsText\nที่อยู่จัดส่ง: ${data['address'] ?? '-'}\nพิกัด: ${data['gps'] ?? '-'}',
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
