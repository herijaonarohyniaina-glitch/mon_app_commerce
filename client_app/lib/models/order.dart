import 'package:cloud_firestore/cloud_firestore.dart';

class Order {
  String id;
  String clientId;
  List<Map<String, dynamic>> products; // list of {'productId': '', 'quantity': 1, 'price': 0.0}
  double total;
  String status; // e.g., 'pending', 'confirmed', 'delivered'
  DateTime date;

  Order({required this.id, required this.clientId, required this.products, required this.total, required this.status, required this.date});

  factory Order.fromMap(String id, Map<String, dynamic> data) {
    return Order(
      id: id,
      clientId: data['clientId'] ?? '',
      products: List<Map<String, dynamic>>.from(data['products'] ?? []),
      total: (data['total'] ?? 0.0).toDouble(),
      status: data['status'] ?? 'pending',
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'clientId': clientId,
      'products': products,
      'total': total,
      'status': status,
      'date': Timestamp.fromDate(date),
    };
  }
}