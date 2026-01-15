import 'package:flutter/material.dart';
import 'models/product.dart';
import 'models/shop.dart';

class ProductDetailsScreen extends StatelessWidget {
  final Product product;
  final Shop? shop; // Optional, to show shop name

  const ProductDetailsScreen({super.key, required this.product, this.shop});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.black),
        titleTextStyle: TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.bold),
        title: Text(product.name),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (product.logoUrl.isNotEmpty)
              Center(
                child: Image.network(
                  product.logoUrl,
                  height: 150,
                  width: 150,
                  fit: BoxFit.cover,
                ),
              ),
            SizedBox(height: 20),
            Text(
              'Nom du produit',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(product.name, style: TextStyle(fontSize: 16)),
            SizedBox(height: 10),
            Text(
              'Description',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(product.description, style: TextStyle(fontSize: 16)),
            SizedBox(height: 10),
            Text(
              'Prix',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text('${product.price} Ariary', style: TextStyle(fontSize: 16)),
            SizedBox(height: 10),
            Text(
              'Disponible',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(product.available ? 'Oui' : 'Non', style: TextStyle(fontSize: 16)),
            if (shop != null) ...[
              SizedBox(height: 10),
              Text(
                'Boutique',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Text(shop!.name, style: TextStyle(fontSize: 16)),
            ],
          ],
        ),
      ),
    );
  }
}