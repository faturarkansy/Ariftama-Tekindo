import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import '../widgets/custom_navbar.dart';
import '../widgets/custom_header.dart';
import '../widgets/custom_app_notification.dart';
import '../widgets/process_screen.dart';
import '../api_client.dart';
import 'order_page.dart';

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  String? selectedOption;
  String? selectedPayment;
  String username = "";
  String phone = "";
  bool isProfileLoading = true;
  bool isLoading = true;
  bool isProcessing = false;

  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  List<dynamic> cartItems = [];

  @override
  void initState() {
    super.initState();
    fetchData();
    _addressController.addListener(() {
      setState(() {}); // ini akan memicu rebuild dan update ongkir otomatis
    });
  }

  @override
  void dispose() {
    _addressController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> fetchData() async {
    await Future.wait([
      fetchCart(),
      fetchProfile(),
    ]);
    setState(() {
      isLoading = false; // ✅ loading selesai
    });
  }

  Future<void> fetchCart() async {
    try {
      final response = await ApiClient.dio.get("/cart"); // ✅ pakai static
      setState(() {
        cartItems = response.data;
      });
    } catch (e) {
      print("Error fetch cart: $e");
    }
  }

  // 🟢 FUNGSI BARU: Hapus Item Keranjang
  Future<void> deleteCartItem(int id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      await ApiClient.dio.delete(
        "/cart/remove/$id",
        options: Options(headers: {"Authorization": "Bearer $token"}),
      );

      // Refresh Keranjang setelah hapus
      await fetchCart();

      _showNotification(AppNotificationType.success, "Berhasil", "Produk dihapus dari keranjang");

    } catch (e) {
      print("Gagal hapus item: $e");
      _showNotification(AppNotificationType.error, "Gagal", "Gagal menghapus produk");
    }
  }

  // 🟢 FUNGSI BARU: Tampilkan Dialog Konfirmasi Hapus
  void _showDeleteConfirmation(Map<String, dynamic> item) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Hapus Produk"),
        content: const Text("Apakah anda yakin ingin menghapus produk ini dari keranjang?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context), // Tutup dialog (Tidak)
            child: const Text("Tidak", style: TextStyle(color: Colors.black)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context); // Tutup dialog
              deleteCartItem(item['id']); // Hapus Item
            },
            child: const Text("Ya", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void toggleOption(String option) {
    setState(() {
      if (selectedOption == option) {
        selectedOption = null;
      } else {
        selectedOption = option;
      }
    });
  }

  Widget buildShippingOption(String option, String assetPath, String label) {
    final bool isActive = selectedOption == option;

    return GestureDetector(
      onTap: () => toggleOption(option),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row( // <-- Ini adalah widget utama yang menampung semua konten horizontal
          mainAxisAlignment: MainAxisAlignment.start, // Agar ikon radio terdorong ke kanan
          children: [
            // 🌟 ICON DIPINDAHKAN KE DALAM ROW (di sini)
            Icon(
              isActive ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: isActive ? Colors.black : Colors.white,
              size: 20,
            ),
            const SizedBox(width: 12),
            Row( // Kelompokkan gambar dan teks
              children: [
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: Colors.black, // ganti warna border sesuai kebutuhan
                      width: 0.5,            // tebal border
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.asset(
                      assetPath,
                      width: 46,
                      height: 28,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),

                const SizedBox(width: 12),
                Text(
                  label,
                  style: TextStyle(
                    color: isActive ? Colors.black : Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),


          ],
        ),
      ),
    );
  }

  void togglePayment(String option) {
    setState(() {
      if (selectedPayment == option) {
        selectedPayment = null; // kalau diklik lagi -> nonaktif
      } else {
        selectedPayment = option; // aktifkan opsi baru
      }
    });
  }

  Future<void> fetchProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final response = await ApiClient.dio.get(
        "/users/profile",
        options: Options(headers: {"Authorization": "Bearer $token"}),
      );

      final userData = response.data['user'];

      setState(() {
        username = userData['username'] ?? '';
        phone = userData['phone'] ?? '';
        _addressController.text = userData['address'] ?? '';
        _phoneController.text = userData['phone'] ?? '';
        isProfileLoading = false;
      });
    } catch (e) {
      print("Gagal fetch profile: $e");
      setState(() => isProfileLoading = false);
    }
  }

  Future<void> checkout() async {
    // 1. Validasi Input
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';
    final address = _addressController.text;
    final currentPhone = _phoneController.text;

    if (address.isEmpty || currentPhone.isEmpty || selectedOption == null) {
      _showNotification(
        AppNotificationType.error,
        "Data belum Lengkap",
        "Mohon lengkapi data alamat, nomor telepon, kurir pengiriman, dan metode pembayaran.",
      );
      return;
    }

    if (cartItems.isEmpty) {
      _showNotification(
        AppNotificationType.error,
        "Keranjang Kosong",
        "Tidak dapat melakukan checkout. Keranjang belanja kosong.",
      );
      return;
    }

    // 2. Cek apakah sedang proses agar tidak double tap
    if (isProcessing) return;

    // 3. Set Loading ON
    setState(() => isProcessing = true);

    final double shippingCost = getShippingCost();

    final checkoutData = {
      "shippingAddress": address,
      "contactPhone": currentPhone,
      "shippingMethod": selectedOption!.toUpperCase(),
      "shippingCost": shippingCost.toString(),
    };

    try {
      // 4. Kirim Permintaan Checkout
      await ApiClient.dio.post(
        "/cart/checkout",
        data: checkoutData,
        options: Options(headers: {"Authorization": "Bearer $token"}),
      );

      _showNotification(
        AppNotificationType.success,
        "Checkout berhasil!",
        "Pesananmu sudah tersimpan. Mohon lakukan pembayaran",
      );

      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const OrderPage()),
      );

    } on DioException catch (e) {
      String errorMessage = "Gagal Checkout";
      if (e.response != null && e.response?.data is Map) {
        errorMessage = e.response?.data['message']?.toString() ?? e.message ?? errorMessage;
      }

      _showNotification(
        AppNotificationType.error,
        "Gagal",
        errorMessage,
      );
    } catch (e) {
      _showNotification(
        AppNotificationType.error,
        "Error",
        "Terjadi kesalahan tidak terduga: $e",
      );
    } finally {
      // 5. Set Loading OFF (wajib di dalam mounted check)
      if (mounted) {
        setState(() => isProcessing = false);
      }
    }
  }

  void _showNotification(AppNotificationType type, String title, String message) {
    late OverlayEntry overlay;

    overlay = OverlayEntry(
      builder: (context) => Positioned(
        top: 104,
        left: 0,
        right: 0,
        child: CustomAppNotification(
          type: type,
          title: title,
          message: message,
          onClose: () => overlay.remove(),
        ),
      ),
    );

    Overlay.of(context).insert(overlay);

    // Auto remove after 3 seconds
    Future.delayed(const Duration(seconds: 3)).then((_) {
      if (overlay.mounted) overlay.remove();
    });
  }

  Widget buildPaymentOption(String option, String assetPath, String label) {
    final bool isActive = selectedPayment == option;

    return GestureDetector(
      onTap: () => togglePayment(option),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.black, width: 0.5),
                borderRadius: BorderRadius.circular(6),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.asset(
                  assetPath,
                  width: 46,
                  height: 28,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                color: isActive ? Colors.black : Colors.white,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  double getSubTotal() {
    double subtotal = 0;
    for (var item in cartItems) {
      final price = double.tryParse(item['price'].toString()) ?? 0;
      final quantity = double.tryParse(item['quantity'].toString()) ?? 0;
      subtotal += price * quantity;
    }
    return subtotal;
  }

  double getShippingCost() {
    final lowerAddress = _addressController.text.toLowerCase();
    if (lowerAddress.contains("bandar lampung") ||
        lowerAddress.contains("bandarlampung")) {
      return 0;
    } else {
      return 30000;
    }
  }

  double getTotal() {
    return getSubTotal() + getShippingCost();
  }

  String formatCurrency(double value) {
    return value
        .toStringAsFixed(0)
        .replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.');
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
            backgroundColor: const Color(0xFFFFFFFF),
            appBar: const CustomHeader(height: 70),
            bottomNavigationBar: const CustomNavBar(currentIndex: 1),
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 0),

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
                  :
              SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    /// --- Bagian keranjang tetap ---
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        border: Border.all(color: Colors.black, width: 2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: const [
                              Padding(
                                padding: EdgeInsets.only(left: 13),
                                child: Text(
                                  "Keranjang Saya",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          isLoading
                              ? const Center(child: CircularProgressIndicator())
                              : cartItems.isEmpty
                              ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Header tabel tetap muncul
                              Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF7C684C),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: const [
                                    Expanded(
                                      flex: 2,
                                      child: Padding(
                                        padding: EdgeInsets.symmetric(vertical: 6, horizontal: 13),
                                        child: Text(
                                          "Items",
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                    // Expanded(
                                    //   flex: 2,
                                    //   child: Padding(
                                    //     padding: EdgeInsets.symmetric(vertical: 6, horizontal: 12),
                                    //     child: Text(
                                    //       "Harga",
                                    //       style: TextStyle(
                                    //         fontWeight: FontWeight.bold,
                                    //         color: Colors.white,
                                    //       ),
                                    //     ),
                                    //   ),
                                    // ),
                                    Expanded(
                                      flex: 2,
                                      child: Padding(
                                        padding: EdgeInsets.symmetric(vertical: 6, horizontal: 12),
                                        child: Text(
                                          "Jumlah",
                                          textAlign: TextAlign.right,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                    // Expanded(
                                    //   flex: 2,
                                    //   child: Padding(
                                    //     padding: EdgeInsets.symmetric(vertical: 6, horizontal: 12),
                                    //     child: Text(
                                    //       "Total",
                                    //       style: TextStyle(
                                    //         fontWeight: FontWeight.bold,
                                    //         color: Colors.white,
                                    //       ),
                                    //     ),
                                    //   ),
                                    // ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),

                              // Kontainer "Kosong" seperti sebelumnya
                              Padding(
                                padding: const EdgeInsets.all(6),
                                child: Container(
                                  width: double.infinity,
                                  height: 90,
                                  child: CustomPaint(
                                    painter: DashedBorderPainter(),
                                    child: const Center(
                                      child: Text(
                                        "Kosong",
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                              : LayoutBuilder(
                            builder: (context, constraints) {
                              return SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                                  child: Table(
                                    // defaultVerticalAlignment diatur ke top agar semua sel rata atas secara default
                                    defaultVerticalAlignment: TableCellVerticalAlignment.top,
                                    columnWidths: const {
                                      0: FlexColumnWidth(3),
                                      1: IntrinsicColumnWidth(),
                                    },
                                    children: [
                                      // --- HEADER TABEL ---
                                      TableRow(
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF7C684C),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        children: const [
                                          Padding(
                                            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 13),
                                            child: Text(
                                              "Items",
                                              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                                            ),
                                          ),
                                          Padding(
                                            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 13),
                                            child: Text(
                                              "Jumlah",
                                              textAlign: TextAlign.right,
                                              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                                            ),
                                          ),
                                        ],
                                      ),

                                      const TableRow(children: [SizedBox(height: 10), SizedBox(height: 10)]),

                                      // --- DATA ITEM (LOOPING) ---
                                      ...cartItems.expand((item) {
                                        final id = item['id'];
                                        final name = item['name'] ?? '';
                                        final price = double.tryParse(item['price'].toString()) ?? 0;
                                        final quantity = item['quantity'] ?? 0;
                                        final total = price * quantity;

                                        const String BASE_IMAGE_DOMAIN = "https://api.cvariftamatekindo.my.id";
                                        String imageUrl = "";
                                        final String? imagePath = item["image_url"];

                                        if (imagePath != null && imagePath.isNotEmpty) {
                                          try {
                                            final Uri baseUri = Uri.parse(BASE_IMAGE_DOMAIN);
                                            imageUrl = baseUri.resolve(imagePath).toString();
                                          } catch (e) {
                                            imageUrl = "";
                                          }
                                        }

                                        Future<void> updateQuantity(int newQty) async {
                                          try {
                                            final prefs = await SharedPreferences.getInstance();
                                            final token = prefs.getString('token') ?? '';
                                            await ApiClient.dio.patch(
                                              "/cart/update/$id",
                                              data: {"quantity": newQty},
                                              options: Options(headers: {"Authorization": "Bearer $token"}),
                                            );
                                            setState(() { item['quantity'] = newQty; });
                                          } catch (e) {
                                            print("Gagal update quantity: $e");
                                          }
                                        }

                                        return [
                                          TableRow(
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius: BorderRadius.circular(15),
                                            ),
                                            children: [
                                              // KOLOM 1: INFO ITEM (Rata Atas)
                                              TableCell(
                                                verticalAlignment: TableCellVerticalAlignment.top,
                                                child: Padding(
                                                  padding: const EdgeInsets.all(12),
                                                  child: Row(
                                                    crossAxisAlignment: CrossAxisAlignment.start, // Row juga dibuat rata atas
                                                    children: [
                                                      ClipRRect(
                                                        borderRadius: BorderRadius.circular(8),
                                                        child: imageUrl.isNotEmpty
                                                            ? Image.network(
                                                          imageUrl,
                                                          width: 50,
                                                          height: 50,
                                                          fit: BoxFit.cover,
                                                          errorBuilder: (ctx, err, stack) => Container(
                                                            width: 50, height: 50, color: Colors.grey[200],
                                                            child: const Icon(Icons.broken_image),
                                                          ),
                                                        )
                                                            : Container(
                                                          width: 50, height: 50, color: Colors.grey[200],
                                                          child: const Icon(Icons.image),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 15),
                                                      Expanded(
                                                        child: Column(
                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                          children: [
                                                            Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                                                            const SizedBox(height: 5),
                                                            Text("Rp ${formatCurrency(total)}", style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                                                          ],
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),

                                              // KOLOM 2: JUMLAH (Dibuat Rata Atas)
                                              TableCell(
                                                verticalAlignment: TableCellVerticalAlignment.top, // Mengatur sel rata atas
                                                child: Padding(
                                                  padding: const EdgeInsets.only(right: 10, top: 12), // Memberikan padding atas agar sejajar dengan gambar
                                                  child: Row(
                                                    mainAxisAlignment: MainAxisAlignment.end,
                                                    crossAxisAlignment: CrossAxisAlignment.start, // Isi row rata atas
                                                    children: [
                                                      InkWell(
                                                        onTap: () => quantity > 1 ? updateQuantity(quantity - 1) : _showDeleteConfirmation(item),
                                                        child: const Icon(Icons.remove_circle_outline, size: 24),
                                                      ),
                                                      const SizedBox(width: 10),
                                                      Padding(
                                                        padding: const EdgeInsets.only(top: 0), // Haluskan posisi angka agar sejajar tengah dengan icon
                                                        child: Text(quantity.toString(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                                      ),
                                                      const SizedBox(width: 10),
                                                      InkWell(
                                                        onTap: () => updateQuantity(quantity + 1),
                                                        child: const Icon(Icons.add_circle_outline, size: 24),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const TableRow(
                                            children: [
                                              SizedBox(height: 10),
                                              SizedBox(height: 10),
                                            ],
                                          ),
                                        ];
                                      }).toList(),
                                    ],
                                  ),
                                ),
                              );
                            },
                          )
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    /// --- Bagian alamat tetap ---
                    Container(
                      padding: const EdgeInsets.only(right: 25, left: 25, top: 18, bottom: 25),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7C684C),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: isProfileLoading
                          ? const Center(child: CircularProgressIndicator(color: Colors.white))
                          : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Image.asset(
                                    "assets/images/pin.png",
                                    width: 20,
                                    height: 20,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "Input Alamat Pengiriman",
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      username.isNotEmpty ? "• " + username : "User",
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white24, // Warna abu-abu transparan/sedikit gelap
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: TextField(
                              controller: _addressController,
                              style: const TextStyle(color: Colors.white, fontSize: 14),
                              cursorColor: Colors.white,
                              keyboardType: TextInputType.text,
                              maxLines: 1,
                              textInputAction: TextInputAction.done,
                              decoration: const InputDecoration(
                                hintText: "Masukkan alamat tujuan",
                                hintStyle: TextStyle(color: Colors.white70),
                                border: InputBorder.none,
                                isDense: true,
                              ),
                            ),
                          ),

                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white24, // Warna abu-abu transparan/sedikit gelap
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: TextField(
                              controller: _phoneController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              style: const TextStyle(color: Colors.white),
                              cursorColor: Colors.white,
                              decoration: const InputDecoration(
                                hintText: "Masukkan Nomor Telepon",
                                hintStyle: TextStyle(color: Colors.white70, fontSize: 13),
                                border: InputBorder.none,
                                isDense: true,
                                // 👇 TAMBAHKAN CONTENT PADDING MINIMAL
                                contentPadding: EdgeInsets.only(top: 0, bottom: 4),
                              ),
                            ),
                          ),

                          const SizedBox(height: 14),
                          const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.info_outline, size: 16, color: Colors.white),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  "Mohon inputkan alamat lengkap beserta kota/kabupaten dan provinsi tujuan",
                                  style: TextStyle(color: Colors.white, fontSize: 14),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    /// --- Shipping Option (diubah) ---
                    Container(
                      padding: const EdgeInsets.only(right: 25, left: 25, top: 18, bottom: 25),
                      decoration: BoxDecoration(
                        color: const Color(0xFF301D02),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Pilih Opsi Pengiriman",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Opsi JNE
                          buildShippingOption("jne", "assets/images/jne.png", "JNE"),

                          // Opsi J&T
                          buildShippingOption("jnt", "assets/images/jnt.png", "J&T"),

                          const SizedBox(height: 16),
                          const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.info_outline, size: 16, color: Colors.white),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  "Untuk pengiriman dalam kota Bandar Lampung tidak dikenakan biaya (Free Ongkir)",
                                  style: TextStyle(color: Colors.white, fontSize: 14),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    /// Order Details
                    Container(
                      padding: const EdgeInsets.only(right: 25, left: 25, top: 18, bottom: 25),
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Detail Pembayaran",
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 16),

                          /// Subtotal
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                "Sub Total :",
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                              ),
                              Text(
                                "Rp ${formatCurrency(getSubTotal())}",
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          /// Biaya Pengiriman
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                "Biaya Pengiriman :",
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                              ),
                              Text(
                                "Rp ${formatCurrency(getShippingCost())}",
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),

                          const SizedBox(height: 8),
                          Divider(color: Colors.grey[400], thickness: 2),
                          const SizedBox(height: 8),

                          /// Total + Checkout button
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Total :",
                                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    "Rp ${formatCurrency(getTotal())}",
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),

                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 0),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onPressed: checkout,
                                child: const Text(
                                  "Checkout",
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          )
                        ],
                      ),
                    ),
                    SizedBox(height: 24),
                  ],
                ),
              ),

            )
        ),

        // 🟢 [NEW] Overlay Loading Screen
        if (isProcessing)
          Positioned.fill(
            child: Container(
              color: Colors.black.withOpacity(0.50), // semi transparan
              child: const Center(
                child: ProcessScreen(),
              ),
            ),
          ),
      ],
    );

  }
}

class DashedBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    const dashWidth = 6.0;
    const dashSpace = 4.0;
    final path = Path();

    // Bikin border putus-putus keliling container
    double startX = 0;
    while (startX < size.width) {
      path.moveTo(startX, 0);
      path.lineTo(startX + dashWidth, 0);
      startX += dashWidth + dashSpace;
    }

    double startY = 0;
    while (startY < size.height) {
      path.moveTo(0, startY);
      path.lineTo(0, startY + dashWidth);
      startY += dashWidth + dashSpace;
    }

    startX = 0;
    while (startX < size.width) {
      path.moveTo(startX, size.height);
      path.lineTo(startX + dashWidth, size.height);
      startX += dashWidth + dashSpace;
    }

    startY = 0;
    while (startY < size.height) {
      path.moveTo(size.width, startY);
      path.lineTo(size.width, startY + dashWidth);
      startY += dashWidth + dashSpace;
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

