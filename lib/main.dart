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

  int get _totalPrice =>
      _cart.fold(0, (sum, item) => sum + (item.product.price * item.quantity));

  int get _totalQty => _cart.fold(0, (sum, item) => sum + item.quantity);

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

  void _changeQty(int index, int delta) {
    setState(() {
      final next = _cart[index].quantity + delta;
      if (next <= 0) {
        _cart.removeAt(index);
      } else {
        _cart[index].quantity = next;
      }
    });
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

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('เพิ่มสินค้าเรียบร้อยแล้ว')),
    );
  }

  Future<void> _submitOrder() async {
    if (_cart.isEmpty) return;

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
        'affiliateCode': _affiliateCodeController.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      setState(() {
        _cart.clear();
        _affiliateCodeController.clear();
        _currentIndex = 0;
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
    final addressText = _addressController.text.trim();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('ยืนยันคำสั่งซื้อ'),
        content: Text(
          'ยอดรวม: ฿$_totalPrice\n'
          'วิธีชำระ: $_paymentMethod\n'
          'ที่อยู่: ${addressText.isEmpty ? "-" : addressText}',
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
                  onPressed: () => _addToCart
