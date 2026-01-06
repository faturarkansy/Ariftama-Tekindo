import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../api_client.dart';
import '../widgets/custom_navbar.dart';
import '../widgets/custom_header.dart';
import 'detail_service_page.dart';
import 'detail_product_page.dart';

class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key});

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  int _selectedTabIndex = 0;

  // Produk
  bool isLoadingProducts = true;
  List<dynamic> products = [];

  // Jasa
  bool isLoadingServices = true;
  List<dynamic> services = [];

  final List<String> tabs = ["Jasa", "Produk"];

  @override
  void initState() {
    super.initState();
    fetchProducts();
    fetchServices();
  }

  Future<void> fetchProducts() async {
    try {
      final response = await ApiClient.dio.get("/products");
      final List<dynamic> data = response.data;

      setState(() {
        products = data;
        isLoadingProducts = false;
      });
    } on DioException catch (e) {
      debugPrint("Error fetch products: ${e.response?.data ?? e.message}");
      setState(() {
        isLoadingProducts = false;
      });
    }
  }

  Future<void> fetchServices() async {
    try {
      final response = await ApiClient.dio.get("/services");
      final List<dynamic> data = response.data;

      setState(() {
        services = data;
        isLoadingServices = false;
      });
    } on DioException catch (e) {
      debugPrint("Error fetch services: ${e.response?.data ?? e.message}");
      setState(() {
        isLoadingServices = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFFFF),
      appBar: const CustomHeader(height: 70),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Banner
                  Container(
                    height: 150,
                    decoration: BoxDecoration(
                      color: const Color(0xFF301D02),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    padding:
                    const EdgeInsets.symmetric(horizontal: 30, vertical: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              "Katalog",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: const Text(
                                "Jasa & Produk",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Image.asset(
                          "assets/images/kursi.png",
                          height: 100,
                          fit: BoxFit.contain,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Tabs
                  Row(
                    children: [
                      ...List.generate(tabs.length, (index) {
                        final isActive = _selectedTabIndex == index;
                        return Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: isActive
                                  ? const Color(0xFF301D02)
                                  : Colors.white,
                              foregroundColor:
                              isActive ? Colors.white : Colors.black,
                              side: const BorderSide(color: Colors.black),
                              padding:
                              const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              setState(() {
                                _selectedTabIndex = index;
                              });
                            },
                            child: Text(tabs[index]),
                          ),
                        );
                      }),
                      const Spacer(),
                    ],
                  ),

                  const SizedBox(height: 8),

                  _selectedTabIndex == 0
                      ? (isLoadingServices
                      ? SizedBox(
                          height: MediaQuery.of(context).size.height * 0.5, // memberi ruang vertikal
                          child: const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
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
                          ),
                        )
                      : services.isEmpty
                      ? SizedBox(
                          height: MediaQuery.of(context).size.height * 0.5,
                          child: const Center(
                            child: Text(
                              "Tidak ada jasa",
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Colors.black,
                              ),
                            ),
                          ),
                        )
                      : GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: EdgeInsets.zero,
                        gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.7,
                        ),
                        itemCount: services.length,
                        itemBuilder: (context, index) {
                          final service = services[index];
                          return _buildServiceCard(service);
                        },
                      )
                      )
                      : (isLoadingProducts
                      ? const Center(child: CircularProgressIndicator())
                      : products.isEmpty
                      ? const Center(child: Text("Tidak ada produk"))
                      : GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.75,
                    ),
                    itemCount: products.length,
                    itemBuilder: (context, index) {
                      final product = products[index];
                      return _buildProductCard(product);
                    },
                  )),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const CustomNavBar(currentIndex: 0),
    );
  }

  // Service Card dari API
  Widget _buildServiceCard(Map<String, dynamic> service) {
    // Ambil nama jasa dari API
    final String name = service['NAME'] ?? "-";

    // Tentukan path gambar berdasarkan nama jasa
    String assetImage = 'assets/images/default.png'; // fallback
    if (name.toLowerCase().contains('elektrik')) {
      assetImage = 'assets/images/elektrikal.png';
    } else if (name.toLowerCase().contains('interior')) {
      assetImage = 'assets/images/interior.png';
    } else if (name.toLowerCase().contains('konstruksi')) {
      assetImage = 'assets/images/konstruksi.png';
    }

    return GestureDetector(
      onTap: () {
        // Navigasi ke halaman detail jasa
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DetailServicePage(serviceId: service['id']),
          ),
        );
      },
      child: Container(
        height: 300,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.black, width: 2),
          image: DecorationImage(
            image: AssetImage(assetImage),
            fit: BoxFit.cover,
            colorFilter: ColorFilter.mode(
              Colors.black.withOpacity(0.3),
              BlendMode.darken,
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                name,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductCard(Map<String, dynamic> product) {
    const String BASE_IMAGE_DOMAIN = "https://api.cvariftamatekindo.my.id";

    // 🌟 2. PEMBENTUKAN URL YANG AMAN MENGGUNAKAN URI.RESOLVE
    String imageUrl = "";
    final String? imagePath = product["image_url"];

    if (imagePath != null && imagePath.isNotEmpty) {
      try {
        final Uri baseUri = Uri.parse(BASE_IMAGE_DOMAIN);
        // Uri.resolve secara otomatis menangani slashes (menggabungkan BASE_IMAGE_DOMAIN dan imagePath)
        imageUrl = baseUri.resolve(imagePath).toString();
      } catch (e) {
        debugPrint("Error creating image URL: $e");
        imageUrl = ""; // Fallback ke string kosong jika gagal
      }
    }

    // 🆕 Bungkus seluruh kontainer dengan GestureDetector agar bisa diklik
    return GestureDetector(
      onTap: () {
        // 🆕 Navigasi ke halaman detail produk saat kontainer diklik
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DetailProductPage(productId: product['id']),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.black, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Gambar produk
            Expanded(
              flex: 2,
              child: ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                ),
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  errorBuilder: (context, error, stackTrace) =>
                  const Icon(Icons.broken_image, size: 60),
                ),
              ),
            ),

            // Detail produk
            Expanded(
              flex: 2,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  color: Color(0xFF7B5A35),
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(18),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Nama produk
                    Text(
                      product['NAME'] ?? "-",
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),

                    // Harga
                    Text(
                      "Rp. ${product['price']}",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                      ),
                    ),

                    // Rating
                    Row(
                      children: const [
                        Icon(Icons.star, color: Colors.amber, size: 14),
                        SizedBox(width: 4),
                        Text(
                          "5/5",
                          style: TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      ],
                    ),

                    // Stok
                    Text(
                      "Stok: ${product['stock'] ?? 0} pcs",
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                    ),



                    // 🆕 Tombol 'Details' dihapus sepenuhnya
                    // (Dulu di sini ada tombol ElevatedButton, sekarang sudah tidak ada)
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
