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
  final TextEditingController _imageUrlController = TextEditingController();
  final TextEditingController _affiliateCodeController = TextEditingController();

  String _paymentMethod = 'เงินสด';
  double? _lat;
  double? _lng;
  bool _loadingGps = false;
  String _gpsStatus = 'ยังไม่ได้ระบุพิกัด';

  int get _totalPrice =>
      _cart.fold(0, (sum, item) => sum + (item.product.price * item.quantity));

  int get _totalCartCount =>
      _cart.fold(0, (sum, item) => sum + item.quantity);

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

  void _updateQuantity(int index, int delta) {
    setState(() {
      final nextQty = _cart[index].quantity + delta;
      if (nextQty <= 0) {
        _cart.removeAt(index);
      } else {
        _cart[index].quantity = nextQty;
      }
    });
  }

  void _addSellerProduct() {
    final name = _productNameController.text.trim();
    final seller = _sellerController.text.trim().isEmpty
        ? 'ร้านค้าทั่วไป'
        : _sellerController.text.trim();
    final price = int.tryParse(_priceController.text.trim()) ?? 0;
    final imageUrl = _imageUrlController.text.trim();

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
          imageUrl: imageUrl,
        ),
      );
      _productNameController.clear();
      _priceController.clear();
      _imageUrlController.clear();
      _currentIndex = 0;
    });
  }

  Future<void> _submitOrder() async {
    final gpsText = (_lat != null && _lng != null)
        ? '$_lat,$_lng'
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
                  'imageUrl': item.product.imageUrl,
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
        ? '$_lat,$_lng'
        : _gpsStatus;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('ยืนยันคำสั่งซื้อ'),
        content: Text(
          'ยอดรวม: ฿$_totalPrice\n'
          'วิธีชำระ: $_paymentMethod\n'
          'ที่อยู่: ${_addressController.text.isEmpty ? "-" : _addressController.text}\n'
          'รหัสผู้แนะนำ: ${_affiliateCodeController.text.isEmpty ? "-" : _affiliateCodeController.text}\n'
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
    _imageUrlController.dispose();
    _affiliateCodeController.dispose();
    super.dispose();
  }

  Widget _buildProductThumb(String imageUrl) {
    if (imageUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          imageUrl,
          width: 56,
          height: 56,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox(
            width: 56,
            height: 56,
            child: Icon(Icons.inventory_2),
          ),
        ),
      );
    }
    return const SizedBox(
      width: 56,
      height: 56,
      child: Icon(Icons.inventory_2),
    );
  }

  Widget _buildProductListPage() {
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: _products.length,
      itemBuilder: (context, index) {
        final p = _products[index];
        return Card(
          child: ListTile(
            leading: _buildProductThumb(p.imageUrl),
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
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (_cart.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: Text('ยังไม่มีสินค้าในตะกร้า')),
            ),
          )
        else
          ...List.generate(_cart.length, (index) {
            final item = _cart[index];
            return Card(
              child: ListTile(
                leading: _buildProductThumb(item.product.imageUrl),
                title: Text(item.product.name),
                subtitle: Text('ร้าน: ${item.product.sellerName} • ฿${item.product.price}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: () => _updateQuantity(index, -1),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text('${item.quantity}'),
                    IconButton(
                      onPressed: () => _updateQuantity(index, 1),
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
              ),
            );
          }),
        const SizedBox(height: 12),
        TextField(
          controller: _addressController,
          decoration: const InputDecoration(
            labelText: 'ที่อยู่จัดส่ง',
            border: OutlineInputBorder(),
          ),
          maxLines: 2,
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _affiliateCodeController,
          decoration: const InputDecoration(
            labelText: 'รหัสผู้แนะนำ (ถ้ามี)',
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
            DropdownMenuItem(value: 'โอนเงิน', child: Text('โอนเงิน')),
            DropdownMenuItem(value: 'เก็บเงินปลายทาง', child: Text('เก็บเงินปลายทาง')),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _paymentMethod = v);
          },
        ),
        const SizedBox(height: 10),
        Text('สถานะ GPS: $_gpsStatus ${_loadingGps ? "(กำลังโหลด)" : ""}'),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _cart.isEmpty ? null : _showConfirmDialog,
          child: Text('ยืนยันสั่งซื้อ (ยอดรวม ฿$_totalPrice)'),
        ),
      ],
    );
  }

  Widget _buildAddProductPage() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        TextField(
          controller: _sellerController,
          decoration: const InputDecoration(
            labelText: 'ชื่อร้านค้า',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _productNameController,
          decoration: const InputDecoration(
            labelText: 'ชื่อสินค้า',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _priceController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'ราคา (บาท)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _imageUrlController,
          decoration: const InputDecoration(
            labelText: 'ลิงก์รูปภาพสินค้า (URL)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _addSellerProduct,
          child: const Text('เพิ่มสินค้าลงร้าน'),
        ),
      ],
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
        title: const Text('Shop App'),
        actions: [
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const OrderHistoryScreen()),
              );
            },
            icon: const Icon(Icons.history),
            tooltip: 'ประวัติคำสั่งซื้อ',
          ),
        ],
      ),
      body: pages[_currentIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.storefront),
            label: 'สินค้า',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _totalCartCount > 0,
              label: Text('$_totalCartCount'),
              child: const Icon(Icons.shopping_cart),
            ),
            label: 'ตะกร้า',
          ),
          const NavigationDestination(
            icon: Icon(Icons.add_box),
            label: 'ลงขาย',
          ),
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
      body: StreamBuilder<QuerySnapshot>>(
        stream: FirebaseFirestore.instance
            .collection('orders')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('โหลดข้อมูลไม่สำเร็จ: ${snapshot.error}'));
          }
          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(child: Text('ยังไม่มีประวัติคำสั่งซื้อ'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(8),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data();
              final total = data['totalPrice'] ?? 0;
              final payment = data['paymentMethod'] ?? '-';
              final address = data['address'] ?? '-';
              final gps = data['gps'] ?? '-';
              final affiliate = data['affiliateCode'] ?? '';
              return Card(
                child: ListTile(
                  title: Text('ยอดรวม ฿$total • $payment'),
                  subtitle: Text(
                    'ที่อยู่: $address\n'
                    'GPS: $gps'
                    '${affiliate.toString().isNotEmpty ? "\nผู้แนะนำ: $affiliate" : ""}',
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
