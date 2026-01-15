class Shop {
  String id;
  String name;
  String description;
  String category;
  String logoUrl;
  String location;
  String hours;
  String ownerId;

  Shop({required this.id, required this.name, required this.description, required this.category, required this.logoUrl, required this.location, required this.hours, required this.ownerId});

  factory Shop.fromMap(String id, Map<String, dynamic> data) {
    return Shop(
      id: id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      category: data['category'] ?? '',
      logoUrl: data['logoUrl'] ?? '',
      location: data['location'] ?? '',
      hours: data['hours'] ?? '',
      ownerId: data['ownerId'] ?? '',
    );
  }
}