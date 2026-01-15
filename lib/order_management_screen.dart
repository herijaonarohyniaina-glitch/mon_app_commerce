import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'pdf_helper.dart';

// --- MODÈLE DE DONNÉES ---
class Order {
  String id;
  String clientId;
  String? clientIP;
  List<Map<String, dynamic>> products;
  double total;
  String status;
  DateTime date;

  Order({
    required this.id,
    required this.clientId,
    this.clientIP,
    required this.products,
    required this.total,
    required this.status,
    required this.date,
  });

  factory Order.fromMap(String id, Map<String, dynamic> data) {
    return Order(
      id: id,
      clientId: data['clientId'] ?? '',
      clientIP: data['clientIP'],
      products: List<Map<String, dynamic>>.from(data['products'] ?? []),
      total: (data['total'] ?? 0.0).toDouble(),
      status: data['status'] ?? 'pending',
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

class OrderManagementScreen extends StatefulWidget {
  @override
  _OrderManagementScreenState createState() => _OrderManagementScreenState();
}

class _OrderManagementScreenState extends State<OrderManagementScreen> {
  String _searchQuery = "";
  final TextEditingController _searchController = TextEditingController();
  int _currentPage = 0;
  final int _ordersPerPage = 4;

  void _showSuccessDialog(String message) {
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

  Future<Map<String, dynamic>> _getOrderDetails(Order order) async {
    String clientName = 'Inconnu';
    try {
      final clientDoc = await FirebaseFirestore.instance
          .collection('clients')
          .doc(order.clientId)
          .get();
      if (clientDoc.exists) {
        clientName = clientDoc.data()?['name'] ?? 'Inconnu';
      }
    } catch (e) {
      debugPrint("Erreur client: $e");
    }

    List<Map<String, dynamic>> productDetails = [];
    for (var p in order.products) {
      try {
        final productDoc = await FirebaseFirestore.instance
            .collection('products')
            .doc(p['productId'])
            .get();
        if (productDoc.exists) {
          final data = productDoc.data();
          productDetails.add({
            'name': data?['name'] ?? 'Produit inconnu',
            'description': data?['description'] ?? 'Aucune description',
            'logoUrl': data?['logoUrl'] ?? '',
            'quantity': p['quantity'],
            'price': ((p['price'] ?? data?['price'] ?? 0) as num).toDouble(),
          });
        } else {
          productDetails.add({
            'name': 'Produit inconnu',
            'description': '-',
            'logoUrl': '',
            'quantity': p['quantity'],
            'price': ((p['price'] ?? 0) as num).toDouble(),
          });
        }
      } catch (e) {
        productDetails.add({
          'name': 'Erreur',
          'description': 'Erreur réseau',
          'imageUrl': '',
          'quantity': p['quantity'],
        });
      }
    }

    return {'clientName': clientName, 'productDetails': productDetails};
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'pending':
        return 'En attente';
      case 'in_progress':
        return 'En cours';
      case 'accepted':
        return 'Acceptée';
      case 'completed':
        return 'Terminée';
      case 'location':
        return 'Localisation';
      default:
        return status;
    }
  }

  void _updateStatus(Order order, String status) async {
    if (status == 'location') {
      await _openClientLocation(order);
      return;
    }
    try {
      await FirebaseFirestore.instance
          .collection('orders')
          .doc(order.id)
          .update({'status': status});
      _showSuccessDialog('Statut mis à jour : ${_getStatusText(status)}');
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Erreur lors de la mise à jour')));
    }
  }

  Future<void> _openClientLocation(Order order) async {
    String? clientIp = order.clientIP;

    // If no IP on the order, try to read possible IP or coordinates from the client document
    Map<String, dynamic>? clientData;
    if (clientIp == null) {
      try {
        final clientDoc = await FirebaseFirestore.instance
            .collection('clients')
            .doc(order.clientId)
            .get();
        if (clientDoc.exists) {
          clientData = clientDoc.data();
          clientIp =
              clientData?['ip'] as String? ??
              clientData?['clientIP'] as String? ??
              clientData?['lastIP'] as String? ??
              clientData?['ipAddress'] as String?;
        }
      } catch (e) {
        debugPrint('Erreur lecture client pour IP: $e');
      }
    }

    // If client doc contains direct coordinates, use them
    double? latFromClient;
    double? lonFromClient;
    if (clientData != null) {
      final maybeLat =
          clientData['latitude'] ??
          clientData['lat'] ??
          clientData['location_lat'];
      final maybeLon =
          clientData['longitude'] ??
          clientData['lon'] ??
          clientData['location_lon'];
      if (maybeLat != null && maybeLon != null) {
        latFromClient = (maybeLat is num)
            ? maybeLat.toDouble()
            : double.tryParse(maybeLat.toString());
        lonFromClient = (maybeLon is num)
            ? maybeLon.toDouble()
            : double.tryParse(maybeLon.toString());
      }
    }

    try {
      if (latFromClient != null && lonFromClient != null) {
        final url = Uri.parse(
          'https://www.google.com/maps/search/?api=1&query=$latFromClient,$lonFromClient',
        );
        if (await canLaunchUrl(url)) {
          await launchUrl(url, mode: LaunchMode.externalApplication);
          return;
        }
      }

      if (clientIp != null) {
        final response = await http.get(
          Uri.parse('https://ipapi.co/$clientIp/json/'),
        );
        if (response.statusCode == 200) {
          final data = json.decode(response.body) as Map<String, dynamic>;
          final lat = data['latitude'];
          final lon = data['longitude'];
          if (lat != null && lon != null) {
            final url = Uri.parse(
              'https://www.google.com/maps/search/?api=1&query=$lat,$lon',
            );
            if (await canLaunchUrl(url)) {
              await launchUrl(url, mode: LaunchMode.externalApplication);
              return;
            }
          }
          // If ipapi returns city or region, use that as fallback search
          final city = data['city'] as String?;
          final region = data['region'] as String?;
          final country = data['country_name'] as String?;
          final addressParts = [
            if (city != null) city,
            if (region != null) region,
            if (country != null) country,
          ];
          if (addressParts.isNotEmpty) {
            final query = Uri.encodeComponent(addressParts.join(', '));
            final url = Uri.parse(
              'https://www.google.com/maps/search/?api=1&query=$query',
            );
            if (await canLaunchUrl(url)) {
              await launchUrl(url, mode: LaunchMode.externalApplication);
              return;
            }
          }
        }
      }

      // As a last fallback, try an address field from client data
      if (clientData != null) {
        final address =
            clientData['address'] as String? ??
            clientData['fullAddress'] as String?;
        if (address != null && address.isNotEmpty) {
          final query = Uri.encodeComponent(address);
          final url = Uri.parse(
            'https://www.google.com/maps/search/?api=1&query=$query',
          );
          if (await canLaunchUrl(url)) {
            await launchUrl(url, mode: LaunchMode.externalApplication);
            return;
          }
        }
      }

      // If we reach here, we could not open maps with any data
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Localisation indisponible pour ce client.')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur lors de la localisation: $e')),
      );
    }
  }

