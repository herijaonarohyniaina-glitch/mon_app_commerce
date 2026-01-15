import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';
import 'auth_screen.dart';
import 'shops_list_screen.dart';
import 'product_management_screen.dart';
import 'order_management_screen.dart';
import 'trash_screen.dart';

class CartManager {
  static final ValueNotifier<int> messageCountNotifier = ValueNotifier<int>(0);
}

class NotificationsScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Notifications'),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.black),
        titleTextStyle: TextStyle(
          color: Colors.black,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      backgroundColor: Colors.white,
      body: Center(child: Text("Aucun message pour le moment")),
    );
  }
}

class HistoryScreen extends StatefulWidget {
  @override
  _HistoryScreenState createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  Future<Map<String, dynamic>> _getOrderDetails(
    Map<String, dynamic> orderData,
  ) async {
    String clientName = 'Inconnu';
    try {
      final clientDoc = await FirebaseFirestore.instance
          .collection('clients')
          .doc(orderData['clientId'])
          .get();
      if (clientDoc.exists) {
        clientName = clientDoc.data()?['name'] ?? 'Inconnu';
      }
    } catch (e) {
      debugPrint("Erreur client: $e");
    }

    List<Map<String, dynamic>> productDetails = [];
    final products = orderData['products'] as List<dynamic>? ?? [];
    for (var p in products) {
      try {
        final productDoc = await FirebaseFirestore.instance
            .collection('products')
            .doc(p['productId'])
            .get();
        if (productDoc.exists) {
          final data = productDoc.data();
          productDetails.add({
            'name': data?['name'] ?? 'Produit inconnu',
            'description': data?['description'] ?? 'Aucune description',
            'logoUrl': data?['logoUrl'] ?? '',
            'quantity': p['quantity'],
            'price': (p['price'] ?? 0.0).toDouble(),
          });
        }
      } catch (e) {
        debugPrint("Erreur produit: $e");
      }
    }

    return {'clientName': clientName, 'productDetails': productDetails};
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null)
      return Scaffold(body: Center(child: Text('Non connecté')));

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text('Historique des Commandes'),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.black),
        titleTextStyle: TextStyle(
          color: Colors.black,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('shops')
            .where('ownerId', isEqualTo: user.uid)
            .snapshots(),
        builder: (context, shopSnapshot) {
          if (!shopSnapshot.hasData)
            return Center(child: CircularProgressIndicator());
          final activeShopIds = shopSnapshot.data!.docs
              .map((doc) => doc.id)
              .toSet();

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('products')
                .where('ownerId', isEqualTo: user.uid)
                .snapshots(),
            builder: (context, productSnapshot) {
              if (!productSnapshot.hasData)
                return Center(child: CircularProgressIndicator());

              final activeProductIds = productSnapshot.data!.docs
                  .where((doc) {
                    final data = doc.data() as Map<String, dynamic>? ?? {};
                    return activeShopIds.contains(data['shopId']);
                  })
                  .map((doc) => doc.id)
                  .toSet();

              if (activeProductIds.isEmpty)
                return Center(child: Text('Aucune commande passée'));

              return StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('orders')
                    .where('status', isEqualTo: 'completed')
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError)
                    return Center(child: Text('Une erreur est survenue'));
                  if (!snapshot.hasData)
                    return Center(child: CircularProgressIndicator());

                  var completedOrders = snapshot.data!.docs.where((doc) {
                    final data = doc.data() as Map<String, dynamic>? ?? {};
                    final products = data['products'] as List<dynamic>? ?? [];
                    return products.any(
                      (p) => activeProductIds.contains(p['productId']),
                    );
                  }).toList();

                  if (completedOrders.isEmpty)
                    return Center(
                      child: Text('Aucun historique de commande terminé'),
                    );

                  return ListView.builder(
                    itemCount: completedOrders.length,
                    itemBuilder: (context, index) {
                      final orderData =
                          completedOrders[index].data() as Map<String, dynamic>;

                      return FutureBuilder<Map<String, dynamic>>(
                        future: _getOrderDetails(orderData),
                        builder: (context, detailSnapshot) {
                          if (!detailSnapshot.hasData)
                            return Card(
                              margin: EdgeInsets.all(8),
                              child: LinearProgressIndicator(),
                            );

                          final details = detailSnapshot.data!;
                          final clientName = details['clientName'];
                          final productDetails =
                              details['productDetails']
                                  as List<Map<String, dynamic>>;
                          final date =
                              (orderData['date'] as Timestamp?)?.toDate() ??
                              DateTime.now();
                          final total = (orderData['total'] ?? 0.0).toDouble();

                          return Card(
                            margin: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            elevation: 4,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: ExpansionTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.green[50],
                                child: Icon(Icons.check, color: Colors.green),
                              ),
                              title: Text(
                                'Client: $clientName',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                'Le ${date.day}/${date.month}/${date.year} - Total: ${total.toStringAsFixed(0)} Ar',
                              ),
                              children: [
                                ...productDetails
                                    .map(
                                      (p) => ListTile(
                                        leading: Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                            color: Colors.grey[200],
                                          ),
                                          child: p['logoUrl'] != ''
                                              ? ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                  child: Image.network(
                                                    p['logoUrl'],
                                                    fit: BoxFit.cover,
                                                  ),
                                                )
                                              : Icon(
                                                  Icons.image,
                                                  color: Colors.grey,
                                                ),
                                        ),
                                        title: Text(
                                          '${p['name']} (x${p['quantity']})',
                                        ),
                                        subtitle: Text(
                                          p['description'],
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        trailing: Text(
                                          '${((p['price'] ?? 0) * p['quantity']).toStringAsFixed(0)} Ar',
                                        ),
                                      ),
                                    )
                                    .toList(),
                                Padding(
                                  padding: const EdgeInsets.all(12.0),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text(
                                        'Total Commande: ',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        '${total.toStringAsFixed(0)} Ariary',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.green,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class AboutAppScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('À propos'),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.black),
        titleTextStyle: TextStyle(
          color: Colors.black,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        padding: EdgeInsets.all(24),
        child: Column(
          children: [
            SizedBox(height: 20),
            Icon(
              Icons.shopping_bag_outlined,
              size: 100,
              color: Colors.lightBlue,
            ),
            SizedBox(height: 20),
            Text(
              "MyCommerceApp",
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: Colors.blue[900],
              ),
            ),
            Text(
              "Version 1.0.0",
              style: TextStyle(color: Colors.grey, fontSize: 16),
            ),
            SizedBox(height: 40),
            Text(
              "Votre solution tout-en-un pour la gestion commerciale. "
              "Suivez vos ventes, gérez vos stocks et développez votre activité en toute simplicité.",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                height: 1.6,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 40),
            _buildInfoRow(
              Icons.email_outlined,
              "Contact",
              "info@risingconnectstudio.mg",
            ),
            _buildInfoRow(Icons.phone, "Téléphone", "+261 32 65 101 80"),
            _buildInfoRow(
              Icons.language,
              "Site Web",
              "www.risingconnectstudio.mg",
            ),
            _buildInfoRow(
              Icons.location_on_outlined,
              "Siège",
              "Toamasina, Madagascar",
            ),
            SizedBox(height: 50),
            Text(
              "© 2026 Rising Connect Studio",
              style: TextStyle(color: Colors.grey, fontSize: 14),
            ),
            Text(
              "Tous droits réservés",
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, color: Colors.lightBlue, size: 24),
          SizedBox(width: 15),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
              Text(
                value,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'MyCommerceApp',
      theme: ThemeData(
        primarySwatch: Colors.lightBlue,
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.lightBlue,
          elevation: 0,
        ),
      ),
      home: AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  @override
  _AuthWrapperState createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _justSignedIn = false;
  bool _isSignUp = false;

  @override
  void initState() {
    super.initState();
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null && !_justSignedIn) {
        setState(() => _justSignedIn = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        if (_justSignedIn) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            showDialog(
              context: context,
              barrierDismissible: false,
              builder: (context) {
                Future.delayed(Duration(seconds: 3), () {
                  if (Navigator.canPop(context)) {
                    Navigator.pop(context);
                    setState(() {
                      _justSignedIn = false;
                      _isSignUp = false;
                    });
                  }
                });
                return AlertDialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: Colors.green),
                      SizedBox(height: 20),
                      Text(
                        _isSignUp
                            ? 'Bienvenue ! Inscription réussie'
                            : 'Bienvenue ! Connexion réussie',
                        style: TextStyle(fontSize: 16),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                );
              },
            );
          });
          return Scaffold(body: Container());
        }

        if (snapshot.hasData) return HomePage();
        return AuthScreen(onSignUp: () => _isSignUp = true);
      },
    );
  }
}

class HomePage extends StatefulWidget {
  @override
  _HomePageState createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  Map<String, dynamic>? _userData;
  int _shopsCount = 0;
  int _productsCount = 0;
  int _ordersCount = 0;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  StreamSubscription? _shopsSub;
  StreamSubscription? _productsSub;
  StreamSubscription? _ordersSub;
  StreamSubscription? _userSub;
  Set<String> _activeShopIds = {};

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 600),
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(_animationController);
    _animationController.forward();
    _loadUserData();
    _setupRealtimeListeners();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _shopsSub?.cancel();
    _productsSub?.cancel();
    _ordersSub?.cancel();
    _userSub?.cancel();
    super.dispose();
  }

  void _loadUserData() {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _userSub?.cancel();
      _userSub = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots()
          .listen((doc) {
            if (doc.exists && mounted) {
              setState(() => _userData = doc.data());
            }
          });
    }
  }

  void _setupRealtimeListeners() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _shopsSub = FirebaseFirestore.instance
        .collection('shops')
        .where('ownerId', isEqualTo: user.uid)
        .snapshots()
        .listen((snap) {
          if (mounted) {
            final activeIds = snap.docs.map((d) => d.id).toSet();
            setState(() {
              _shopsCount = snap.docs.length;
              _activeShopIds = activeIds;
            });
            _refreshProductsCount(user.uid);
          }
        });
  }

  void _refreshProductsCount(String userId) {
    _productsSub?.cancel();
    _productsSub = FirebaseFirestore.instance
        .collection('products')
        .where('ownerId', isEqualTo: userId)
        .snapshots()
        .listen((snap) {
          if (mounted) {
            final filteredProducts = snap.docs.where((doc) {
              final data = doc.data() as Map<String, dynamic>? ?? {};
              return _activeShopIds.contains(data['shopId']);
            }).toList();

            setState(() => _productsCount = filteredProducts.length);
            _updateOrdersCount(filteredProducts.map((d) => d.id).toList());
          }
        });
  }

  void _updateOrdersCount(List<String> userProductIds) {
    _ordersSub?.cancel();
    if (userProductIds.isEmpty) {
      if (mounted) setState(() => _ordersCount = 0);
      return;
    }
    _ordersSub = FirebaseFirestore.instance
        .collection('orders')
        .snapshots()
        .listen((snap) {
          int count = 0;
          for (var doc in snap.docs) {
            final productsInOrder =
                doc.data()['products'] as List<dynamic>? ?? [];
            bool hasUserProduct = productsInOrder.any(
              (p) => userProductIds.contains(p['productId']),
            );
            if (hasUserProduct) count++;
          }
          if (mounted) setState(() => _ordersCount = count);
        });
  }

  void _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Confirmer'),
        content: Text('Voulez-vous vous déconnecter ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Oui'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) {
            Future.delayed(
              Duration(seconds: 2),
              () => Navigator.of(context).pop(),
            );
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle, color: Colors.green, size: 50),
                  SizedBox(height: 20),
                  Text('Déconnexion réussie !', style: TextStyle(fontSize: 16)),
                ],
              ),
            );
          },
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        title: Text('MyCommerceApp', style: TextStyle(color: Colors.white)),
        leading: IconButton(
          icon: Icon(Icons.menu, color: Colors.white),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
      ),

      drawer: Drawer(
        child: Column(
          children: [
            UserAccountsDrawerHeader(
              decoration: BoxDecoration(color: Colors.lightBlueAccent),
              accountName: Text(_userData?['nom'] ?? 'Client'),
              accountEmail: Text(
                _userData?['email'] ??
                    FirebaseAuth.instance.currentUser?.email ??
                    '',
              ),
              currentAccountPicture: CircleAvatar(
                backgroundColor: Colors.white,
                child: Text(
                  (_userData?['nom'] ?? 'C')[0].toUpperCase(),
                  style: TextStyle(color: Colors.lightBlue),
                ),
              ),
            ),
            ListTile(
              leading: Icon(Icons.person_outline, color: Colors.lightBlue),
              title: Text("Nom : ${_userData?['nom'] ?? ''}"),
            ),
            ListTile(
              leading: Icon(Icons.email_outlined, color: Colors.lightBlue),
              title: Text("Email : ${_userData?['email'] ?? ''}"),
            ),
            if (_userData?['date_creation'] != null)
              ListTile(
                leading: Icon(Icons.calendar_today, color: Colors.lightBlue),
                title: Text(
                  "Date de création : ${(_userData!['date_creation'] as Timestamp).toDate().toString().split(' ')[0]}",
                ),
              ),
            ListTile(
              leading: Icon(Icons.history, color: Colors.lightBlue),
              title: Text("Historique"),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => HistoryScreen()),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: Colors.lightBlue),
              title: Text("Corbeille"),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => TrashScreen()),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.info_outline, color: Colors.lightBlue),
              title: Text("À propos"),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => AboutAppScreen()),
                );
              },
            ),
            Spacer(),
            Divider(),
            ListTile(
              leading: Icon(Icons.logout, color: Colors.red),
              title: Text(
                'Déconnexion',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onTap: _logout,
            ),
            SizedBox(height: 10),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SingleChildScrollView(
                padding: EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tableau de bord',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue[900],
                      ),
                    ),
                    SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: _buildStatCard(
                            'Boutiques',
                            _shopsCount,
                            Icons.store,
                            Colors.blue,
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: _buildStatCard(
                            'Produits',
                            _productsCount,
                            Icons.inventory_2,
                            Colors.blue,
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: _buildStatCard(
                            'Commandes',
                            _ordersCount,
                            Icons.shopping_cart,
                            Colors.blue,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 30),
                    Text(
                      'Actions de gestion',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.blue,
                      ),
                    ),
                    SizedBox(height: 15),
                    _buildNavCard(
                      'Gestion des Boutiques',
                      'Ajouter ou modifier vos boutiques',
                      Icons.storefront,
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => ShopsListScreen()),
                      ),
                    ),
                    _buildNavCard(
                      'Gestion des Produits',
                      'Inventaire et articles',
                      Icons.list_alt,
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ProductManagementScreen(),
                        ),
                      ),
                    ),
                    _buildNavCard(
                      'Gestion des Commandes',
                      'Ventes et livraisons',
                      Icons.local_shipping,
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => OrderManagementScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          _buildFooter(),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: 15),
      color: Colors.blue[900],
      child: Column(
        children: [
          Text(
            '© 2026 Rising Connect Studio',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Système de Gestion Commerciale',
            style: TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, int count, IconData icon, Color color) {
    return Container(
      padding: EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.blue.shade100),
        borderRadius: BorderRadius.circular(8),
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          SizedBox(height: 8),
          Text(
            count.toString(),
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          Text(
            title,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildNavCard(
    String title,
    String subtitle,
    IconData icon,
    VoidCallback onTap,
  ) {
    return Card(
      elevation: 2,
      margin: EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: ListTile(
        leading: Icon(icon, color: Colors.blue),
        title: Text(title, style: TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: TextStyle(fontSize: 12)),
        trailing: Icon(Icons.chevron_right, color: Colors.blue),
        onTap: onTap,
      ),
    );
  }
}
