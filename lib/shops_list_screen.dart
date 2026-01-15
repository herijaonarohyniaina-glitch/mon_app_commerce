import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'shop_profile_screen.dart';
import 'shop_form.dart';
import 'shop_details_screen.dart';
import 'models/shop.dart';
import 'dart:async';

class ShopsListScreen extends StatefulWidget {
  @override
  _ShopsListScreenState createState() => _ShopsListScreenState();
}

class _ShopsListScreenState extends State<ShopsListScreen> {
  String _searchQuery = "";
  final TextEditingController _searchController = TextEditingController();

  void _editShop(String shopId) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          width: double.maxFinite,
          child: ShopForm(shopId: shopId),
        ),
      ),
    ).then((_) {
      setState(() {}); 
    });
  }

  void _deleteShop(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Confirmer'),
        content: Text('Déplacer cette boutique vers la corbeille ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text('Confirmer')),
        ],
      ),
    );
    if (confirm == true) {
      final shopDoc = await FirebaseFirestore.instance.collection('shops').doc(id).get();
      if (shopDoc.exists) {
        final data = shopDoc.data()!;
        await FirebaseFirestore.instance.collection('trash').add({
          'type': 'shop',
          'originalId': id,
          'data': data,
          'ownerId': FirebaseAuth.instance.currentUser?.uid,
          'deletedAt': Timestamp.now(),
        });
        await FirebaseFirestore.instance.collection('shops').doc(id).delete();
        _showSuccessDialog('Boutique déplacée vers la corbeille !');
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
        title: Text('Liste des Boutiques'),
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
                hintText: "Rechercher une boutique...",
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
              builder: (context, snapshot) {
                if (!snapshot.hasData) return Center(child: CircularProgressIndicator());
                var shops = snapshot.data!.docs.map((doc) => Shop.fromMap(doc.id, doc.data() as Map<String, dynamic>)).toList();
                
                if (_searchQuery.isNotEmpty) {
                  shops = shops.where((shop) => 
                    shop.name.toLowerCase().contains(_searchQuery) || 
                    shop.category.toLowerCase().contains(_searchQuery) ||
                    shop.location.toLowerCase().contains(_searchQuery)
                  ).toList();
                }

                return ListView.builder(
                  itemCount: shops.length,
                  itemBuilder: (context, index) {
                    final shop = shops[index];
                    return Card(
                      margin: EdgeInsets.all(8.0),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundImage: shop.logoUrl.isNotEmpty ? NetworkImage(shop.logoUrl) : null,
                          child: shop.logoUrl.isEmpty ? Icon(Icons.store) : null,
                        ),
                        title: Text(shop.name),
                        subtitle: Text('${shop.category} - ${shop.location}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(Icons.visibility, color: Colors.green),
                              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ShopDetailsScreen(shop: shop))),
                            ),
                            IconButton(
                              icon: Icon(Icons.edit, color: Colors.blue),
                              onPressed: () => _editShop(shop.id),
                            ),
                            IconButton(
                              icon: Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _deleteShop(shop.id),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ShopProfileScreen())),
        child: Icon(Icons.add),
      ),
    );
  }
}
