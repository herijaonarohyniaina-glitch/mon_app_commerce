class Product {
  String id;
  String name;
  String description;
  double price;
  String logoUrl;
  bool available;
  String shopId;
  String ownerId;

  Product({required this.id, required this.name, required this.description, required this.price, required this.logoUrl, required this.available, required this.shopId, required this.ownerId});

  factory Product.fromMap(String id, Map<String, dynamic> data) {
    return Product(
      id: id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      price: (data['price'] ?? 0.0).toDouble(),
      logoUrl: data['logoUrl'] ?? '',
      available: data['available'] ?? true,
      shopId: data['shopId'] ?? '',
      ownerId: data['ownerId'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
      'price': price,
      'logoUrl': logoUrl,
      'available': available,
      'shopId': shopId,
      'ownerId': ownerId,
    };
  }
}