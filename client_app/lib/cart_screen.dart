import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/product.dart';
import 'cart_manager.dart';
import 'dart:async';
import 'pdf_helper.dart';

class CartScreen extends StatefulWidget {
  final List<Product> cartItems;

  CartScreen({Key? key, required this.cartItems}) : super(key: key);

  @override
  _CartScreenState createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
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

  void _placeOrder() async {
    double total = CartManager.cartItems.fold<double>(
      0.0,
      (acc, item) => acc + item.price,
    );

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

      List<Map<String, dynamic>> products = CartManager.cartItems
          .map((p) => {'productId': p.id, 'quantity': 1, 'price': p.price})
          .toList();

      Map<String, dynamic> orderData = {
        'clientId': user.uid,
        'products': products,
        'total': total,
        'status': 'pending',
        'date': Timestamp.fromDate(DateTime.now()),
      };

      await FirebaseFirestore.instance.collection('orders').add(orderData);

      setState(() {
        CartManager.clear();
      });
      _showSuccessPopup('Commande passée avec succès !');
      Timer(Duration(seconds: 3), () {
        if (mounted) Navigator.pop(context);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text('Panier'),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.black),
        titleTextStyle: TextStyle(
          color: Colors.black,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: CartManager.cartCountNotifier,
        builder: (context, cartCount, child) {
          if (CartManager.cartItems.isEmpty) {
            return Center(child: Text('Votre panier est vide.'));
          }
          double total = CartManager.cartItems.fold<double>(
            0.0,
            (acc, item) => acc + item.price,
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
                        onPressed: () {
                          setState(() {
                            CartManager.removeItem(index);
                          });
                        },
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
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 10),
                    ElevatedButton(
                      onPressed: _placeOrder,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.shopping_cart),
                          SizedBox(width: 8),
                          Text('Passer la Commande'),
                        ],
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.lightBlue,
                        minimumSize: Size(double.infinity, 50),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          await PdfHelper.generateCartPdf(
                            CartManager.cartItems,
                          );
                          _showSuccessPopup('PDF du panier généré');
                        } catch (e) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Erreur génération PDF')),
                          );
                        }
                      },
                      icon: Icon(Icons.share, color: Colors.blue),
                      label: Text('Partager en PDF'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: Size(double.infinity, 48),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
