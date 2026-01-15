import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/shop.dart';
import '../models/product.dart';
import 'product_details_screen.dart';
import 'cart_manager.dart';
import 'dart:async';

class ShopDetailsScreen extends StatefulWidget {
  final Shop shop;

  ShopDetailsScreen({required this.shop});

  @override
  _ShopDetailsScreenState createState() => _ShopDetailsScreenState();
}

class _ShopDetailsScreenState extends State<ShopDetailsScreen> {
  Set<String> selectedProductIds = {};
  String _searchQuery = "";
  final TextEditingController _searchController = TextEditingController();

  void _showSuccessPopup(String message) {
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
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(widget.shop.name),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.black),
        titleTextStyle: TextStyle(
          color: Colors.black,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      body: ListView(
        // Utilisation de ListView pour éviter le bottom overflow lors de l'ouverture du clavier
        children: [
          // Shop info
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: widget.shop.logoUrl.isNotEmpty
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: Image.network(
                            widget.shop.logoUrl,
                            height: 200,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        )
                      : Container(
                          height: 200,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Icon(
                            Icons.store,
                            size: 100,
                            color: Colors.grey,
                          ),
                        ),
                ),
                SizedBox(height: 20),

                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.green[50],
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.store, size: 18, color: Colors.green[800]),
                      SizedBox(width: 5),
                      Text(
                        widget.shop.name,
                        style: TextStyle(
                          color: Colors.green[800],
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.category, size: 16, color: Colors.blue),
                    SizedBox(width: 5),
                    Text(
                      widget.shop.category,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.blue[700],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.location_on, size: 16, color: Colors.redAccent),
                    SizedBox(width: 5),
                    Text(
                      widget.shop.location,
                      style: TextStyle(fontSize: 14, color: Colors.grey[700]),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Text(
                  widget.shop.description,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.black87,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),

          // Search Bar for products
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 8.0,
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (value) =>
                  setState(() => _searchQuery = value.toLowerCase()),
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

          if (selectedProductIds.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 8.0,
              ),
              child: ElevatedButton.icon(
                onPressed: () async {
                  final snapshot = await FirebaseFirestore.instance
                      .collection('products')
                      .where('shopId', isEqualTo: widget.shop.id)
                      .get();
                  final products = snapshot.docs
                      .map(
                        (doc) => Product.fromMap(
                          doc.id,
                          doc.data() as Map<String, dynamic>? ?? {},
                        ),
                      )
                      .where((p) => selectedProductIds.contains(p.id))
                      .toList();

                  for (var prod in products) {
                    CartManager.addItem(prod);
                  }
                  int count = selectedProductIds.length;
                  setState(() => selectedProductIds.clear());
                  _showSuccessPopup('$count produits ajoutés au panier !');
                },
                icon: Icon(Icons.add_shopping_cart, color: Colors.white),
                label: Text(
                  'Ajouter sélectionnés au panier',
                  style: TextStyle(color: Colors.white),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.lightBlue,
                  minimumSize: Size(double.infinity, 45),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Produits",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          Divider(),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('products')
                .where('shopId', isEqualTo: widget.shop.id)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: CircularProgressIndicator(),
                  ),
                );
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Text('Aucun produit trouvé.'),
                  ),
                );
              }
              var products = snapshot.data!.docs
                  .map(
                    (doc) => Product.fromMap(
                      doc.id,
                      doc.data() as Map<String, dynamic>? ?? {},
                    ),
                  )
                  .toList();

              if (_searchQuery.isNotEmpty) {
                products = products
                    .where(
                      (p) =>
                          p.name.toLowerCase().contains(_searchQuery) ||
                          p.description.toLowerCase().contains(_searchQuery),
                    )
                    .toList();
              }

              return ListView.builder(
                shrinkWrap: true, // Important dans un ListView parent
                physics:
                    NeverScrollableScrollPhysics(), // Laisser le défilement au parent
                itemCount: products.length,
                itemBuilder: (context, index) {
                  final product = products[index];
                  final isSelected = selectedProductIds.contains(product.id);
                  return Card(
                    margin: EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 6.0,
                    ),
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: CheckboxListTile(
                      activeColor: Colors.lightBlue,
                      value: isSelected,
                      onChanged: product.available
                          ? (val) {
                              setState(() {
                                if (val == true) {
                                  selectedProductIds.add(product.id);
                                } else {
                                  selectedProductIds.remove(product.id);
                                }
                              });
                            }
                          : null,
                      title: Text(
                        product.name,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: product.available ? Colors.black : Colors.grey,
                        ),
                      ),
                      subtitle: Text(
                        '${product.price} Ar - ${product.available ? "Disponible" : "Non disponible"}',
                        style: TextStyle(
                          color: product.available
                              ? Colors.black54
                              : Colors.grey,
                        ),
                      ),
                      secondary: GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  ProductDetailsScreen(product: product),
                            ),
                          );
                        },
                        child: product.logoUrl.isNotEmpty
                            ? Opacity(
                                opacity: product.available ? 1.0 : 0.5,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(
                                    product.logoUrl,
                                    width: 50,
                                    height: 50,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              )
                            : Icon(
                                Icons.shopping_bag,
                                size: 40,
                                color: product.available
                                    ? Colors.grey
                                    : Colors.grey[300],
                              ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
