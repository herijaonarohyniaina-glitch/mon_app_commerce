import 'package:flutter/material.dart';
import 'shop_form.dart';

class ShopProfileScreen extends StatelessWidget {
  final String? shopId;

  const ShopProfileScreen({super.key, this.shopId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
        title: Text('Profil Boutique'),
      ),
      body: Padding(
        padding: EdgeInsets.all(16.0),
        child: Center(
          child: Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            elevation: 10,
            child: Container(
              width: double.maxFinite,
              padding: EdgeInsets.all(16.0),
              child: ShopForm(shopId: shopId),
            ),
          ),
        ),
      ),
    );
  }
}