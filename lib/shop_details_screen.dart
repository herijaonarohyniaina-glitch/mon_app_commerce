import 'package:flutter/material.dart';
import 'models/shop.dart';

class ShopDetailsScreen extends StatelessWidget {
  final Shop shop;

  const ShopDetailsScreen({super.key, required this.shop});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.black),
        titleTextStyle: TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.bold),
        title: Text(shop.name),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (shop.logoUrl.isNotEmpty)
              Center(
                child: Image.network(
                  shop.logoUrl,
                  height: 150,
                  width: 150,
                  fit: BoxFit.cover,
                ),
              ),
            SizedBox(height: 20),
            Text(
              'Nom de la boutique',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(shop.name, style: TextStyle(fontSize: 16)),
            SizedBox(height: 10),
            Text(
              'Description',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(shop.description, style: TextStyle(fontSize: 16)),
            SizedBox(height: 10),
            Text(
              'Catégorie',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(shop.category, style: TextStyle(fontSize: 16)),
            SizedBox(height: 10),
            Text(
              'Localisation',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(shop.location, style: TextStyle(fontSize: 16)),
            SizedBox(height: 10),
            Text(
              'Heures d\'ouverture',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(shop.hours, style: TextStyle(fontSize: 16)),
          ],
        ),
      ),
    );
  }
}