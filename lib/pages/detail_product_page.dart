import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api_client.dart';
import '../widgets/custom_navbar.dart';
import '../widgets/custom_header.dart';
import '../widgets/custom_app_notification.dart';
import 'cart_page.dart';

const String BASE_IMAGE_DOMAIN = "https://api.cvariftamatekindo.my.id";

// 🌟 FUNGSI HELPER TOP-LEVEL (membutuhkan BASE_IMAGE_DOMAIN)
String _buildFullImageUrl(String? relativePath) {
  if (relativePath == null || relativePath.isEmpty) {
    return "";
  }

  // Pastikan path dari API menggunakan forward slash
  final cleanPath = relativePath.replaceAll('\\', '/');

  // Gunakan Uri.resolve untuk penggabungan yang aman (mengatasi double slash)
  try {
    final Uri baseUri = Uri.parse(BASE_IMAGE_DOMAIN); // Menggunakan variabel top-level
    return baseUri.resolve(cleanPath).toString();
  } catch (e) {
    debugPrint("Error resolving URL for path: $relativePath, Error: $e");
    return "";
  }
}

class DetailProductPage extends StatefulWidget {
  final int productId; // Menerima ID produk dari CatalogPage

  const DetailProductPage({super.key, required this.productId});

  @override
  State<DetailProductPage> createState() => _DetailProductPageState();
}



class _DetailProductPageState extends State<DetailProductPage> {
  bool isLoading = true;
  Map<String, dynamic>? product;
  List<dynamic> ratings = [];
  double averageRating = 0.0;
  int quantity = 0;

  @override
  void initState() {
    super.initState();
    fetchProductDetail();
    fetchProductRatings();
  }

  // 🟢 Helper: Custom Notification
  void _showAppNotification(AppNotificationType type, String title, String message) {
    final overlay = Overlay.of(context);
    late OverlayEntry entry;

    entry = OverlayEntry(
      builder: (context) => Positioned(
        top: 104, // SafeArea Top
        left: 0,
        right: 0,
        child: CustomAppNotification(
          type: type,
          title: title,
          message: message,
          onClose: () {
            if (entry.mounted) entry.remove();
          },
        ),
      ),
    );

    overlay.insert(entry);
    Future.delayed(const Duration(seconds: 3), () {
      if (entry.mounted) entry.remove();
    });
  }

