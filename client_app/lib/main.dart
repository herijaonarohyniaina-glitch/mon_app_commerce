import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'firebase_options.dart';
import 'auth_screen.dart';
import 'cart_manager.dart';
import '../models/shop.dart';
import '../models/product.dart';
import 'shop_details_screen.dart';
import 'product_details_screen.dart';
import 'trash_screen.dart';
import 'pdf_helper.dart';
import 'cart_screen.dart';

// Helper for success dialogs matching mon_app_commerce style
void showSuccessPopup(BuildContext context, String message) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext context) {
      Timer(Duration(seconds: 3), () {
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      });

      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle, color: Colors.green, size: 50),
            SizedBox(height: 20),
            Text(
              message,
              style: TextStyle(fontSize: 16),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    },
  );
}

class HistoryScreen extends StatefulWidget {
  @override
  _HistoryScreenState createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  Future<Map<String, dynamic>> _getOrderDetails(
    Map<String, dynamic> orderData,
  ) async {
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
    return {'productDetails': productDetails};
  }

  void _deleteOrder(String id, Map<String, dynamic> data) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Confirmer'),
        content: Text('Déplacer cette commande vers la corbeille ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Confirmer'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final user = FirebaseAuth.instance.currentUser;
      await FirebaseFirestore.instance.collection('trash').add({
        'type': 'order',
        'originalId': id,
        'data': data,
        'ownerId': user?.uid,
        'deletedAt': Timestamp.now(),
      });
      await FirebaseFirestore.instance.collection('orders').doc(id).delete();
      showSuccessPopup(context, 'Commande déplacée vers la corbeille !');
    }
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
            .collection('orders')
            .where('clientId', isEqualTo: user.uid)
            .orderBy('date', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError)
            return Center(child: Text('Une erreur est survenue'));
          if (!snapshot.hasData)
            return Center(child: CircularProgressIndicator());

          final orders = snapshot.data!.docs;
          if (orders.isEmpty)
            return Center(child: Text('Aucun historique de commande'));