  void _sendMessage(Order order) async {
    String statusMsg = "";
    switch (order.status) {
      case 'pending':
        statusMsg = "Votre commande est en attente de validation.";
        break;
      case 'in_progress':
        statusMsg = "Votre commande est en cours de préparation.";
        break;
      case 'accepted':
        statusMsg = "Votre commande a été acceptée.";
        break;
      case 'completed':
        statusMsg = "Votre commande a été livrée avec succès.";
        break;
      default:
        statusMsg = "Mise à jour de votre commande.";
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Confirmer l\'envoi'),
        content: Text('Envoyer ce message au client ?\n\n"$statusMsg"'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Envoyer'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await FirebaseFirestore.instance.collection('notifications').add({
          'clientId': order.clientId,
          'orderId': order.id,
          'message': statusMsg,
          'status': order.status,
          'isRead': false,
          'timestamp': Timestamp.now(),
        });
        _showSuccessDialog('Message envoyé avec succès !');
      } catch (e) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Erreur d\'envoi')));
      }
    }
  }

  void _deleteOrder(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Confirmer'),
        content: Text('Déplacer cette commande vers la corbeille ?'),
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
      final orderDoc = await FirebaseFirestore.instance
          .collection('orders')
          .doc(id)
          .get();
      if (orderDoc.exists) {
        final data = orderDoc.data()!;
        await FirebaseFirestore.instance.collection('trash').add({
          'type': 'order',
          'originalId': id,
          'data': data,
          'ownerId': FirebaseAuth.instance.currentUser?.uid,
          'deletedAt': Timestamp.now(),
        });
        await FirebaseFirestore.instance.collection('orders').doc(id).delete();
        _showSuccessDialog('Commande déplacée vers la corbeille !');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null)
      return Scaffold(body: Center(child: Text('Non connecté')));

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text('Gestion Commandes'),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.black),
        titleTextStyle: TextStyle(
          color: Colors.black,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 8.0,
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() {
                _searchQuery = value.toLowerCase();
                _currentPage = 0; // Reset pagination on search
              }),
              decoration: InputDecoration(
                hintText: "Rechercher une commande...",
                prefixIcon: Icon(Icons.search, color: Colors.blue),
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
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('shops')
                  .where('ownerId', isEqualTo: user.uid)
                  .snapshots(),
              builder: (context, shopSnapshot) {
                if (!shopSnapshot.hasData)
                  return Center(child: CircularProgressIndicator());
                final activeShopIds = shopSnapshot.data!.docs
                    .map((doc) => doc.id)
                    .toSet();

                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('products')
                      .where('ownerId', isEqualTo: user.uid)
                      .snapshots(),
                  builder: (context, productSnapshot) {
                    if (!productSnapshot.hasData)
                      return Center(child: CircularProgressIndicator());

                    final activeProductIds = productSnapshot.data!.docs
                        .where((doc) {
                          final data = doc.data() as Map<String, dynamic>;
                          return activeShopIds.contains(data['shopId']);
                        })
                        .map((doc) => doc.id)
                        .toList();

                    return StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('orders')
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (snapshot.hasError)
                          return Center(child: Text('Une erreur est survenue'));
                        if (!snapshot.hasData)
                          return Center(child: CircularProgressIndicator());

                        var allFilteredOrders = snapshot.data!.docs
                            .map((doc) {
                              return Order.fromMap(
                                doc.id,
                                doc.data() as Map<String, dynamic>,
                              );
                            })
                            .where((order) {
                              return order.products.any(
                                (p) =>
                                    activeProductIds.contains(p['productId']),
                              );
                            })
                            .toList();

                        if (allFilteredOrders.isEmpty)
                          return Center(child: Text('Aucune commande trouvée'));

                        final totalOrders = allFilteredOrders.length;
                        final totalPages = (totalOrders / _ordersPerPage)
                            .ceil();
                        final startIndex = _currentPage * _ordersPerPage;
                        final endIndex =
                            (startIndex + _ordersPerPage < totalOrders)
                            ? startIndex + _ordersPerPage
                            : totalOrders;
                        final displayedOrders = allFilteredOrders.sublist(
                          startIndex,
                          endIndex,
                        );

                        return Column(
                          children: [
                            Expanded(
                              child: ListView.builder(
                                itemCount: displayedOrders.length,
                                itemBuilder: (context, index) {
                                  final order = displayedOrders[index];
                                  final actualOrderIndex =
                                      startIndex + index + 1;

                                  return FutureBuilder<Map<String, dynamic>>(
                                    future: _getOrderDetails(order),
                                    builder: (context, detailSnapshot) {
                                      if (!detailSnapshot.hasData) {
                                        return Card(
                                          margin: EdgeInsets.all(8.0),
                                          child: Padding(
                                            padding: EdgeInsets.all(20.0),
                                            child: Center(
                                              child: LinearProgressIndicator(),
                                            ),
                                          ),
                                        );
                                      }

                                      final details = detailSnapshot.data!;
                                      final clientName = details['clientName'];
                                      final productDetails =
                                          details['productDetails']
                                              as List<Map<String, dynamic>>;

                                      if (_searchQuery.isNotEmpty &&
                                          !clientName.toLowerCase().contains(
                                            _searchQuery,
                                          )) {
                                        return SizedBox.shrink();
                                      }

                                      return Card(
                                        margin: EdgeInsets.all(8.0),
                                        elevation: 5,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            15,
                                          ),
                                        ),
                                        child: Padding(
                                          padding: EdgeInsets.all(16.0),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Text(
                                                    'Commande #$actualOrderIndex',
                                                    style: TextStyle(
                                                      fontSize: 18,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                  Text(
                                                    '${order.date.day}/${order.date.month}/${order.date.year}',
                                                    style: TextStyle(
                                                      color: Colors.grey,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              Divider(),
                                              Text(
                                                'Client: $clientName',
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                              SizedBox(height: 12),
                                              Text(
                                                'Produits:',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),

                                              ...productDetails
                                                  .map(
                                                    (p) => Padding(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            vertical: 8.0,
                                                          ),
                                                      child: Row(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Container(
                                                            width: 60,
                                                            height: 60,
                                                            decoration:
                                                                BoxDecoration(
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        8,
                                                                      ),
                                                                  color: Colors
                                                                      .grey[200],
                                                                ),
                                                            child: ClipRRect(
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    8,
                                                                  ),
                                                              child:
                                                                  p['logoUrl'] !=
                                                                      ''
                                                                  ? Image.network(
                                                                      p['logoUrl'],
                                                                      fit: BoxFit
                                                                          .cover,
                                                                      errorBuilder:
                                                                          (
                                                                            context,
                                                                            error,
                                                                            stackTrace,
                                                                          ) => Icon(
                                                                            Icons.broken_image,
                                                                            color:
                                                                                Colors.grey,
                                                                          ),
                                                                    )
                                                                  : Icon(
                                                                      Icons
                                                                          .image,
                                                                      color: Colors
                                                                          .grey,
                                                                    ),
                                                            ),
                                                          ),
                                                          SizedBox(width: 12),
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                Text(
                                                                  '${p['name']} (x${p['quantity']})',
                                                                  style: TextStyle(
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                  ),
                                                                ),
                                                                Text(
                                                                  '${p['description']}',
                                                                  style: TextStyle(
                                                                    fontSize:
                                                                        13,
                                                                    color: Colors
                                                                        .grey[600],
                                                                    fontStyle:
                                                                        FontStyle
                                                                            .italic,
                                                                  ),
                                                                  maxLines: 2,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  )
                                                  .toList(),

                                              SizedBox(height: 12),
                                              Text(
                                                'Total: ${order.total.toStringAsFixed(0)} Ariary',
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.green,
                                                ),
                                              ),
                                              Divider(),
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  DropdownButton<String>(
                                                    value: order.status,
                                                    items:
                                                        [
                                                          'pending',
                                                          'in_progress',
                                                          'accepted',
                                                          'completed',
                                                          'location',
                                                        ].map((status) {
                                                          return DropdownMenuItem(
                                                            value: status,
                                                            child: Text(
                                                              _getStatusText(
                                                                status,
                                                              ),
                                                            ),
                                                          );
                                                        }).toList(),
                                                    onChanged: (value) {
                                                      if (value != null)
                                                        _updateStatus(
                                                          order,
                                                          value,
                                                        );
                                                    },
                                                  ),
                                                  Row(
                                                    children: [
                                                      IconButton(
                                                        icon: Icon(
                                                          Icons.picture_as_pdf,
                                                          color: Colors.blue,
                                                        ),
                                                        onPressed: () async {
                                                          try {
                                                            final orderMap = {
                                                              'id': order.id,
                                                              'clientId': order
                                                                  .clientId,
                                                              'date':
                                                                  order.date,
                                                              'total':
                                                                  order.total,
                                                              'status':
                                                                  order.status,
                                                            };
                                                            await PdfHelper.generateOrderPdf(
                                                              orderMap,
                                                              productDetails,
                                                            );
                                                            _showSuccessDialog(
                                                              'PDF généré',
                                                            );
                                                          } catch (e) {
                                                            ScaffoldMessenger.of(
                                                              context,
                                                            ).showSnackBar(
                                                              SnackBar(
                                                                content: Text(
                                                                  'Erreur génération PDF',
                                                                ),
                                                              ),
                                                            );
                                                          }
                                                        },
                                                      ),
                                                      IconButton(
                                                        icon: Icon(
                                                          Icons.message,
                                                          color: Colors.blue,
                                                        ),
                                                        onPressed: () =>
                                                            _sendMessage(order),
                                                      ),
                                                      IconButton(
                                                        icon: Icon(
                                                          Icons.delete,
                                                          color: Colors.red,
                                                        ),
                                                        onPressed: () =>
                                                            _deleteOrder(
                                                              order.id,
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                            ),
                            if (totalPages > 1)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10.0,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    IconButton(
                                      icon: Icon(
                                        Icons.arrow_back_ios,
                                        size: 18,
                                      ),
                                      onPressed: _currentPage > 0
                                          ? () => setState(() => _currentPage--)
                                          : null,
                                    ),
                                    Text(
                                      'Page ${_currentPage + 1} sur $totalPages',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    IconButton(
                                      icon: Icon(
                                        Icons.arrow_forward_ios,
                                        size: 18,
                                      ),
                                      onPressed: _currentPage < totalPages - 1
                                          ? () => setState(() => _currentPage++)
                                          : null,
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
