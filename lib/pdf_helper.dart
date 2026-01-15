import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;

class PdfHelper {
  static Future<void> generateOrderPdf(
    Map<String, dynamic> orderData,
    List<Map<String, dynamic>> productDetails,
  ) async {
    final pdf = pw.Document();
    final date = (orderData['date'] is DateTime)
        ? orderData['date'] as DateTime
        : (orderData['date'] as dynamic)?.toDate() ?? DateTime.now();
    final total = (orderData['total'] ?? 0.0).toDouble();
    final status = orderData['status'] ?? 'N/A';

    final Map<String, String> _statusMap = {
      'pending': 'En attente',
      'in_progress': 'En cours',
      'accepted': 'Acceptée',
      'completed': 'Terminée',
      'location': 'Localisation',
    };
    final displayStatus = _statusMap[status] ?? status;

    Uint8List? logoBytes;
    try {
      final bd = await rootBundle.load('assets/rsstudio.png');
      logoBytes = bd.buffer.asUint8List();
    } catch (e) {
      logoBytes = null;
    }

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.all(24),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (logoBytes != null)
                pw.Row(
                  children: [
                    pw.Container(
                      width: 80,
                      height: 80,
                      child: pw.Image(pw.MemoryImage(logoBytes)),
                    ),
                    pw.SizedBox(width: 12),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'FACTURE / COMMANDE',
                          style: pw.TextStyle(
                            fontSize: 20,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.Text('Statut: $displayStatus'),
                      ],
                    ),
                  ],
                )
              else ...[
                pw.Text(
                  'FACTURE / COMMANDE',
                  style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Text('Statut: $displayStatus'),
              ],
              pw.SizedBox(height: 8),
              pw.Text('Date: ${DateFormat('dd/MM/yyyy HH:mm').format(date)}'),
              pw.Text('Commande ID: ${orderData['id'] ?? 'N/A'}'),
              pw.SizedBox(height: 12),
              pw.Divider(),
              pw.SizedBox(height: 12),
              pw.Table.fromTextArray(
                headers: ['Produit', 'Prix', 'Quantité', 'Total'],
                data: productDetails.map((p) {
                  final price = ((p['price'] ?? 0) as num).toDouble();
                  final qty = (p['quantity'] ?? 0);
                  return [
                    p['name'] ?? '-',
                    '${price.toStringAsFixed(0)} Ar',
                    qty.toString(),
                    '${(price * qty).toStringAsFixed(0)} Ar',
                  ];
                }).toList(),
              ),
              pw.SizedBox(height: 18),
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text(
                  'TOTAL: ${total.toStringAsFixed(0)} Ariary',
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.Spacer(),
              pw.Center(child: pw.Text('Merci pour votre confiance !')),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
  }

  static Future<void> generateMonthlySalesReport(
    String ownerId,
    DateTime month,
  ) async {
    final pdf = pw.Document();
    final firstDay = DateTime(month.year, month.month, 1);
    final lastDay = DateTime(
      month.year,
      month.month + 1,
      1,
    ).subtract(Duration(days: 1));

    // Get shops for owner (not needed directly here)
    await FirebaseFirestore.instance
        .collection('shops')
        .where('ownerId', isEqualTo: ownerId)
        .get();

    // Get products for those shops
    final productsSnap = await FirebaseFirestore.instance
        .collection('products')
        .where('ownerId', isEqualTo: ownerId)
        .get();
    final productMap = <String, Map<String, dynamic>>{}; // id -> data
    for (var p in productsSnap.docs) {
      productMap[p.id] = p.data() as Map<String, dynamic>? ?? {};
    }

    // Query orders in month
    final ordersSnap = await FirebaseFirestore.instance
        .collection('orders')
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(firstDay))
        .where(
          'date',
          isLessThanOrEqualTo: Timestamp.fromDate(
            lastDay.add(Duration(days: 1)),
          ),
        )
        .get();

    double totalGains = 0;
    final Map<String, int> soldCounts = {}; // productId -> qty

    for (var o in ordersSnap.docs) {
      final data = o.data() as Map<String, dynamic>? ?? {};
      final products = List<Map<String, dynamic>>.from(data['products'] ?? []);
      for (var p in products) {
        final pid = p['productId'];
        final qty = (p['quantity'] ?? 0) as int;
        final price = ((p['price'] ?? productMap[pid]?['price'] ?? 0) as num)
            .toDouble();
        if (productMap.containsKey(pid)) {
          soldCounts[pid] = (soldCounts[pid] ?? 0) + qty;
          totalGains += price * qty;
        }
      }
    }

    final totalProductsSold = soldCounts.values.fold<int>(0, (a, b) => a + b);

    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              'Rapport de ventes - ${DateFormat('MMMM yyyy').format(month)}',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text('Total gains: ${totalGains.toStringAsFixed(0)} Ar'),
          pw.Text('Nombre de produits vendus: $totalProductsSold'),
          pw.SizedBox(height: 12),
          pw.Text(
            'Détails par produit:',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.Table.fromTextArray(
            headers: ['Produit', 'Quantité vendue', 'Prix unitaire'],
            data: soldCounts.entries.map((e) {
              final info = productMap[e.key];
              return [
                info?['name'] ?? e.key,
                e.value.toString(),
                '${(info?['price'] ?? 0).toStringAsFixed(0)} Ar',
              ];
            }).toList(),
          ),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
  }

  static Future<void> generateProductCatalog(String ownerId) async {
    final pdf = pw.Document();

    final productsSnap = await FirebaseFirestore.instance
        .collection('products')
        .where('ownerId', isEqualTo: ownerId)
        .get();
    final products = productsSnap.docs
        .map((d) => {'id': d.id, ...d.data() as Map<String, dynamic>? ?? {}})
        .toList();

    for (var p in products) {
      Uint8List? imageBytes;
      try {
        final imageUrl = p['logoUrl'] ?? '';
        if (imageUrl != '') {
          final resp = await http.get(Uri.parse(imageUrl));
          if (resp.statusCode == 200) imageBytes = resp.bodyBytes;
        }
      } catch (e) {
        imageBytes = null;
      }

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.all(24),
          build: (context) {
            return pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (imageBytes != null)
                  pw.Container(
                    width: 120,
                    height: 120,
                    child: pw.Image(pw.MemoryImage(imageBytes)),
                  )
                else
                  pw.Container(
                    width: 120,
                    height: 120,
                    color: PdfColors.grey300,
                    child: pw.Center(child: pw.Text('No image')),
                  ),
                pw.SizedBox(width: 12),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        p['name'] ?? 'Produit',
                        style: pw.TextStyle(
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 6),
                      pw.Text(p['description'] ?? '', maxLines: 4),
                      pw.Spacer(),
                      pw.Text(
                        'Prix: ${(p['price'] ?? 0).toStringAsFixed(0)} Ar',
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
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

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
  }
}