  Future<void> fetchProductDetail() async {
    try {
      final response = await ApiClient.dio.get("/products");
      final List<dynamic> data = response.data;

      final found = data.firstWhere(
            (item) => item['id'] == widget.productId,
        orElse: () => null,
      );

      setState(() {
        product = found;
        isLoading = false;
      });
    } on DioException catch (e) {
      debugPrint("Error fetch product detail: ${e.response?.data ?? e.message}");
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> fetchProductRatings() async {
    try {
      final response = await ApiClient.dio.get("/products/${widget.productId}/ratings");
      final data = response.data;

      setState(() {
        ratings = data['ratings'] ?? [];
        averageRating = (data['summary']?['average_rating'] ?? 0).toDouble();
      });
    } on DioException catch (e) {
      debugPrint("Error fetch ratings: ${e.response?.data ?? e.message}");
    }
  }

  Future<void> addToCart() async {
    if (quantity == 0) {
      _showAppNotification(
        AppNotificationType.warning,
        "Perhatian",
        "Jumlah pesanan minimal 1",
      );
      return;
    }

    try {
      final response = await ApiClient.dio.post(
        "/cart/add",
        data: {
          "productId": product?['id'],
          "quantity": quantity,
        },
      );

      // 1. Tampilkan Notifikasi Sukses
      _showAppNotification(
        AppNotificationType.success,
        "Berhasil",
        "Produk berhasil ditambahkan ke keranjang",
      );

      debugPrint("Cart Add Response: ${response.data}");

      // 2. Reset Quantity menjadi 0
      setState(() {
        quantity = 0;
      });

      // 3. Pindah ke Halaman Cart
      await Future.delayed(const Duration(milliseconds: 1500));

      // 🟢 4. Cek apakah halaman masih ada (mounted) sebelum navigasi
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const CartPage()),
        );
      }

    } on DioException catch (e) {
      debugPrint("Error add to cart: ${e.response?.data ?? e.message}");

      _showAppNotification(
        AppNotificationType.error,
        "Gagal",
        "Gagal menambahkan ke keranjang: ${e.response?.data['message'] ?? 'Terjadi kesalahan'}",
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // ✅ Cek null menggunakan "?" agar aman
    final String imageUrl = _buildFullImageUrl(product?["image_url"]);

    return Scaffold(
      backgroundColor: const Color(0xFFFFFFFF),
      appBar: const CustomHeader(height: 70),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : product == null
          ? const Center(child: Text("Produk tidak ditemukan"))
          : SingleChildScrollView(
        padding: const EdgeInsets.only(left: 24, right: 24, bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // === KONTENER ATAS: DETAIL PRODUK ===
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.black12),
              ),
              child: Column(
                children: [
                  // Bagian gambar (setengah atas)
                  ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(12),
                      topRight: Radius.circular(12),
                    ),
                    child: Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      height: 180,
                      width: double.infinity,
                      errorBuilder: (c, e, s) =>
                      const Icon(Icons.broken_image, size: 100),
                    ),
                  ),

                  // Bagian coklat (setengah bawah)
                  Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      color: Color(0xFF301D02),
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(12),
                        bottomRight: Radius.circular(12),
                      ),
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Nama + Harga
                        Text(
                          product?['NAME'] ?? "-",
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),

                        // Bawah terbagi jadi 2 kolom
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // KIRI
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Rp. ${product?['price'] ?? '-'}",
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: const [
                                      Icon(Icons.star,
                                          color: Colors.amber, size: 14),
                                      SizedBox(width: 4),
                                      Text("5/5",
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 12)),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                      "Stok: ${product?['stock'] ?? 0} pcs",
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12)),
                                  const SizedBox(height: 4),
                                  const Text("Terjual: 50 produk",
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12)),
                                ],
                              ),
                            ),

                            // KANAN
                            Expanded(
                              child: Container(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    const SizedBox(height: 3),
                                    // 🔢 Baris kontrol kuantitas
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        // Tombol minus
                                        GestureDetector(
                                          onTap: () {
                                            setState(() {
                                              if (quantity > 0) quantity--;
                                            });
                                          },
                                          child: Container(
                                            width: 30,
                                            height: 30,
                                            color: Colors.white,
                                            alignment: Alignment.center,
                                            child: const Text(
                                              "-",
                                              style: TextStyle(
                                                fontSize: 18,
                                                color: Color(0xFF3B240B),
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),

                                        // Angka kuantitas (abu-abu)
                                        Container(
                                          width: 40,
                                          height: 30,
                                          color: const Color(0xFFD9D9D9),
                                          alignment: Alignment.center,
                                          child: Text(
                                            "$quantity",
                                            style: const TextStyle(
                                              fontSize: 14,
                                              color: Color(0xFF3B240B),
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),

                                        // Tombol plus
                                        GestureDetector(
                                          onTap: () {
                                            setState(() {
                                              quantity++;
                                            });
                                          },
                                          child: Container(
                                            width: 30,
                                            height: 30,
                                            color: Colors.white,
                                            alignment: Alignment.center,
                                            child: const Text(
                                              "+",
                                              style: TextStyle(
                                                fontSize: 18,
                                                color: Color(0xFF3B240B),
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                    ),

                                    const SizedBox(height: 10),

                                    // 🛒 Tombol Add to Chart
                                    ElevatedButton(
                                      onPressed: addToCart,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        foregroundColor: Colors.black,
                                        padding: const EdgeInsets.symmetric(horizontal: 20),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                      ),
                                      child: const Text("Add to Cart", style: TextStyle(fontSize: 14)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // === KONTENER BAWAH: SPESIFIKASI PRODUK ===
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Spesifikasi Produk :",
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(product?['description'] ??
                      "Spesifikasi produk belum tersedia."),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Ulasan Produk
            Text(
              "Ulasan Produk (${ratings.length})",
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              "Rata-rata Rating: ${averageRating.toStringAsFixed(1)} / 5",
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 12),

            if (ratings.isEmpty)
              const Text("Belum ada ulasan untuk produk ini.")
            else
              Column(
                children: ratings.map((r) {
                  return _buildReview(
                    r['username'] ?? 'Anonim',
                    r['review'] ?? '',
                    rating: r['rating'] ?? 0,
                    createdAt: r['created_at'],
                    // 🌟 PASTIKAN 2 BARIS DI BAWAH INI ADA:
                    adminReply: r['admin_reply'], // mengambil field "admin_reply" dari JSON
                    adminReplyAt: r['admin_reply_at'], // mengambil field "admin_reply_at" dari JSON
                  );
                }).toList(),
              ),
          ],
        ),
      ),
      bottomNavigationBar: const CustomNavBar(currentIndex: 0),
    );
  }

  Widget _buildReview(String user, String comment,
      {int rating = 0, String? createdAt, String? adminReply, String? adminReplyAt}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.black26),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row Utama: User dan Bintang
          Row(
            children: [
              Text(user,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(width: 8),
              Row(
                children: List.generate(
                  5,
                      (index) => Icon(
                    index < rating ? Icons.star : Icons.star_border,
                    color: Colors.amber,
                    size: 14,
                  ),
                ),
              ),
            ],
          ),

          if (createdAt != null)
            Text(
              createdAt.split("T").first,
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),

          const SizedBox(height: 6),
          Text(comment, style: const TextStyle(fontSize: 13)),

          // KONTENER BALASAN ADMIN
          if (adminReply != null && adminReply.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(6),
                border: Border(
                  left: BorderSide(color: Colors.brown.shade700, width: 4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Gunakan Row dengan MainAxisAlignment yang diketik ulang secara eksplisit
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Balasan Admin",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Color(0xFF301D02),
                        ),
                      ),
                      if (adminReplyAt != null)
                        Text(
                          adminReplyAt.split(" ").first,
                          style: const TextStyle(fontSize: 10, color: Colors.grey),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    adminReply,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}