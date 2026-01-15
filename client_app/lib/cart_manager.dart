import 'package:flutter/material.dart';
import '../models/product.dart';

class CartManager {
  static List<Product> cartItems = [];
  static final ValueNotifier<int> cartCountNotifier = ValueNotifier<int>(0);
  static final ValueNotifier<int> messageCountNotifier = ValueNotifier<int>(0);

  static void addItem(Product product) {
    cartItems.add(product);
    cartCountNotifier.value = cartItems.length;
  }

  static void removeItem(int index) {
    if (index >= 0 && index < cartItems.length) {
      cartItems.removeAt(index);
      cartCountNotifier.value = cartItems.length;
    }
  }

  static void clear() {
    cartItems.clear();
    cartCountNotifier.value = 0;
  }

  static void updateMessageCount(int count) {
    messageCountNotifier.value = count;
  }
}
