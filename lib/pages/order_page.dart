import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import '../api_client.dart';
import '../widgets/custom_navbar.dart';
import '../widgets/custom_header.dart';
import 'package:dio/dio.dart';
import 'detail_order_page.dart';

class OrderPage extends StatefulWidget {
  const OrderPage({super.key});

  @override
  State<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends State<OrderPage> {
  List<dynamic> orders = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    initializeDateFormatting('id_ID', null).then((_) {
      fetchOrders();
    });
  }

  Future<void> fetchOrders() async {
    try {
      final response = await ApiClient.dio.get("/orders");

      if (response.statusCode == 200 && response.data is List) {
        List ordersList = response.data;
        List<Map<String, dynamic>> detailedOrders = [];

        for (var order in ordersList) {
          int orderId = order['id'];
          try {
            final detailResponse = await ApiClient.dio.get("/orders/$orderId");
            if (detailResponse.statusCode == 200) {
              detailedOrders.add(detailResponse.data);
            }
          } catch (e) {
            debugPrint("Error fetch detail order $orderId: $e");
          }
        }

        setState(() {
          orders = detailedOrders;
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      debugPrint("Error fetching orders: $e");
      setState(() => isLoading = false);
    }
  }

  /// 🟡 Mapping status ke teks, warna, dan ornamen
  Map<String, dynamic> mapStatus(String status) {
    switch (status) {
      case "pending":
        return {
          "text": "Menunggu Pembayaran",
          "color": const Color(0xFFFACC15), // kuning
          "textColor": Colors.black,
          "ornament": "assets/images/ornamen_hitam.png",
        };
      case "confirmed":
        return {
          "text": "Dikemas",
          "color": Colors.black,
          "textColor": Colors.white,
          "ornament": "assets/images/ornamen_abu-abu.png",
        };
      case "shipped":
        return {
          "text": "Dikirim",
          "color": Colors.black,
          "textColor": Colors.white,
          "ornament": "assets/images/ornamen_putih.png",
        };
      case "completed":
        return {
          "text": "Selesai",
          "color": const Color(0xFF12CA08), // hijau cerah
          "textColor": Colors.white,
          "ornament": "assets/images/ornamen_putih.png",
        };
      case "cancelled":
        return {
          "text": "Dibatalkan",
          "color": const Color(0xFFFF6229), // merah
          "textColor": Colors.white,
          "ornament": "assets/images/ornamen_putih.png",
        };
      default:
        return {
          "text": "Tidak Diketahui",
          "color": Colors.grey,
          "textColor": Colors.white,
          "ornament": "assets/ornamen_putih.png",
        };
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFFFF),
      appBar: const CustomHeader(height: 70),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: isLoading
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text(
                      "Loading",
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.black,
                      ),
                    ),
                  ],
                ),
              )
            : orders.isEmpty
            ? const Center(child: Text("Belum ada pesanan."))
            : ListView(
          children: [
            const Text(
              "Pesanan Saya",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 14),
            ...orders.asMap().entries.map((entry) {
              final index = entry.key;
              final order = entry.value;
              final items =
                  order['items'] as List<dynamic>? ?? <dynamic>[];
              final totalItems = items.fold<int>(
                0,
                    (sum, item) => sum + ((item['quantity'] ?? 0) as num).toInt(),
              );

              final totalAmount = NumberFormat.currency(
                locale: 'id',
                symbol: 'Rp ',
                decimalDigits: 0, // 👉 Hilangkan dua angka nol di belakang
              ).format(double.tryParse(order['total_amount'] ?? '0') ?? 0);


              final createdAt = DateTime.parse(order['created_at']);
              final formattedDate =
              DateFormat("d MMMM yyyy - HH:mm:ss", "id_ID")
                  .format(createdAt);

              final statusData = mapStatus(order['status']);

              return Padding(
                padding: EdgeInsets.only(
                    bottom: index == orders.length - 1 ? 0 : 14),
                child: OrderCard(
                  orderId: order['id'],
                  date: formattedDate,
                  price: totalAmount,
                  items:
                  "$totalItems item${totalItems > 1 ? 's' : ''}",
                  status: statusData["text"],
                  statusColor: statusData["color"],
                  textColor: statusData["textColor"],
                  ornamentPath: statusData["ornament"],
                ),
              );
            }),
            const SizedBox(height: 24),
          ],
        ),
      ),
      bottomNavigationBar: const CustomNavBar(currentIndex: 2),
    );
  }
}

class OrderCard extends StatelessWidget {
  final int orderId;
  final String date;
  final String price;
  final String items;
  final String status;
  final Color statusColor;
  final Color textColor;
  final String ornamentPath;

  const OrderCard({
    super.key,
    required this.orderId,
    required this.date,
    required this.price,
    required this.items,
    required this.status,
    required this.statusColor,
    required this.textColor,
    required this.ornamentPath,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DetailOrderPage(orderId: orderId),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.black, width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Bagian informasi pesanan
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Pesanan - $date",
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    price,
                    style: const TextStyle(
                      color: Colors.black87,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    items,
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            // Garis pemisah
            Container(
              height: 1,
              color: Colors.black,
            ),

            // Bagian status dengan ornamen di kiri
            Container(
              height: 40,
              decoration: BoxDecoration(
                color: statusColor,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                ),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(19),
                    ),
                    child: Image.asset(
                      ornamentPath,
                      width: 80,
                      height: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      status,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
