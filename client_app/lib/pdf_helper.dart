import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';

class PdfHelper {
  static Future<void> generateOrderPdf(
    Map<String, dynamic> orderData,
    List<Map<String, dynamic>> productDetails,
  ) async {
    final pdf = pw.Document();
    final date = (orderData['date'] != null)
        ? (orderData['date'] as dynamic).toDate()
        : DateTime.now();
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
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (logoBytes != null)
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.start,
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
                          'FACTURE / PREUVE D\'ACHAT',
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
                  'FACTURE / PREUVE D\'ACHAT',
                  style: pw.TextStyle(
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 10),
                pw.Text('Statut: $displayStatus'),
              ],
              pw.SizedBox(height: 10),
              pw.Text('Date: ${DateFormat('dd/MM/yyyy HH:mm').format(date)}'),
              pw.Text('Commande ID: ${orderData['id'] ?? 'N/A'}'),
              pw.Divider(),
              pw.SizedBox(height: 20),
              pw.Table.fromTextArray(
                headers: ['Produit', 'Prix Unitaire', 'Quantité', 'Total'],
                data: productDetails
                    .map(
                      (p) => [
                        p['name'],
                        '${p['price']} Ar',
                        p['quantity'].toString(),
                        '${(p['price'] * p['quantity']).toStringAsFixed(0)} Ar',
                      ],
                    )
                    .toList(),
              ),
              pw.SizedBox(height: 20),
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text(
                  'TOTAL: ${total.toStringAsFixed(0)} Ariary',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.Spacer(),
              pw.Center(child: pw.Text('Merci pour votre achat !')),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
  }

  static Future<void> generateCartPdf(List<dynamic> cartItems) async {
    final pdf = pw.Document();
    double total = cartItems.fold(0, (sum, item) => sum + (item.price ?? 0));

    Uint8List? logoBytes;
    try {
      final bd = await rootBundle.load('assets/rsstudio.png');
      logoBytes = bd.buffer.asUint8List();
    } catch (e) {
      logoBytes = null;
    }

    pdf.addPage(
      pw.Page(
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
                    pw.Text(
                      'LISTE DE MON PANIER',
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                )
              else
                pw.Text(
                  'LISTE DE MON PANIER',
                  style: pw.TextStyle(
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              pw.SizedBox(height: 10),
              pw.Text(
                'Date: ${DateFormat('dd/MM/yyyy').format(DateTime.now())}',
              ),
              pw.Divider(),
              pw.SizedBox(height: 20),
              pw.Table.fromTextArray(
                headers: ['Produit', 'Prix'],
                data: cartItems
                    .map((item) => [item.name, '${item.price} Ar'])
                    .toList(),
              ),
              pw.SizedBox(height: 20),
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text(
                  'TOTAL ESTIMÉ: ${total.toStringAsFixed(0)} Ar',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
  }
}
