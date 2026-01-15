import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:async';

class TrashScreen extends StatefulWidget {
  @override
  _TrashScreenState createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> {
  final user = FirebaseAuth.instance.currentUser;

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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 50),
              SizedBox(height: 20),
              Text(message, style: TextStyle(fontSize: 16), textAlign: TextAlign.center),
            ],
          ),
        );
      },
    );
  }

  Future<void> _restoreItem(String trashId, String type, String originalId, Map<String, dynamic> data) async {
    try {
      String collection = '';
      if (type == 'shop') collection = 'shops';
      else if (type == 'product') collection = 'products';
      else if (type == 'order') collection = 'orders';

      if (collection.isNotEmpty) {
        await FirebaseFirestore.instance.collection(collection).doc(originalId).set(data);
        await FirebaseFirestore.instance.collection('trash').doc(trashId).delete();
        _showSuccessDialog('Élément restauré avec succès !');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur lors de la restauration')));
    }
  }

  Future<void> _deletePermanently(String trashId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Suppression définitive'),
        content: Text('Voulez-vous supprimer cet élément définitivement ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text('Supprimer')),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseFirestore.instance.collection('trash').doc(trashId).delete();
      _showSuccessDialog('Élément supprimé définitivement !');
    }
  }

  String _getTypeLabel(String type) {
    if (type == 'shop') return 'Boutique';
    if (type == 'product') return 'Produit';
    if (type == 'order') return 'Commande';
    return type;
  }

  IconData _getTypeIcon(String type) {
    if (type == 'shop') return Icons.store;
    if (type == 'product') return Icons.inventory_2;
    if (type == 'order') return Icons.shopping_cart;
    return Icons.delete;
  }

  @override
  Widget build(BuildContext context) {
    if (user == null) return Scaffold(body: Center(child: Text('Non connecté')));

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text('Corbeille'),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.black),
        titleTextStyle: TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.bold),
      ),
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.all(12),
            color: Colors.grey[100],
            width: double.infinity,
            child: Text(
              'Les éléments de la corbeille seront supprimés définitivement après 30 jours.',
              style: TextStyle(fontSize: 12, color: Colors.grey[700], fontStyle: FontStyle.italic),
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('trash')
                  .where('ownerId', isEqualTo: user!.uid)
                  .orderBy('deletedAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) return Center(child: Text('Une erreur est survenue'));
                if (snapshot.connectionState == ConnectionState.waiting) return Center(child: CircularProgressIndicator());

                if (snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.delete_outline, size: 80, color: Colors.grey[300]),
                        SizedBox(height: 16),
                        Text('La corbeille est vide', style: TextStyle(color: Colors.grey, fontSize: 16)),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  itemCount: snapshot.data!.docs.length,
                  separatorBuilder: (context, index) => Divider(height: 1, indent: 70),
                  itemBuilder: (context, index) {
                    final doc = snapshot.data!.docs[index];
                    final data = doc.data() as Map<String, dynamic>;
                    final itemData = data['data'] as Map<String, dynamic>;
                    final type = data['type'] as String;
                    final deletedAt = (data['deletedAt'] as Timestamp).toDate();
                    final name = itemData['name'] ?? (type == 'order' ? 'Commande #${index + 1}' : 'Élément sans nom');
                    
                    String? imageUrl;
                    if (type == 'shop' || type == 'product') {
                      imageUrl = itemData['logoUrl'];
                    } else if (type == 'order') {
                      // Pour les commandes, on peut essayer d'afficher l'image du premier produit si disponible
                      final products = itemData['products'] as List<dynamic>?;
                      if (products != null && products.isNotEmpty) {
                        // Note: Ici on suppose que les données de la commande dans la corbeille 
                        // ne contiennent pas forcément l'URL, on l'affichera via un FutureBuilder si besoin
                        // Mais pour la simplicité et la performance, on utilise une icône par défaut si non trouvé
                      }
                    }

                    return ListTile(
                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      leading: type == 'order' 
                        ? FutureBuilder<DocumentSnapshot>(
                            future: FirebaseFirestore.instance.collection('products').doc((itemData['products'] as List)[0]['productId']).get(),
                            builder: (context, prodSnap) {
                              String? orderImg;
                              if (prodSnap.hasData && prodSnap.data!.exists) {
                                orderImg = (prodSnap.data!.data() as Map<String, dynamic>)['logoUrl'];
                              }
                              return CircleAvatar(
                                backgroundColor: Colors.grey[200],
                                backgroundImage: (orderImg != null && orderImg.isNotEmpty) ? NetworkImage(orderImg) : null,
                                child: (orderImg == null || orderImg.isEmpty) ? Icon(_getTypeIcon(type), color: Colors.grey[700]) : null,
                              );
                            },
                          )
                        : CircleAvatar(
                            backgroundColor: Colors.grey[200],
                            backgroundImage: (imageUrl != null && imageUrl.isNotEmpty) ? NetworkImage(imageUrl) : null,
                            child: (imageUrl == null || imageUrl.isEmpty) ? Icon(_getTypeIcon(type), color: Colors.grey[700]) : null,
                          ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${deletedAt.day}/${deletedAt.month}',
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_getTypeLabel(type), style: TextStyle(color: Colors.blue, fontSize: 12)),
                          SizedBox(height: 4),
                          Row(
                            children: [
                              TextButton.icon(
                                icon: Icon(Icons.restore, size: 16, color: Colors.green),
                                label: Text('Restaurer', style: TextStyle(color: Colors.green, fontSize: 12)),
                                onPressed: () => _restoreItem(doc.id, type, data['originalId'], itemData),
                              ),
                              TextButton.icon(
                                icon: Icon(Icons.delete_forever, size: 16, color: Colors.red),
                                label: Text('Supprimer', style: TextStyle(color: Colors.red, fontSize: 12)),
                                onPressed: () => _deletePermanently(doc.id),
                              ),
                            ],
                          ),
                        ],
                      ),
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