          return ListView.builder(
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final orderDoc = orders[index];
              final orderData = orderDoc.data() as Map<String, dynamic>? ?? {};
              final displayIndex = orders.length - index;

              return FutureBuilder<Map<String, dynamic>>(
                future: _getOrderDetails(orderData),
                builder: (context, detailSnapshot) {
                  if (!detailSnapshot.hasData)
                    return Card(
                      margin: EdgeInsets.all(8),
                      child: LinearProgressIndicator(),
                    );

                  final details = detailSnapshot.data!;
                  final productDetails =
                      details['productDetails'] as List<Map<String, dynamic>>;
                  final date =
                      (orderData['date'] as Timestamp?)?.toDate() ??
                      DateTime.now();
                  final total = (orderData['total'] ?? 0.0).toDouble();

                  return Card(
                    margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Column(
                      children: [
                        ExpansionTile(
                          leading: Icon(
                            Icons.check_circle_outline,
                            color: Colors.green,
                          ),
                          title: Text(
                            'Commande #$displayIndex',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            'Le ${date.day}/${date.month}/${date.year} - Total: ${total.toStringAsFixed(0)} Ar',
                          ),
                          trailing: IconButton(
                            icon: Icon(Icons.delete_outline, color: Colors.red),
                            onPressed: () =>
                                _deleteOrder(orderDoc.id, orderData),
                          ),
                          children: [
                            ...productDetails
                                .map(
                                  (p) => ListTile(
                                    leading: Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(4),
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
                            Padding(
                              padding: const EdgeInsets.only(
                                right: 12.0,
                                bottom: 12.0,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  IconButton(
                                    tooltip: 'Générer PDF',
                                    icon: Icon(
                                      Icons.picture_as_pdf,
                                      color: Colors.blue,
                                    ),
                                    onPressed: () async {
                                      try {
                                        await PdfHelper.generateOrderPdf({
                                          ...orderData,
                                          'id': orderDoc.id,
                                        }, productDetails);
                                        showSuccessPopup(context, 'PDF généré');
                                      } catch (e) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Erreur génération PDF',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: Icon(
                            Icons.keyboard_arrow_down,
                            color: Colors.grey[400],
                            size: 20,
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
              "Découvrez une nouvelle façon de faire vos achats. Parcourez une large sélection de boutiques, "
              "choisissez vos produits préférés, gérez votre panier en toute simplicité. "
              "Passez vos commandes en un clic et suivez leur statut en temps réel jusqu'à la réception.",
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
          return Center(child: CircularProgressIndicator());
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
          return Container();
        }
        if (snapshot.hasData) return HomePage();
        return AuthScreen(onSignUp: () => _isSignUp = true);
      },
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  @override
  _NotificationsScreenState createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  Future<Map<String, dynamic>> _getOrderDetails(String? orderId) async {
    if (orderId == null) return {};
    try {
      final orderDoc = await FirebaseFirestore.instance
          .collection('orders')
          .doc(orderId)
          .get();
      if (!orderDoc.exists) return {};
      final orderData = orderDoc.data()!;

      List<Map<String, dynamic>> productDetails = [];
      final products = orderData['products'] as List<dynamic>? ?? [];
      for (var p in products) {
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
      }
      return {
        'total': (orderData['total'] ?? 0.0).toDouble(),
        'productDetails': productDetails,
      };
    } catch (e) {
      debugPrint("Erreur details notification: $e");
      return {};
    }
  }

  void _deleteNotification(String id, Map<String, dynamic> data) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Confirmer'),
        content: Text('Déplacer cette notification vers la corbeille ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Confirmer'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final user = FirebaseAuth.instance.currentUser;
      await FirebaseFirestore.instance.collection('trash').add({
        'type': 'notification',
        'originalId': id,
        'data': data,
        'ownerId': user?.uid,
        'deletedAt': Timestamp.now(),
      });
      await FirebaseFirestore.instance
          .collection('notifications')
          .doc(id)
          .delete();
      showSuccessPopup(context, 'Notification déplacée vers la corbeille !');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      backgroundColor: Colors.white,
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
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('notifications')
            .where('clientId', isEqualTo: user?.uid)
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Text(
                'Aucun message pour le moment.',
                style: TextStyle(color: Colors.grey),
              ),
            );
          }
          final notifications = snapshot.data!.docs;
          final unreadCount = notifications
              .where((doc) => !(doc.data() as Map)['isRead'])
              .length;
          CartManager.updateMessageCount(unreadCount);

          return ListView.builder(
            itemCount: notifications.length,
            itemBuilder: (context, index) {
              final notif = notifications[index];
              final data = notif.data() as Map<String, dynamic>;
              final isRead = data['isRead'] ?? false;
              final orderId = data['orderId'];

              return Card(
                margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Column(
                  children: [
                    ExpansionTile(
                      leading: Icon(
                        isRead
                            ? Icons.check_circle_outline
                            : Icons.notifications_active,
                        color: isRead ? Colors.grey : Colors.blue,
                      ),
                      title: Text(
                        data['message'] ?? 'Notification',
                        style: TextStyle(
                          fontWeight: isRead
                              ? FontWeight.normal
                              : FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        (data['timestamp'] as Timestamp).toDate().toString(),
                      ),
                      onExpansionChanged: (expanded) {
                        if (expanded && !isRead) {
                          notif.reference.update({'isRead': true});
                        }
                      },
                      trailing: IconButton(
                        icon: Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () => _deleteNotification(notif.id, data),
                      ),
                      children: [
                        if (orderId != null)
                          FutureBuilder<Map<String, dynamic>>(
                            future: _getOrderDetails(orderId),
                            builder: (context, detailSnapshot) {
                              if (!detailSnapshot.hasData)
                                return Padding(
                                  padding: EdgeInsets.all(8),
                                  child: LinearProgressIndicator(),
                                );
                              final details = detailSnapshot.data!;
                              final productDetails =
                                  details['productDetails']
                                      as List<Map<String, dynamic>>? ??
                                  [];
                              final total = details['total'] ?? 0.0;

                              return Column(
                                children: [
                                  ...productDetails
                                      .map(
                                        (p) => ListTile(
                                          leading: Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              color: Colors.grey[200],
                                            ),
                                            child: p['logoUrl'] != ''
                                                ? ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          4,
                                                        ),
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
                                          'Total: ',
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
                              );
                            },
                          ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: Icon(
                        Icons.keyboard_arrow_down,
                        color: Colors.grey[400],
                        size: 20,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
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
  int _selectedIndex = 0;
  Map<String, dynamic>? _userData;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  Set<String> selectedProductIds = {};

  String _homeSearchQuery = "";
  final TextEditingController _homeSearchController = TextEditingController();
  String _selectedCategory = "Tout";

  final List<String> _allCategories = [
    'Tout',
    'Alimentation',
    'Mode',
    'Électronique',
    'Maison & Jardin',
    'Santé & Beauté',
    'Sports & Loisirs',
    'Automobile',
    'Animaux',
    'Livres & Culture',
    'Services',
    'Autre',
  ];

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
    _setupNotificationListener();
  }

  void _loadUserData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final doc = await FirebaseFirestore.instance
          .collection('clients')
          .doc(user.uid)
          .get();
      if (doc.exists && mounted) {
        setState(() => _userData = doc.data());
      }
    }
  }

  void _setupNotificationListener() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    FirebaseFirestore.instance
        .collection('notifications')
        .where('clientId', isEqualTo: user.uid)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .listen((snapshot) {
          CartManager.updateMessageCount(snapshot.docs.length);
        });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _homeSearchController.dispose();
    super.dispose();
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

  List<Widget> _buildScreens() {
    return [
      _buildHomeTab(),
      _buildShopsTab(),
      _buildProductsTab(),
      CartScreen(cartItems: CartManager.cartItems),
    ];
  }

  Widget _buildHomeTab() {
    return Column(
      children: [
        // Home Search Bar
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            controller: _homeSearchController,
            onChanged: (value) =>
                setState(() => _homeSearchQuery = value.toLowerCase()),
            decoration: InputDecoration(
              hintText: "Rechercher boutiques (nom, catégorie) ou produits...",
              prefixIcon: Icon(Icons.search, color: Colors.lightBlue),
              suffixIcon: _homeSearchQuery.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.clear, color: Colors.grey),
                      onPressed: () {
                        _homeSearchController.clear();
                        setState(() => _homeSearchQuery = "");
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.lightBlue[50],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),

        // Categories selector
        Container(
          height: 50,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 16),
            children: _allCategories.map((cat) {
              final isSelected = _selectedCategory == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: ChoiceChip(
                  label: Text(cat),
                  selected: isSelected,
                  selectedColor: Colors.lightBlue,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : Colors.black87,
                  ),
                  onSelected: (val) => setState(() => _selectedCategory = cat),
                ),
              );
            }).toList(),
          ),
        ),

        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionHeader(
                  "Boutiques à la une",
                  Icons.store_mall_directory,
                  () => setState(() => _selectedIndex = 1),
                ),
                _buildShopsHorizontalList(),

                _buildSectionHeader(
                  "Nouveaux Produits",
                  Icons.new_releases,
                  () => setState(() => _selectedIndex = 2),
                ),
                _buildProductsGrid(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(
    String title,
    IconData icon,
    VoidCallback onViewAll,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
      child: Row(
        children: [
          Icon(icon, color: Colors.lightBlue, size: 22),
          SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.blue[900],
            ),
          ),
          Spacer(),
          TextButton(
            onPressed: onViewAll,
            child: Text("Voir tout", style: TextStyle(color: Colors.lightBlue)),
          ),
        ],
      ),
    );
  }

  Widget _buildShopsHorizontalList() {
    return Container(
      height: 180,
      child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('shops').snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return Center(child: CircularProgressIndicator());
          var shops = snapshot.data!.docs
              .map(
                (doc) => Shop.fromMap(
                  doc.id,
                  doc.data() as Map<String, dynamic>? ?? {},
                ),
              )
              .toList();

          if (_homeSearchQuery.isNotEmpty) {
            shops = shops
                .where(
                  (s) =>
                      s.name.toLowerCase().contains(_homeSearchQuery) ||
                      s.category.toLowerCase().contains(_homeSearchQuery),
                )
                .toList();
          }
          if (_selectedCategory != "Tout") {
            shops = shops
                .where((s) => s.category == _selectedCategory)
                .toList();
          }

          if (shops.isEmpty) return Center(child: Text("Aucune boutique"));

          return ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 12),
            itemCount: shops.length,
            itemBuilder: (context, index) {
              final shop = shops[index];
              return GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ShopDetailsScreen(shop: shop),
                  ),
                ),
                child: Container(
                  width: 140,
                  margin: EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(15),
                        ),
                        child: shop.logoUrl.isNotEmpty
                            ? Image.network(
                                shop.logoUrl,
                                height: 100,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              )
                            : Container(
                                height: 100,
                                color: Colors.grey[200],
                                child: Icon(Icons.store, size: 40),
                              ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Text(
                          shop.name,
                          style: TextStyle(fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        shop.category,
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                        maxLines: 1,
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildProductsGrid() {
    return StreamBuilder<QuerySnapshot>(
      // On récupère les produits triés par date de création (si disponible) ou par id décroissant pour les plus récents
      stream: FirebaseFirestore.instance.collection('products').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData)
          return Center(child: CircularProgressIndicator());
        var products = snapshot.data!.docs
            .map(
              (doc) => Product.fromMap(
                doc.id,
                doc.data() as Map<String, dynamic>? ?? {},
              ),
            )
            .toList();

        // Tri manuel pour afficher les plus récents en premier (en utilisant l'ID comme référence si pas de timestamp)
        // Mais idéalement on devrait utiliser un champ createdAt. Ici on simule par ID Firebase
        products.sort((a, b) => b.id.compareTo(a.id));

        if (_homeSearchQuery.isNotEmpty) {
          products = products
              .where((p) => p.name.toLowerCase().contains(_homeSearchQuery))
              .toList();
        }

        return GridView.builder(
          shrinkWrap: true,
          physics: NeverScrollableScrollPhysics(),
          padding: EdgeInsets.all(16),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.75,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: products.length > 6 ? 6 : products.length,
          itemBuilder: (context, index) {
            final product = products[index];
            return GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProductDetailsScreen(product: product),
                ),
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(15),
                        ),
                        child: product.logoUrl.isNotEmpty
                            ? Image.network(
                                product.logoUrl,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              )
                            : Container(
                                color: Colors.grey[100],
                                child: Center(
                                  child: Icon(
                                    Icons.shopping_bag,
                                    color: Colors.grey,
                                  ),
                                ),
                              ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            style: TextStyle(fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 4),
                          Text(
                            "${product.price} Ar",
                            style: TextStyle(
                              color: Colors.green,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Align(
                            alignment: Alignment.bottomRight,
                            child: IconButton(
                              icon: Icon(
                                Icons.add_shopping_cart,
                                color: Colors.lightBlue,
                                size: 20,
                              ),
                              onPressed: () {
                                CartManager.addItem(product);
                                showSuccessPopup(context, "Produit ajouté !");
                              },
                              padding: EdgeInsets.zero,
                              constraints: BoxConstraints(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildShopsTab() {
    final TextEditingController _shopsSearchController = TextEditingController(text: _homeSearchQuery);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: TextField(
            controller: _shopsSearchController,
            onChanged: (value) =>
                setState(() => _homeSearchQuery = value.toLowerCase()),
            decoration: InputDecoration(
              hintText: "Rechercher une boutique...",
              prefixIcon: Icon(Icons.search, color: Colors.blue),
              suffixIcon: _homeSearchQuery.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.clear, color: Colors.grey),
                      onPressed: () {
                        _shopsSearchController.clear();
                        setState(() => _homeSearchQuery = "");
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.grey[100],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide.none,
              ),
              contentPadding: EdgeInsets.symmetric(vertical: 0),
            ),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('shops').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting)
                return Center(child: CircularProgressIndicator());
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty)
                return Center(child: Text('Aucune boutique trouvée.'));
              var shops = snapshot.data!.docs
                  .map(
                    (doc) => Shop.fromMap(
                      doc.id,
                      doc.data() as Map<String, dynamic>? ?? {},
                    ),
                  )
                  .toList();

              if (_homeSearchQuery.isNotEmpty) {
                shops = shops
                    .where(
                      (shop) =>
                          shop.name.toLowerCase().contains(_homeSearchQuery) ||
                          shop.category.toLowerCase().contains(
                            _homeSearchQuery,
                          ) ||
                          shop.location.toLowerCase().contains(
                            _homeSearchQuery,
                          ),
                    )
                    .toList();
              }

              return ListView.builder(
                itemCount: shops.length,
                itemBuilder: (context, index) {
                  final shop = shops[index];
                  return Card(
                    margin: EdgeInsets.all(8.0),
                    child: ListTile(
                      leading: shop.logoUrl.isNotEmpty
                          ? Image.network(
                              shop.logoUrl,
                              width: 50,
                              height: 50,
                              fit: BoxFit.cover,
                            )
                          : Icon(Icons.store, size: 50),
                      title: Text(shop.name),
                      subtitle: Text('${shop.category} - ${shop.location}'),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ShopDetailsScreen(shop: shop),
                          ),
                        );
                      },
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildProductsTab() {
    final TextEditingController _productsSearchController = TextEditingController(text: _homeSearchQuery);
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('shops').snapshots(),
      builder: (context, shopSnapshot) {
        if (!shopSnapshot.hasData)
          return Center(child: CircularProgressIndicator());
        final activeShopIds = shopSnapshot.data!.docs
            .where((doc) {
              final data = doc.data() as Map<String, dynamic>? ?? {};
              return data['status'] != 'trash';
            })
            .map((doc) => doc.id)
            .toSet();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 8.0,
              ),
              child: TextField(
                controller: _productsSearchController,
                onChanged: (value) =>
                    setState(() => _homeSearchQuery = value.toLowerCase()),
                decoration: InputDecoration(
                  hintText: "Rechercher un produit...",
                  prefixIcon: Icon(Icons.search, color: Colors.blue),
                  suffixIcon: _homeSearchQuery.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.clear, color: Colors.grey),
                          onPressed: () {
                            _productsSearchController.clear();
                            setState(() => _homeSearchQuery = "");
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.grey[100],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: EdgeInsets.symmetric(vertical: 0),
                ),
              ),
            ),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('products')
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting)
                    return Center(child: CircularProgressIndicator());
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty)
                    return Center(child: Text('Aucun produit trouvé.'));

                  var products = snapshot.data!.docs
                      .where((doc) {
                        final data = doc.data() as Map<String, dynamic>? ?? {};
                        return activeShopIds.contains(data['shopId']);
                      })
                      .map(
                        (doc) => Product.fromMap(
                          doc.id,
                          doc.data() as Map<String, dynamic>? ?? {},
                        ),
                      )
                      .toList();

                  if (_homeSearchQuery.isNotEmpty) {
                    products = products
                        .where(
                          (p) =>
                              p.name.toLowerCase().contains(_homeSearchQuery) ||
                              p.description.toLowerCase().contains(
                                _homeSearchQuery,
                              ),
                        )
                        .toList();
                  }

                  if (products.isEmpty)
                    return Center(child: Text('Aucun produit trouvé.'));

                  return Column(
                    children: [
                      if (selectedProductIds.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: ElevatedButton.icon(
                            onPressed: () {
                              int count = 0;
                              for (var id in selectedProductIds) {
                                final prod = products.firstWhere(
                                  (p) => p.id == id,
                                );
                                CartManager.addItem(prod);
                                count++;
                              }
                              setState(() => selectedProductIds.clear());
                              showSuccessPopup(
                                context,
                                '$count produits ajoutés au panier !',
                              );
                            },
                            icon: Icon(Icons.add_shopping_cart),
                            label: Text('Ajouter sélectionnés au panier'),
                            style: ElevatedButton.styleFrom(
                              minimumSize: Size(double.infinity, 40),
                            ),
                          ),
                        ),
                      Expanded(
                        child: ListView.builder(
                          itemCount: products.length,
                          itemBuilder: (context, index) {
                            final product = products[index];
                            final isSelected = selectedProductIds.contains(
                              product.id,
                            );
                            return Card(
                              margin: EdgeInsets.all(8.0),
                              child: CheckboxListTile(
                                value: isSelected,
                                onChanged: product.available
                                    ? (val) {
                                        setState(() {
                                          if (val == true)
                                            selectedProductIds.add(product.id);
                                          else
                                            selectedProductIds.remove(
                                              product.id,
                                            );
                                        });
                                      }
                                    : null,
                                title: Text(
                                  product.name,
                                  style: TextStyle(
                                    color: product.available
                                        ? Colors.black
                                        : Colors.grey,
                                  ),
                                ),
                                subtitle: Text(
                                  '${product.price} Ariary - ${product.available ? "Disponible" : "Non disponible"}',
                                  style: TextStyle(
                                    color: product.available
                                        ? Colors.black54
                                        : Colors.grey,
                                  ),
                                ),
                                secondary: product.logoUrl.isNotEmpty
                                    ? Opacity(
                                        opacity: product.available ? 1.0 : 0.5,
                                        child: Image.network(
                                          product.logoUrl,
                                          width: 50,
                                          height: 50,
                                          fit: BoxFit.cover,
                                        ),
                                      )
                                    : Icon(
                                        Icons.inventory,
                                        size: 50,
                                        color: product.available
                                            ? Colors.grey
                                            : Colors.grey[300],
                                      ),
                                controlAffinity:
                                    ListTileControlAffinity.trailing,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCartTab() {
    return ValueListenableBuilder<int>(
      valueListenable: CartManager.cartCountNotifier,
      builder: (context, count, child) {
        if (CartManager.cartItems.isEmpty) {
          return Center(child: Text('Votre panier est vide.'));
        }
        double total = CartManager.cartItems.fold<double>(
          0.0,
          (double sum, item) => sum + ((item.price) as num).toDouble(),
        );
        return Column(
          children: [
            Expanded(
              child: ListView.builder(
                itemCount: CartManager.cartItems.length,
                itemBuilder: (context, index) {
                  final product = CartManager.cartItems[index];
                  return ListTile(
                    leading: product.logoUrl.isNotEmpty
                        ? Image.network(
                            product.logoUrl,
                            width: 50,
                            height: 50,
                            fit: BoxFit.cover,
                          )
                        : Icon(Icons.shopping_bag),
                    title: Text(product.name),
                    subtitle: Text('${product.price} Ariary'),
                    trailing: IconButton(
                      icon: Icon(
                        Icons.remove_circle_outline,
                        color: Colors.red,
                      ),
                      onPressed: () =>
                          setState(() => CartManager.removeItem(index)),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: EdgeInsets.all(16.0),
              child: Column(
                children: [
                  Text(
                    'Total: ${total.toStringAsFixed(0)} Ariary',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: Text('Confirmer la commande'),
                          content: Text(
                            'Voulez-vous passer cette commande d\'un montant de ${total.toStringAsFixed(0)} Ar ?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: Text('Annuler'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: Text('Confirmer'),
                            ),
                          ],
                        ),
                      );

                      if (confirm == true) {
                        final user = FirebaseAuth.instance.currentUser;
                        if (user == null) return;

                        String? clientIp;
                        try {
                          final response = await http.get(
                            Uri.parse('https://api.ipify.org'),
                          );
                          if (response.statusCode == 200) {
                            clientIp = response.body;
                          }
                        } catch (e) {
                          debugPrint("Erreur de récupération d'IP: $e");
                        }

                        List<Map<String, dynamic>> products = CartManager
                            .cartItems
                            .map(
                              (p) => {
                                'productId': p.id,
                                'quantity': 1,
                                'price': p.price,
                              },
                            )
                            .toList();

                        Map<String, dynamic> orderData = {
                          'clientId': user.uid,
                          'clientIP': clientIp,
                          'products': products,
                          'total': total,
                          'status': 'pending',
                          'date': Timestamp.fromDate(DateTime.now()),
                        };

                        await FirebaseFirestore.instance
                            .collection('orders')
                            .add(orderData);
                        if (!mounted) return;
                        setState(() => CartManager.clear());
                        showSuccessPopup(
                          context,
                          'Commande passée avec succès !',
                        );
                      }
                    },
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.shopping_cart),
                        SizedBox(width: 8),
                        Text('Passer la Commande'),
                      ],
                    ),
                    style: ElevatedButton.styleFrom(
                      minimumSize: Size(double.infinity, 50),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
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
        actions: [
          ValueListenableBuilder<int>(
            valueListenable: CartManager.messageCountNotifier,
            builder: (context, count, child) {
              return Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    icon: Icon(Icons.notifications, color: Colors.white),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => NotificationsScreen(),
                      ),
                    ),
                  ),
                  if (count > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        constraints: BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Center(
                          child: Text(
                            '$count',
                            style: TextStyle(color: Colors.white, fontSize: 10),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),

      drawer: Drawer(
        child: Column(
          children: [
            UserAccountsDrawerHeader(
              decoration: BoxDecoration(color: Colors.lightBlueAccent),
              accountName: Text(_userData?['name'] ?? 'Client'),
              accountEmail: Text(
                FirebaseAuth.instance.currentUser?.email ?? '',
              ),
              currentAccountPicture: _userData?['logo'] != null
                  ? CircleAvatar(
                      backgroundImage: NetworkImage(_userData!['logo']),
                    )
                  : CircleAvatar(
                      backgroundColor: Colors.white,
                      child: Text(
                        (_userData?['name'] ?? 'C')[0].toUpperCase(),
                        style: TextStyle(color: Colors.lightBlue),
                      ),
                    ),
            ),
            ListTile(
              leading: Icon(Icons.person_outline, color: Colors.lightBlue),
              title: Text("Nom : ${_userData?['name'] ?? ''}"),
            ),
            ListTile(
              leading: Icon(Icons.email_outlined, color: Colors.lightBlue),
              title: Text(
                "Email : ${FirebaseAuth.instance.currentUser?.email ?? ''}",
              ),
            ),
            if (_userData?['creation_date'] != null)
              ListTile(
                leading: Icon(Icons.calendar_today, color: Colors.lightBlue),
                title: Text(
                  "Date de création : ${(_userData!['creation_date'] as Timestamp).toDate().toString().split(' ')[0]}",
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

      body: FadeTransition(
        opacity: _fadeAnimation,
        child: IndexedStack(index: _selectedIndex, children: _buildScreens()),
      ),

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        backgroundColor: Colors.lightBlue[50],
        selectedItemColor: Colors.lightBlue[800],
        unselectedItemColor: Colors.grey[600],
        selectedLabelStyle: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
        unselectedLabelStyle: TextStyle(fontSize: 10),
        type: BottomNavigationBarType.fixed,
        elevation: 10,
        items: [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined, size: 28),
            activeIcon: Icon(Icons.home, size: 32),
            label: 'Accueil',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.store_outlined, size: 28),
            activeIcon: Icon(Icons.store, size: 32),
            label: 'Boutiques',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.list_outlined, size: 28),
            activeIcon: Icon(Icons.list, size: 32),
            label: 'Produits',
          ),
          BottomNavigationBarItem(
            icon: ValueListenableBuilder<int>(
              valueListenable: CartManager.cartCountNotifier,
              builder: (context, count, child) {
                return Stack(
                  children: [
                    Icon(Icons.shopping_cart_outlined, size: 28),
                    if (count > 0)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          padding: EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          constraints: BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          child: Center(
                            child: Text(
                              '$count',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            activeIcon: ValueListenableBuilder<int>(
              valueListenable: CartManager.cartCountNotifier,
              builder: (context, count, child) {
                return Stack(
                  children: [
                    Icon(Icons.shopping_cart, size: 32),
                    if (count > 0)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          padding: EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          constraints: BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          child: Center(
                            child: Text(
                              '$count',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            label: 'Panier',
          ),
        ],
      ),
    );
  }
}
