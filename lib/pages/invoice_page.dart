import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dio/dio.dart';
import 'package:open_filex/open_filex.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:printing/printing.dart';
import '../widgets/custom_navbar.dart';
import '../widgets/custom_header.dart';
import '../api_client.dart'; // pastikan ada file ini untuk handle request API

class InvoicePage extends StatefulWidget {
  final int orderId;

  const InvoicePage({super.key, required this.orderId});

  @override
  State<InvoicePage> createState() => _InvoicePageState();
}

class _InvoicePageState extends State<InvoicePage> {
  Map<String, dynamic>? orderData;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchOrderData();
  }

  Future<void> fetchOrderData() async {
    try {
      final response = await ApiClient.dio.get('/orders/${widget.orderId}');
      setState(() {
        orderData = response.data;
        isLoading = false;
      });
    } catch (e) {
      debugPrint('❌ Gagal ambil data order: $e');
      setState(() => isLoading = false);
    }
  }

  Future<void> _generateInvoicePDF(BuildContext context) async {
    if (orderData == null) return;

    final pdf = pw.Document();
    final logoImage = pw.MemoryImage(
      (await rootBundle.load('assets/images/logo.png')).buffer.asUint8List(),
    );
    final ttdImage = pw.MemoryImage(
      (await rootBundle.load('assets/images/ttd_fake.png')).buffer.asUint8List(),
    );

    final items = orderData!['items'] as List;

    // Hitung subtotal manual
    final calculatedSubtotal = items.fold<double>(0, (sum, item) {
      final subtotal = double.tryParse(item['subtotal'].toString()) ?? 0;
      return sum + subtotal;
    });
    final shippingCost = double.tryParse(orderData!['shipping_cost'].toString()) ?? 0;
    final total = calculatedSubtotal + shippingCost;

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        build: (pw.Context context) {
          return pw.Container(
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              border: pw.Border.all(color: PdfColors.black, width: 1),
            ),
            padding: const pw.EdgeInsets.symmetric(horizontal: 24, vertical: 35),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // ✅ HEADER — disamakan strukturnya dengan invoice_page.dart
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 18),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Row(
                            children: [
                              pw.Image(logoImage, width: 48),
                              pw.SizedBox(width: 13),
                              pw.Text(
                                "ARIFTAMA TEKINDO",
                                style: pw.TextStyle(
                                  fontWeight: pw.FontWeight.normal,
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                          pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.end,
                            children: [
                              pw.Text(
                                "INVOICE",
                                style: pw.TextStyle(
                                  fontWeight: pw.FontWeight.bold,
                                  fontSize: 30,
                                  color: PdfColor.fromInt(0xFF4B2E05),
                                ),
                              ),
                              pw.Text(
                                DateFormat('yyyy-MM-dd').format(DateTime.now()),
                                style: pw.TextStyle(
                                  fontWeight: pw.FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 26),

                      // ✅ TO SECTION (Dari API)
                      pw.Text("To :", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
                      pw.SizedBox(height: 3),
                      pw.Text(orderData!['username'] ?? '-', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
                      pw.SizedBox(height: 3),
                      pw.Text(orderData!['shipping_address'] ?? '-', style: const pw.TextStyle(fontSize: 12)),
                      pw.SizedBox(height: 3),
                      pw.Text(orderData!['contact_phone'] ?? '-', style: const pw.TextStyle(fontSize: 12)),
                    ],
                  ),
                ),

                pw.SizedBox(height: 25),

                // 🔹 TABLE HEADER
                pw.Container(
                  color: PdfColor.fromInt(0xFF3E2B06),
                  padding: const pw.EdgeInsets.symmetric(vertical: 12, horizontal: 18),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      _pdfHeader("Items", 4),
                      _pdfHeader("Harga", 3),
                      _pdfHeader("Jumlah", 2),
                      _pdfHeader("Total", 3),
                    ],
                  ),
                ),
                pw.SizedBox(height: 0), //6

                // 🔹 ITEM ROWS
                ...items.map((item) => _pdfRow(
                  item['product_name'] ?? '-',
                  "Rp ${formatCurrency(item['price_at_time'])}",
                  item['quantity'].toString(),
                  "Rp ${formatCurrency(item['subtotal'])}",
                )),

                pw.SizedBox(height: 10),

                // 🔹 BAGIAN TOTAL
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      flex: 3,
                      child: pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 18),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text("Metode Pembayaran :", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
                            pw.Text(orderData!['payment_method'] ?? '-', style: const pw.TextStyle(fontSize: 12)),
                            pw.SizedBox(height: 12),
                            pw.Text("Kurir Pengiriman :", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
                            pw.Text(orderData!['shipping_method'] ?? '-', style: const pw.TextStyle(fontSize: 12)),
                            pw.Text(orderData!['tracking_number'] ?? '-', style: const pw.TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                    pw.Expanded(
                      flex: 4,
                      child: pw.Column(
                        children: [
                          pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 12),
                            child: pw.Row(
                              mainAxisAlignment: pw.MainAxisAlignment.end,
                              children: [
                                pw.Column(
                                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                                  children: [
                                    pw.Text("Sub Total :", style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(0xFF6B4E1D))),
                                    pw.SizedBox(height: 3),
                                    pw.Text("Biaya Pengiriman :", style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(0xFF6B4E1D))),
                                  ],
                                ),
                                pw.SizedBox(width: 8),
                                pw.Column(
                                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                                  children: [
                                    pw.Text("Rp ${formatCurrency(calculatedSubtotal)}", style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                                    pw.SizedBox(height: 2),
                                    pw.Text("Rp ${formatCurrency(shippingCost)}", style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          pw.SizedBox(height: 25),
                          pw.Container(
                            width: double.infinity,
                            color: PdfColor.fromInt(0xFF3E2B06),
                            padding: const pw.EdgeInsets.symmetric(vertical: 12, horizontal: 15),
                            child: pw.Center(
                              child: pw.Text(
                                "Total Pembayaran : Rp ${formatCurrency(total)}",
                                style: pw.TextStyle(
                                  color: PdfColors.white,
                                  fontSize: 12,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 20),

                // 🔹 SIGNATURE + TERIMA KASIH
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(left: 12),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Image(ttdImage, width: 80),
                          pw.SizedBox(height: 8),
                          pw.Text("Agung Prasetyo", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
                          pw.Text("Direktur Utama", style: const pw.TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                    pw.Text("Terima Kasih", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 18)),
                  ],
                ),
                pw.Spacer(),
                pw.Divider(color: PdfColors.black, thickness: 0.5),
                pw.SizedBox(height: 20),

                // 🔹 TERMS & NOTE
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text("Terms and Conditions", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
                          pw.Text("Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor", style: const pw.TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 20),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text("Note", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
                          pw.Text("Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor", style: const pw.TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );

    // Simpan ke folder Download
    var status = await Permission.manageExternalStorage.request();
    if (status.isDenied) status = await Permission.storage.request();

    if (status.isGranted) {
      final downloads = Directory('/storage/emulated/0/Download');
      final filePath =
          "${downloads.path}/Invoice_${widget.orderId}_${DateTime.now().millisecondsSinceEpoch}.pdf";
      final file = File(filePath);
      await file.writeAsBytes(await pdf.save());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("✅ Invoice disimpan di folder Download:\n$filePath")),
      );
      await OpenFilex.open(file.path);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("⚠️ Izin penyimpanan ditolak")),
      );
    }
  }

  pw.Widget _pdfHeader(String text, int flex) {
    return pw.Expanded(
      flex: flex,
      child: pw.Text(
        text,
        style: pw.TextStyle(
          color: PdfColors.white,
          fontSize: 12,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  pw.Widget _pdfRow(String item, String harga, String jumlah, String total) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 18),
      child: pw.Column(
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(flex: 4, child: pw.Text(item, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold))),
              pw.Expanded(flex: 3, child: pw.Text(harga, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold))),
              pw.Expanded(flex: 2, child: pw.Text(jumlah, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold))),
              pw.Expanded(flex: 3, child: pw.Text(total, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold))),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Divider(color: PdfColors.black, thickness: 0.8),
        ],
      ),
    );
  }

  String formatCurrency(dynamic value) {
    if (value == null) return "0";
    final number = double.tryParse(value.toString()) ?? 0;
    final formatter = NumberFormat('#,###', 'id_ID'); // tanpa desimal
    return formatter.format(number).replaceAll(',', '.'); // ubah koma jadi titik
  }


  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (orderData == null) {
      return const Scaffold(
        body: Center(child: Text("Gagal memuat data invoice")),
      );
    }

    final items = (orderData!['items'] ?? []) as List;
    final calculatedSubtotal = items.fold<double>(0, (sum, item) {
      final subtotal = double.tryParse(item['subtotal'].toString()) ?? 0;
      return sum + subtotal;
    });
    final username = orderData!['username'] ?? '-';
    final address = orderData!['shipping_address'] ?? '-';
    final phone = orderData!['contact_phone'] ?? '-';
    final paymentMethod = orderData!['payment_method'] ?? '-';
    final courier = orderData!['shipping_method'] ?? '-';
    final subtotal = calculatedSubtotal.toString();
    final shippingCost = orderData!['shipping_cost'] ?? '0';
    final total = orderData!['total_amount'] ?? '0';
    final formattedDate = DateTime.now().toLocal().toString().substring(0, 10);

    return Scaffold(
      backgroundColor: const Color(0xFFFFFFFF),
      appBar: const CustomHeader(height: 70),
      body: SingleChildScrollView(
        child: Center(
          child: Column(
            children: [
              // 🔹 LEMBAR INVOICE
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 25),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: Colors.black, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ✅ HEADER
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Image.asset("assets/images/logo.png", width: 35),
                                  const SizedBox(width: 8),
                                  const Text(
                                    "ARIFTAMA TEKINDO",
                                    style: TextStyle(
                                      fontWeight: FontWeight.w400,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  const Text(
                                    "INVOICE",
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 20,
                                      color: Color(0xFF4B2E05),
                                    ),
                                  ),
                                  Text(
                                    formattedDate,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 8,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // ✅ TO SECTION (Dari API)
                          const Text("To :",
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 9)),
                          Text(username,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 8)),
                          Text(address, style: const TextStyle(fontSize: 8)),
                          Text(phone, style: const TextStyle(fontSize: 8)),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ✅ TABLE HEADER
                    Container(
                      padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                      color: const Color(0xFF3E2B06),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            flex: 4,
                            child: Text("Items",
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900)),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text("Harga",
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900)),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text("Jumlah",
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900)),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text("Total",
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900)),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 6),

                    // ✅ TABLE ROWS (Dinamis)
                    ...items.map((item) {
                      final name = item['product_name'] ?? '-';
                      final price = "Rp ${formatCurrency(item['price_at_time'])}";
                      final qty = "${item['quantity']}";
                      final total = "Rp ${formatCurrency(item['subtotal'])}";
                      return _buildRow(name, price, qty, total);
                    }).toList(),

                    // ✅ BAGIAN TOTAL DAN PENGIRIMAN
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Kolom kiri
                        Expanded(
                          flex: 3,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                vertical: 8, horizontal: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text("Metode Pembayaran :",
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold, fontSize: 8)),
                                Text(paymentMethod,
                                    style: const TextStyle(fontSize: 8)),
                                const SizedBox(height: 12),
                                const Text("Kurir Pengiriman :",
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold, fontSize: 8)),
                                Text(courier, style: const TextStyle(fontSize: 8)),
                                Text(orderData!['tracking_number'] ?? '-',
                                    style: const TextStyle(fontSize: 8)),
                              ],
                            ),
                          ),
                        ),

                        // Kolom kanan
                        Expanded(
                          flex: 4,
                          child: Column(
                            children: [
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                    vertical: 8, horizontal: 12),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: const [
                                        Text("Sub Total :",
                                            style: TextStyle(
                                                fontSize: 8,
                                                fontWeight: FontWeight.w900,
                                                color: Color(0xFF6B4E1D))),
                                        SizedBox(height: 2),
                                        Text("Biaya Pengiriman :",
                                            style: TextStyle(
                                                fontSize: 8,
                                                fontWeight: FontWeight.w900,
                                                color: Color(0xFF6B4E1D))),
                                      ],
                                    ),
                                    const SizedBox(width: 8),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text("Rp ${formatCurrency(subtotal)}",
                                            style: const TextStyle(
                                                fontSize: 8,
                                                fontWeight: FontWeight.w900)),
                                        const SizedBox(height: 2),
                                        Text("Rp ${formatCurrency(shippingCost)}",
                                            style: const TextStyle(
                                                fontSize: 8,
                                                fontWeight: FontWeight.w900)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                width: double.infinity,
                                padding:
                                const EdgeInsets.symmetric(vertical: 8),
                                child: ColoredBox(
                                  color: const Color(0xFF3E2B06),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 8),
                                    child: Center(
                                      child: Text(
                                        "Total Pembayaran : Rp ${formatCurrency(total)}",
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 8,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // ✅ Bagian tanda tangan & "Terima Kasih"
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.only(left: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Image.asset("assets/images/ttd_fake.png", width: 80),
                              const SizedBox(height: 8),
                              const Text("Agung Prasetyo",
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold, fontSize: 8)),
                              const Text("Direktur Utama",
                                  style: TextStyle(fontSize: 8)),
                            ],
                          ),
                        ),
                        const Expanded(
                          child: Align(
                            alignment: Alignment.bottomRight,
                            child: Padding(
                              padding: EdgeInsets.only(right: 12),
                              child: Text(
                                "Terima Kasih",
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Divider(color: Colors.black, thickness: 0.5),
                    const SizedBox(height: 10),
                    // TERMS & NOTES
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: const [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("Terms and Conditions", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 8)),
                              Text( "Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor", style: TextStyle(fontSize: 8),),
                            ],
                          ),
                        ),
                        SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("Note", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 8)),
                              Text( "Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor", style: TextStyle(fontSize: 8),),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // 🔹 Tombol Bawah
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF3E2B06),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 40, vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6)),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child:
                    const Text("Tutup", style: TextStyle(color: Colors.white)),
                  ),
                  const SizedBox(width: 20),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF3E2B06),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 40, vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6)),
                    ),
                    onPressed: () => _generateInvoicePDF(context),
                    child: const Text("Unduh",
                        style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const CustomNavBar(currentIndex: 2),
    );
  }
  Widget _buildRow(String item, String harga, String jumlah, String total) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                flex: 4,
                child: Text(
                  item,
                  style: const TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  harga,
                  style: const TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  jumlah,
                  style: const TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  total,
                  style: const TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(
            color: Colors.black,
            thickness: 0.8,
            height: 0.8,
          ),
        ],
      ),
    );
  }
}
