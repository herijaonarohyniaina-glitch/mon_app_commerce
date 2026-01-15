import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/shop.dart';
import 'shop_details_screen.dart';

class ShopsListScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Boutiques')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('shops').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(child: Text('Aucune boutique trouvée.'));
          }
          final shops = snapshot.data!.docs.map((doc) => Shop.fromMap(doc.id, doc.data() as Map<String, dynamic>)).toList();
          return ListView.builder(
            itemCount: shops.length,
            itemBuilder: (context, index) {
              final shop = shops[index];
              return Card(
                margin: EdgeInsets.all(8.0),
                child: ListTile(
                  leading: shop.logoUrl.isNotEmpty
                      ? Image.network(shop.logoUrl, width: 50, height: 50, fit: BoxFit.cover)
                      : Icon(Icons.store, size: 50),
                  title: Text(shop.name),
                  subtitle: Text('${shop.category} - ${shop.location}'),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => ShopDetailsScreen(shop: shop)),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}