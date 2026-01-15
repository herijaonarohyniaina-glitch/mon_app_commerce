import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'product_form.dart';
import 'product_details_screen.dart';
import 'models/product.dart';
import 'models/shop.dart';
import 'dart:async';

class ProductManagementScreen extends StatefulWidget {
  @override
  _ProductManagementScreenState createState() => _ProductManagementScreenState();
}

class _ProductManagementScreenState extends State<ProductManagementScreen> {
  String _searchQuery = "";
  final TextEditingController _searchController = TextEditingController();

  void _editProduct(String productId) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          width: double.maxFinite,
          child: ProductForm(productId: productId),
        ),
      ),
    ).then((_) {
      setState(() {}); 
    });
  }

  void _deleteProduct(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Confirmer'),
        content: Text('Déplacer ce produit vers la corbeille ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text('Confirmer')),
        ],
      ),
    );
    if (confirm == true) {
      final productDoc = await FirebaseFirestore.instance.collection('products').doc(id).get();
      if (productDoc.exists) {
        final data = productDoc.data()!;
        await FirebaseFirestore.instance.collection('trash').add({
          'type': 'product',
          'originalId': id,
          'data': data,
          'ownerId': FirebaseAuth.instance.currentUser?.uid,
          'deletedAt': Timestamp.now(),
        });
        await FirebaseFirestore.instance.collection('products').doc(id).delete();
        _showSuccessDialog('Produit déplacé vers la corbeille !');
      }
    }
  }

  void _showSuccessDialog(String message) {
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
              Text(message, style: TextStyle(fontSize: 16), textAlign: TextAlign.center),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return Center(child: Text('Non connecté'));

    return Scaffold(
      appBar: AppBar(
        title: Text('Gestion des Produits'),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.black),
        titleTextStyle: TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.bold),
      ),
      backgroundColor: Colors.white,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _searchQuery = value.toLowerCase()),
              decoration: InputDecoration(
                hintText: "Rechercher un produit...",
                prefixIcon: Icon(Icons.search, color: Colors.blue),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear, color: Colors.grey),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = "");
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
              stream: FirebaseFirestore.instance.collection('shops').where('ownerId', isEqualTo: user.uid).snapshots(),
              builder: (context, shopSnapshot) {
                if (!shopSnapshot.hasData) return Center(child: CircularProgressIndicator());
                final activeShopIds = shopSnapshot.data!.docs.map((doc) => doc.id).toSet();

                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance.collection('products').where('ownerId', isEqualTo: user.uid).snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) return Center(child: CircularProgressIndicator());
                    
                    var products = snapshot.data!.docs.where((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      return activeShopIds.contains(data['shopId']);
                    }).map((doc) => Product.fromMap(doc.id, doc.data() as Map<String, dynamic>)).toList();

                    if (_searchQuery.isNotEmpty) {
                      products = products.where((product) => 
                        product.name.toLowerCase().contains(_searchQuery) || 
                        product.description.toLowerCase().contains(_searchQuery)
                      ).toList();
                    }

                    if (products.isEmpty) return Center(child: Text('Aucun produit trouvé.'));

                    return ListView.builder(
                      itemCount: products.length,
                      itemBuilder: (context, index) {
                        final product = products[index];
                        return Card(
                          margin: EdgeInsets.all(8.0),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundImage: product.logoUrl.isNotEmpty ? NetworkImage(product.logoUrl) : null,
                              child: product.logoUrl.isEmpty ? Icon(Icons.inventory) : null,
                            ),
                            title: Text(product.name),
                            subtitle: Text('${product.price} Ariary - ${product.available ? 'Disponible' : 'Indisponible'}'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: Icon(Icons.visibility, color: Colors.green),
                                  onPressed: () async {
                                    Shop? shop;
                                    if (product.shopId.isNotEmpty) {
                                      final shopDoc = await FirebaseFirestore.instance.collection('shops').doc(product.shopId).get();
                                      if (shopDoc.exists) {
                                        shop = Shop.fromMap(shopDoc.id, shopDoc.data()!);
                                      }
                                    }
                                    Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailsScreen(product: product, shop: shop)));
                                  },
                                ),
                                IconButton(
                                  icon: Icon(Icons.edit, color: Colors.blue),
                                  onPressed: () => _editProduct(product.id),
                                ),
                                IconButton(
                                  icon: Icon(Icons.delete, color: Colors.red),
                                  onPressed: () => _deleteProduct(product.id),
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
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            iconTheme: IconThemeData(color: Colors.black),
            titleTextStyle: TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.bold),
            leading: IconButton(
              icon: Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Text('Ajouter Produit'),
          ),
          body: Padding(
            padding: EdgeInsets.all(8.0),
            child: Center(
              child: Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                elevation: 10,
                child: Container(
                  width: double.maxFinite,
                  padding: EdgeInsets.all(16.0),
                  child: ProductForm(),
                ),
              ),
            ),
          ),
        ))).then((_) => setState(() {})),
        child: Icon(Icons.add),
      ),
    );
  }
}
