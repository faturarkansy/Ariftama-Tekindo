import 'dart:io';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:intl/intl.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import '../widgets/custom_navbar.dart';
import '../widgets/custom_header.dart';
import '../api_client.dart';
import '../widgets/custom_app_notification.dart';
import 'invoice_page.dart';

const String BASE_IMAGE_DOMAIN = "https://api.cvariftamatekindo.my.id";

// 🟢 FUNGSI BARU: Menggunakan showGeneralDialog untuk posisi Top-Center
// 🟢 Update: Pengaturan posisi disamakan dengan cart_page.dart
void showCustomNotification(BuildContext context, AppNotificationType type, String title, String message) {
  final overlayState = Overlay.of(context);

  late OverlayEntry overlayEntry;

  overlayEntry = OverlayEntry(
    builder: (context) => Positioned(
      // Disamakan dengan cart_page.dart (top: 104)
      top: 104.0,
      left: 0,
      right: 0,
      child: Material(
        color: Colors.transparent,
        child: CustomAppNotification(
          type: type,
          title: title,
          message: message,
          onClose: () {
            if (overlayEntry.mounted) {
              overlayEntry.remove();
            }
          },
        ),
      ),
    ),
  );

  overlayState.insert(overlayEntry);

  // Auto remove after 3 seconds
  Future.delayed(const Duration(seconds: 3)).then((value) {
    if (overlayEntry.mounted) {
      overlayEntry.remove();
    }
  });
}

String _buildFullImageUrl(String? relativePath) {
  if (relativePath == null || relativePath.isEmpty) {
    return "";
  }
  final String pathWithForwardSlashes = relativePath.replaceAll('\\', '/');
  // Gunakan Uri.resolve untuk penggabungan yang aman
  try {
    final Uri baseUri = Uri.parse(BASE_IMAGE_DOMAIN);
    return baseUri.resolve(pathWithForwardSlashes).toString();
  } catch (e) {
    debugPrint("Error resolving URL for path: $relativePath, Error: $e");
    return "";
  }
}

class DetailOrderPage extends StatefulWidget {
  final int orderId; // ✅ parameter wajib

  const DetailOrderPage({super.key, required this.orderId});

  @override
  State<DetailOrderPage> createState() => _DetailOrderPageState();
}

class _DetailOrderPageState extends State<DetailOrderPage> {
  int _selectedTabIndex = 0;
  double? totalAmount;
  bool isLoading = true;
  TabController? tabController;
  String? shippingCost;
  List<dynamic> orderItems = [];

  String? snapRedirectUrl;
  WebViewController? paymentWebViewController;
  bool isGettingSnap = false;
  double _webViewHeight = 400.0;

  final List<String> tabs = [
    "Status Pembayaran",
    "Detail Pesanan",
  ];

  @override
  void initState() {
    super.initState();
    fetchOrderDetail(); // ✅ panggil API saat halaman dibuka
  }

  String? orderStatus;
  String? orderDate;
  String? courierName;
  String? trackingNumber;
  String? shippingAddress;

  Future<void> fetchOrderDetail() async {
    try {
      final response = await ApiClient.dio.get("/orders/${widget.orderId}");
      if (response.statusCode == 200 && response.data != null) {
        setState(() {
          orderStatus = response.data['status']; // ← status order
          totalAmount = double.tryParse(response.data['total_amount'].toString());
          orderItems = response.data['items'] ?? [];
          orderDate = response.data['created_at'];
          courierName = response.data['shipping_method'];
          trackingNumber = response.data['tracking_number'];
          shippingAddress = response.data['shipping_address'];
          shippingCost = response.data['shipping_cost'];

          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      print("Error fetching order detail: $e");
      setState(() => isLoading = false);
    }
  }

  Future<void> _getSnapToken() async {
    setState(() => isGettingSnap = true);

    try {
      print("🚀 Mengirim request Snap untuk Order ID: ${widget.orderId}");

      final response = await ApiClient.dio.post(
        "/payments/orders/${widget.orderId}/snap",
        data: {
          "forceNew": true
        },
        options: Options(headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        }),
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        final String redirectUrl = data['redirectUrl'];

        if (redirectUrl.isEmpty) throw Exception("Redirect URL kosong");

        // 🟢 PERUBAHAN UTAMA DI SINI:
        final controller = WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setBackgroundColor(const Color(0x00000000))
          ..setNavigationDelegate(
            NavigationDelegate(
              onNavigationRequest: (NavigationRequest request) {
                final String url = request.url.toLowerCase();

                // Cek apakah URL mengandung kata kunci redirect dari Midtrans
                if (url.contains('finish') ||
                    url.contains('error') ||
                    url.contains('unfinish') ||
                    url.contains('example.com')) {

                  print("🔄 Redirect Deteksi: $url");

                  // 1. Tutup WebView & Reset Tampilan
                  _resetPaymentView();

                  // 2. Refresh data order dari server
                  fetchOrderDetail();

                  // 3. LOGIKA PENENTUAN STATUS & NOTIFIKASI
                  if (url.contains('error') || url.contains('expire') || url.contains('deny')) {
                    showCustomNotification(
                        context,
                        AppNotificationType.error,
                        "Pembayaran Gagal / Expired",
                        "Waktu pembayaran habis."
                    );
                  }
                  // 🟢 PERBAIKAN DI SINI: Deteksi 'unfinish' untuk pembatalan
                  else if (url.contains('unfinish')) {
                    showCustomNotification(
                        context,
                        AppNotificationType.warning, // Gunakan warning atau error sesuai tema
                        "Pembayaran Dibatalkan",
                        "Klik tombol Lakukan Pembayaran untuk membayar kembali."
                    );
                  }
                  else if (url.contains('finish')) {
                    showCustomNotification(
                        context,
                        AppNotificationType.success,
                        "Pembayaran Berhasil",
                        "Transaksi selesai diproses, memuat status terbaru..."
                    );
                  }

                  return NavigationDecision.prevent;
                }

                return NavigationDecision.navigate;
              },
              onWebResourceError: (WebResourceError error) {
                print("WebView Error: ${error.description}");
              },
            ),
          )
          ..loadRequest(Uri.parse(redirectUrl));

        setState(() {
          snapRedirectUrl = redirectUrl;
          paymentWebViewController = controller;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Gagal: ${response.statusMessage}")),
        );
      }
    } catch (e) {
      print("❌ Error Snap: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Terjadi kesalahan sistem.")),
      );
    } finally {
      setState(() => isGettingSnap = false);
    }
  }

  // 🟢 [NEW] Fungsi untuk reset jika link expired atau user ingin menutup
  void _resetPaymentView() {
    setState(() {
      snapRedirectUrl = null;
      paymentWebViewController = null;
    });
  }

  Future<void> cancelOrder() async {
    try {
      final response = await ApiClient.dio.patch("/orders/${widget.orderId}/cancel");

      if (response.statusCode == 200) {
        // ✅ Tampilkan notifikasi sukses
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Pesanan berhasil dibatalkan"),
            backgroundColor: Colors.green,
          ),
        );

        // ✅ Perbarui status agar tampilan berubah
        setState(() {
          orderStatus = 'cancelled';
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Gagal membatalkan pesanan"),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Terjadi kesalahan: $e"),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _submitRatings() async {
    // -------------------------------------------------------------------------
    // 1. TAHAP PENGECEKAN (PRE-CHECK)
    // -------------------------------------------------------------------------
    try {
      // Request ke endpoint cek status rating
      final checkResponse = await ApiClient.dio.get("/products/user/rateable");

      if (checkResponse.statusCode == 200) {
        List<dynamic> rateableData = checkResponse.data;

        // Cari apakah ada data yang match dengan orderId saat ini
        // dan status already_rated nya adalah 1
        bool isAlreadyRated = false;

        for (var item in rateableData) {
          // Pastikan tipe data order_id sesuai (int)
          int dataOrderId = item['order_id'] is int
              ? item['order_id']
              : int.tryParse(item['order_id'].toString()) ?? 0;

          int alreadyRatedStatus = item['already_rated'] is int
              ? item['already_rated']
              : int.tryParse(item['already_rated'].toString()) ?? 0;

          if (dataOrderId == widget.orderId && alreadyRatedStatus == 1) {
            isAlreadyRated = true;
            break; // Hentikan loop jika sudah ketemu status rated
          }
        }

        // Jika bernilai 1 (sudah dirating), tampilkan notifikasi dan batalkan proses
        if (isAlreadyRated) {
          showCustomNotification(
              context,
              AppNotificationType.error, // Menggunakan tipe error (merah)
              "Gagal Mengirim Penilaian",
              "Anda sudah memberikan rating pada produk di pesanan ini."
          );
          return; // ⛔ BERHENTI DI SINI, tidak lanjut ke POST
        }
      }
    } catch (e) {
      // Opsional: Handle jika endpoint cek error (misal koneksi putus)
      print("Error checking rateable status: $e");
    }

    // -------------------------------------------------------------------------
    // 2. TAHAP PENGIRIMAN (POST) - (Hanya jalan jika already_rated == 0)
    // -------------------------------------------------------------------------
    try {
      final int orderId = widget.orderId;
      bool hasSubmitted = false; // Penanda apakah ada rating yang dikirim

      // Loop semua produk di orderItems
      for (var item in orderItems) {
        final int productId = item['product_id'];
        final int rating = _productRatings[productId] ?? 0;
        final String comment = _commentControllers[productId]?.text.trim().isEmpty ?? true
            ? "-"
            : _commentControllers[productId]!.text.trim();

        if (rating > 0) {
          await ApiClient.dio.post(
            "/products/$productId/rating",
            data: {
              "rating": rating,
              "review": comment,
              "orderId": orderId,
            },
          );
          hasSubmitted = true;
        }
      }

      if (hasSubmitted) {
        showCustomNotification(
            context,
            AppNotificationType.success,
            "Berhasil",
            "Terima kasih, penilaian berhasil dikirim!"
        );

        // Opsional: Refresh halaman agar status terupdate
        // fetchOrderDetail();
      } else {
        // Jika user menekan tombol tapi belum memilih bintang satupun
        showCustomNotification(
            context,
            AppNotificationType.warning,
            "Peringatan",
            "Silakan pilih bintang rating terlebih dahulu."
        );
      }

    } catch (e) {
      // Menangani error Dio (seperti 400 Bad Request jika lolos pengecekan awal)
      String errorMessage = "Gagal mengirim penilaian.";
      if (e is DioException) {
        if (e.response?.statusCode == 400) {
          errorMessage = "Anda sudah memberikan rating pada pesanan ini.";
        } else {
          errorMessage = e.response?.statusMessage ?? e.message ?? "Terjadi kesalahan koneksi";
        }
      }

      showCustomNotification(
          context,
          AppNotificationType.error,
          "Gagal",
          errorMessage
      );
    }
  }

  Future<void> _completeOrder(BuildContext context) async {
    // 1. Tampilkan Pop Up Konfirmasi
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.0), // Radius untuk kotak dialog
          ),
          // 🟢 PENYESUAIAN FONT TITLE
          title: const Text(
            'Konfirmasi Penerimaan',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16, // Ukuran font judul diperbesar
              color: Colors.black,
            ),
          ),

          // 🟢 PENYESUAIAN FONT CONTENT
          content: const Text(
            'Apakah anda yakin barang sudah sampai dan diterima? Status pesanan akan diubah menjadi Selesai.',
            style: TextStyle(
              fontSize: 13, // Ukuran font teks konten
              color: Colors.black87,
            ),
          ),
          actions: <Widget>[
            // Tombol 'Tidak'
            TextButton( // Menggunakan TextButton agar tidak terlalu menonjol
              onPressed: () => Navigator.of(context).pop(false), // Memilih Tidak
              child: const Text(
                'Tidak',
                style: TextStyle(
                  color: Colors.black54, // Warna yang lebih kalem
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ),
            // Tombol 'Ya' (Lebih menonjol)
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true), // Memilih Ya
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black, // Warna menonjol
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                elevation: 0,
              ),
              child: const Text(
                'Ya',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirm != true) {
      // Pengguna memilih Tidak atau menutup pop-up
      return;
    }

    // 2. Lakukan PATCH Request ke /orders/:id_orders/complete
    try {
      final response = await ApiClient.dio.patch("/orders/${widget.orderId}/complete");

      if (response.statusCode == 200) {
        // Notifikasi Sukses
        showCustomNotification(
          context,
          AppNotificationType.success,
          'Pesanan Selesai',
          'Pesanan berhasil diselesaikan. Anda kini dapat memberikan penilaian.',
        );

        // Perbarui status dan tab secara otomatis
        setState(() {
          orderStatus = 'completed';
          _selectedTabIndex = 1; // Opsional: pindah ke tab Detail Pesanan/Selesai
        });
        // Panggil fetchOrderDetail untuk memastikan semua data terbaru terambil
        fetchOrderDetail();
      } else {
        // Notifikasi Error dari Server
        showCustomNotification(
          context,
          AppNotificationType.error,
          'Gagal Menyelesaikan Pesanan',
          response.data['message'] ?? "Terjadi kesalahan saat mengubah status.",
        );
      }
    } on DioException catch (e) {
      // Notifikasi Error DIO (jaringan/server error)
      String errorMessage = "Terjadi kesalahan koneksi atau server: ${e.response?.statusCode ?? 'N/A'}";
      print("Error completing order: $e");
      showCustomNotification(
        context,
        AppNotificationType.error,
        'Kesalahan Sistem',
        errorMessage,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (snapRedirectUrl != null && paymentWebViewController != null) {
      // Tampilkan Scaffold khusus untuk Midtrans Snap
      return Scaffold(
        appBar: AppBar(
          title: const Text("Pembayaran", style: TextStyle(color: Colors.black)),
          backgroundColor: Colors.white,
          elevation: 1,
          leading: IconButton(
            icon: const Icon(Icons.close, color: Colors.black),
            onPressed: () {
              // Tutup WebView dan reset state
              _resetPaymentView();
              // Pilihan: refresh data order untuk melihat apakah pembayaran sudah berhasil
              fetchOrderDetail();
            },
          ),
        ),
        // BODY SELURUHNYA DIGANTIKAN DENGAN WEBVIEW
        body: WebViewWidget(controller: paymentWebViewController!),
      );
    }
    return Scaffold(
      backgroundColor: const Color(0xFFFFFFFF),
      bottomNavigationBar: const CustomNavBar(currentIndex: 2),
      appBar: const CustomHeader(height: 70),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Tabs dengan scroll horizontal
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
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
                                const EdgeInsets.symmetric(horizontal: 14),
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
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),

                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    switchInCurve: Curves.easeInOut,
                    switchOutCurve: Curves.easeInOut,
                    child: _selectedTabIndex == 0
                        ? _buildPaymentStatusTab()
                        : _buildOrderDetailTab(),
                  )
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===================== Tab Pembayaran =====================
  Widget _buildPaymentStatusTab() {
    if (orderStatus == 'pending') {
      return _buildPendingPayment();
    } else if (orderStatus == 'confirmed' ||
        orderStatus == 'shipped' ||
        orderStatus == 'completed') {
      return _buildConfirmedPayment();
    } else if (orderStatus == 'cancelled') {
      return SizedBox(
        height: MediaQuery.of(context).size.height * 0.6, // sesuaikan tinggi
        child: const Center(
          child: Text(
            "Pesanan Dibatalkan",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              color: Colors.black54,
            ),
          ),
        ),
      );
    } else {
      return const SizedBox.shrink();
    }
  }

  Widget _buildPendingPayment() {
    final formatter = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
    String totalFormatted = totalAmount != null ? formatter.format(totalAmount) : "Rp 0";
    bool isWebViewActive = snapRedirectUrl != null && paymentWebViewController != null;
    return Column(
      children: [
        // Banner kuning
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.yellow[700],
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 🖼️ Gambar
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: Colors.yellow[700],
                  borderRadius: BorderRadius.circular(8),
                  image: const DecorationImage(
                    image: AssetImage("assets/images/pending.png"),
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // 📝 Teks dibungkus Expanded agar bisa wrap otomatis
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Text(
                      "Menunggu Pembayaran",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.black,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      "Lakukan pembayaran sesuai dengan metode yang dipilih",
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 11,
                        color: Colors.black,
                      ),
                      softWrap: true,
                      overflow: TextOverflow.visible,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 📦 Bagian Detail Produk
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.black),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 🟢 Teks Judul dengan Padding Horizontal
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    "Detail Produk",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),

                // 🟢 Divider setelah judul (tanpa padding)
                const Divider(height: 20, color: Colors.black26),

                // 🔁 Daftar Produk (masing-masing item dengan padding horizontal)
                ...orderItems.map((item) {
                  String name = item['product_name'] ?? '';
                  int qty = item['quantity'] ?? 0;
                  double price =
                      double.tryParse(item['price_at_time'].toString()) ?? 0;
                  double subtotal =
                      double.tryParse(item['subtotal'].toString()) ?? 0;
                  final String imageUrl = _buildFullImageUrl(item['image_url']);

                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: Colors.grey[300],
                                borderRadius: BorderRadius.circular(8),
                                image: item['image_url'] != null
                                    ? DecorationImage(
                                  image: NetworkImage(
                                    imageUrl,
                                  ),
                                  fit: BoxFit.cover,
                                )
                                    : null,
                              ),
                              child: item['image_url'] == null
                                  ? const Icon(Icons.image_not_supported)
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text("x$qty  ${formatter.format(price)}"),
                                ],
                              ),
                            ),
                            Text(
                              formatter.format(subtotal),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),

                      // 🔹 Divider antar produk tanpa padding
                      const Divider(height: 20, color: Colors.black26),
                    ],
                  );
                }).toList(),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Biaya Pengiriman",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        shippingCost != null
                            ? formatter.format(double.tryParse(shippingCost!) ?? 0)
                            : "Rp 0",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                const Divider(height: 20, color: Colors.black26),
                const SizedBox(height: 2),
                // 💰 Total Transaksi (dengan padding horizontal)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Total Transaksi",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        totalFormatted,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            // Jika isGettingSnap (loading) atau isWebViewActive (webview muncul) -> Disable tombol
            onPressed: (isGettingSnap || isWebViewActive) ? null : _getSnapToken,
            style: ElevatedButton.styleFrom(
              // Ubah warna jadi abu-abu jika disable
              backgroundColor: (isGettingSnap || isWebViewActive) ? Colors.grey : Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: isGettingSnap
                ? const SizedBox(
                height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : Text(
              isWebViewActive ? "Selesaikan Pembayaran di Bawah" : "Lakukan Pembayaran",
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ),

        const SizedBox(height: 14),

        // 🟢 [NEW] WebView Midtrans Snap
        if (isWebViewActive) ...[
          Container(
            // Gunakan tinggi 85% dari layar agar pas, tidak terlalu kecil/panjang
            height: 850,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.black26),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: WebViewWidget(
                controller: paymentWebViewController!,
                // 👇 INI KUNCI AGAR BISA SCROLL DI DALAM SINGLECHILDSCROLLVIEW
                gestureRecognizers: Set()
                  ..add(Factory<VerticalDragGestureRecognizer>(
                        () => VerticalDragGestureRecognizer(),
                  )),
              ),
            ),
          ),

          const SizedBox(height: 8),

          TextButton.icon(
            onPressed: _resetPaymentView,
            icon: const Icon(Icons.refresh, size: 16, color: Colors.red),
            label: const Text(
              "Halaman error? Klik untuk muat ulang",
              style: TextStyle(color: Colors.red, fontSize: 12),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Tombol batalkan pesanan (Hanya muncul jika webview tidak aktif agar tidak menumpuk)
        if (!isWebViewActive)
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: cancelOrder,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text("Batalkan Pesanan", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildConfirmedPayment() {
    final formatter = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
    String totalFormatted =
    totalAmount != null ? formatter.format(totalAmount) : "Rp 0";
    return Column(
      children: [
        // Banner hijau
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF12CA08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center, // ✅ Baru ditambahkan → Rata tengah horizontal
            crossAxisAlignment: CrossAxisAlignment.center, // ✅ Baru ditambahkan → Rata tengah vertikal
            children: [
              // ✅ Gambar dari assets
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: const Color(0xFF12CA08),
                  borderRadius: BorderRadius.circular(8),
                  image: const DecorationImage(
                    image: AssetImage("assets/images/confirmed.png"),
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center, // ✅ Baru ditambahkan → Agar teks ikut rata tengah
                  children: [
                    Text(
                      "Pembayaran Selesai",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 4), // ✅ Spasi kecil antar teks
                    Text(
                      "Pesanan Anda Sedang Kami Kemas",
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 11,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 📦 Bagian Detail Produk
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.black),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 🟢 Teks Judul dengan Padding Horizontal
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    "Detail Produk",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),

                // 🟢 Divider setelah judul (tanpa padding)
                const Divider(height: 20, color: Colors.black26),

                // 🔁 Daftar Produk (masing-masing item dengan padding horizontal)
                ...orderItems.map((item) {
                  String name = item['product_name'] ?? '';
                  int qty = item['quantity'] ?? 0;
                  double price =
                      double.tryParse(item['price_at_time'].toString()) ?? 0;
                  double subtotal =
                      double.tryParse(item['subtotal'].toString()) ?? 0;
                  final String imageUrl = _buildFullImageUrl(item['image_url']);

                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: Colors.grey[300],
                                borderRadius: BorderRadius.circular(8),
                                image: item['image_url'] != null
                                    ? DecorationImage(
                                  image: NetworkImage(
                                    imageUrl,
                                  ),
                                  fit: BoxFit.cover,
                                )
                                    : null,
                              ),
                              child: item['image_url'] == null
                                  ? const Icon(Icons.image_not_supported)
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text("x$qty  ${formatter.format(price)}"),
                                ],
                              ),
                            ),
                            Text(
                              formatter.format(subtotal),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),

                      // 🔹 Divider antar produk tanpa padding
                      const Divider(height: 20, color: Colors.black26),
                    ],
                  );
                }).toList(),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Biaya Pengiriman",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        shippingCost != null
                            ? formatter.format(double.tryParse(shippingCost!) ?? 0)
                            : "Rp 0",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                const Divider(height: 20, color: Colors.black26),
                const SizedBox(height: 2),
                // 💰 Total Transaksi (dengan padding horizontal)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Total Transaksi",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        totalFormatted,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 24),
      ],
    );
  }

  // ===================== Tab Order Detail =====================
  Widget _buildOrderDetailTab() {
    if (orderStatus == 'pending') {
      return SizedBox(
        height: MediaQuery.of(context).size.height * 0.6, // sesuaikan tinggi
        child: const Center(
          child: Text(
            "Produk belum dibayar",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              color: Colors.black54,
            ),
          ),
        ),
      );

    } else if (orderStatus == 'confirmed') {
      return _buildPackedView();
    } else if (orderStatus == 'shipped') {
      return _buildShippingView();
    } else if (orderStatus == 'completed') {
      return _buildCompleteView();
    } else if (orderStatus == 'cancelled') {
      return SizedBox(
        height: MediaQuery.of(context).size.height * 0.6, // sesuaikan tinggi
        child: const Center(
          child: Text(
            "Pesanan Dibatalkan",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              color: Colors.black54,
            ),
          ),
        ),
      );
    } else {
      return const SizedBox.shrink();
    }
  }


  Widget _buildPackedView() {
    final formatter = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
    String totalFormatted = totalAmount != null ? formatter.format(totalAmount) : "Rp 0";

    // 🔹 Gunakan data dari API atau fallback ke default
    String orderDateFormatted = orderDate != null
        ? DateFormat('d-MM-yyyy').format(DateTime.parse(orderDate!))
        : "-";
    String courier = courierName ?? "-";
    String tracking = trackingNumber ?? "-";
    String address = shippingAddress ?? "-";

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Banner hitam
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 🖼️ Gambar
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(8),
                  image: const DecorationImage(
                    image: AssetImage("assets/images/packed.png"),
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // 📝 Teks dibungkus Expanded agar bisa wrap otomatis
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Dikemas",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      "Pengemasan Akan Memakan Waktu 1-2 hari. Mohon ditunggu.",
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 11,
                        color: Colors.white,

                      ),
                      softWrap: true,          // ✅ Agar teks bisa turun ke bawah
                      overflow: TextOverflow.visible, // ✅ Hindari overflow
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 🧾 Bagian Detail Pesanan
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.black),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Detail Pesanan",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text("Tanggal Pemesanan : "),
                  Text(
                    orderDateFormatted,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Text("Kurir Pengiriman : "),
                  Text(
                    courier,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => InvoicePage(orderId: widget.orderId),
                    ),
                  );
                },
                child: const Text(
                  "Lihat INVOICE",
                  style: TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.bold,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 📦 Bagian Detail Produk
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.black),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 🟢 Teks Judul dengan Padding Horizontal
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    "Detail Produk",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),

                // 🟢 Divider setelah judul (tanpa padding)
                const Divider(height: 20, color: Colors.black26),

                // 🔁 Daftar Produk (masing-masing item dengan padding horizontal)
                ...orderItems.map((item) {
                  String name = item['product_name'] ?? '';
                  int qty = item['quantity'] ?? 0;
                  double price =
                      double.tryParse(item['price_at_time'].toString()) ?? 0;
                  double subtotal =
                      double.tryParse(item['subtotal'].toString()) ?? 0;
                  final String imageUrl = _buildFullImageUrl(item['image_url']);

                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: Colors.grey[300],
                                borderRadius: BorderRadius.circular(8),
                                image: item['image_url'] != null
                                    ? DecorationImage(
                                  image: NetworkImage(
                                    imageUrl,
                                  ),
                                  fit: BoxFit.cover,
                                )
                                    : null,
                              ),
                              child: item['image_url'] == null
                                  ? const Icon(Icons.image_not_supported)
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text("x$qty  ${formatter.format(price)}"),
                                ],
                              ),
                            ),
                            Text(
                              formatter.format(subtotal),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),

                      // 🔹 Divider antar produk tanpa padding
                      const Divider(height: 20, color: Colors.black26),
                    ],
                  );
                }).toList(),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Biaya Pengiriman",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        shippingCost != null
                            ? formatter.format(double.tryParse(shippingCost!) ?? 0)
                            : "Rp 0",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                const Divider(height: 20, color: Colors.black26),
                const SizedBox(height: 2),
                // 💰 Total Transaksi (dengan padding horizontal)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Total Transaksi",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        totalFormatted,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24)
      ],
    );
  }


  // ================== Tab Dikirim ==================
  Widget _buildShippingView() {
    final formatter = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
    String totalFormatted = totalAmount != null ? formatter.format(totalAmount) : "Rp 0";

    // 🔹 Gunakan data dari API atau fallback ke default
    String orderDateFormatted = orderDate != null
        ? DateFormat('d-MM-yyyy').format(DateTime.parse(orderDate!))
        : "-";
    String courier = courierName ?? "-";
    String tracking = trackingNumber ?? "-";
    String address = shippingAddress ?? "-";

    String? trackingUrl;
    if (courier.toUpperCase() == "JNE") {
      trackingUrl = "https://www.jne.co.id/tracking-package";
    } else if (courier.toUpperCase() == "JNT" || courier.toUpperCase() == "J&T") {
      trackingUrl = "https://jet.co.id/track";
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Banner hitam
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center, // ✅ Baru ditambahkan → Rata tengah horizontal
            crossAxisAlignment: CrossAxisAlignment.center, // ✅ Baru ditambahkan → Rata tengah vertikal
            children: [
              // ✅ Gambar dari assets
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(8),
                  image: const DecorationImage(
                    image: AssetImage("assets/images/shipped.png"),
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(width: 12),

              Flexible(
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center, // ✅ Baru ditambahkan → Agar teks ikut rata tengah
                  children: [
                    Text(
                      "Dikirim",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 4), // ✅ Spasi kecil antar teks
                    Text(
                      "Pesanan Sedang Dalam Masa Perjalanan",
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 11,
                        color: Colors.white,
                      ),
                      softWrap: true,          // ✅ Agar teks bisa turun ke bawah
                      overflow: TextOverflow.visible,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // 🧾 Bagian Detail Pesanan
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.black),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Detail Pesanan",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text("Tanggal Pemesanan : "),
                  Text(
                    orderDateFormatted,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Text("Kurir Pengiriman : "),
                  Text(
                    courier,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Text("Nomor Resi Pengiriman : "),
                  Text(
                    tracking,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(width: 8), // Memberi jarak antara teks dan icon
                  GestureDetector(
                    onTap: () {
                      if (tracking != "-") {
                        Clipboard.setData(ClipboardData(text: tracking)).then((_) {
                          showCustomNotification(
                              context,
                              AppNotificationType.info,
                              "Berhasil",
                              "Nomor resi telah disalin ke clipboard."
                          );
                        });
                      }
                    },
                    child: Icon(
                      Icons.copy,
                      size: 18,
                      color: tracking == "-" ? Colors.grey : Colors.black,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Alamat Tujuan : "),
                  Expanded(
                    child: Text(
                      address,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => InvoicePage(orderId: widget.orderId),
                    ),
                  );
                },
                child: const Text(
                  "Lihat INVOICE",
                  style: TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.bold,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 📦 Bagian Detail Produk
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.black),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 🟢 Teks Judul dengan Padding Horizontal
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    "Detail Produk",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),

                // 🟢 Divider setelah judul (tanpa padding)
                const Divider(height: 20, color: Colors.black26),

                // 🔁 Daftar Produk (masing-masing item dengan padding horizontal)
                ...orderItems.map((item) {
                  String name = item['product_name'] ?? '';
                  int qty = item['quantity'] ?? 0;
                  double price =
                      double.tryParse(item['price_at_time'].toString()) ?? 0;
                  double subtotal =
                      double.tryParse(item['subtotal'].toString()) ?? 0;
                  final String imageUrl = _buildFullImageUrl(item['image_url']);

                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: Colors.grey[300],
                                borderRadius: BorderRadius.circular(8),
                                image: item['image_url'] != null
                                    ? DecorationImage(
                                  image: NetworkImage(
                                    imageUrl,
                                  ),
                                  fit: BoxFit.cover,
                                )
                                    : null,
                              ),
                              child: item['image_url'] == null
                                  ? const Icon(Icons.image_not_supported)
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text("x$qty  ${formatter.format(price)}"),
                                ],
                              ),
                            ),
                            Text(
                              formatter.format(subtotal),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),

                      // 🔹 Divider antar produk tanpa padding
                      const Divider(height: 20, color: Colors.black26),
                    ],
                  );
                }).toList(),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Biaya Pengiriman",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        shippingCost != null
                            ? formatter.format(double.tryParse(shippingCost!) ?? 0)
                            : "Rp 0",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                const Divider(height: 20, color: Colors.black26),
                const SizedBox(height: 2),
                // 💰 Total Transaksi (dengan padding horizontal)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Total Transaksi",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        totalFormatted,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        const Text(
          "Masukkan nomor resi ke tampilan dibawah ini untuk melacak pengiriman",
          style: TextStyle(fontWeight: FontWeight.w500),
        ),

        const SizedBox(height: 12),

        // WebView Tracking pakai WebViewWidget
        SizedBox(
          height: 760,
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.black, width: 1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: trackingUrl != null
                  ? WebViewWidget(
                controller: WebViewController()
                  ..setJavaScriptMode(JavaScriptMode.unrestricted)
                  ..loadRequest(Uri.parse(trackingUrl!)),
              )
                  : const Center(
                child: Text(
                  "Metode pengiriman tidak dikenali",
                  style: TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => _completeOrder(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            ),
            child: const Text(
              "Selesaikan Pesanan",
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  // ================== Tab Selesai ==================
  Map<int, int> _productRatings = {}; // productId -> rating
  Map<int, TextEditingController> _commentControllers = {}; // productId -> comment controller
  int _serviceRating = 0;
  final TextEditingController _serviceCommentController = TextEditingController();
  Widget _buildCompleteView() {
    final formatter = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
    String totalFormatted = totalAmount != null ? formatter.format(totalAmount) : "Rp 0";

    // 🔹 Gunakan data dari API atau fallback ke default
    String orderDateFormatted = orderDate != null
        ? DateFormat('d-MM-yyyy').format(DateTime.parse(orderDate!))
        : "-";
    String courier = courierName ?? "-";
    String tracking = trackingNumber ?? "-";
    String address = shippingAddress ?? "-";

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Banner hitam
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center, // ✅ Baru ditambahkan → Rata tengah horizontal
              crossAxisAlignment: CrossAxisAlignment.center, // ✅ Baru ditambahkan → Rata tengah vertikal
              children: [
                // ✅ Gambar dari assets
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(8),
                    image: const DecorationImage(
                      image: AssetImage("assets/images/completed.png"),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center, // ✅ Baru ditambahkan → Agar teks ikut rata tengah
                    children: [
                      Text(
                        "Selesai",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 4), // ✅ Spasi kecil antar teks
                      Text(
                        "Pesanan Sudah Sampai di Alamat Tujuan",
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 11,
                          color: Colors.white,
                        ),
                        softWrap: true,          // ✅ Agar teks bisa turun ke bawah
                        overflow: TextOverflow.visible,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 🧾 Bagian Detail Pesanan
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.black),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Detail Pesanan",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text("Tanggal Pemesanan : "),
                    Text(
                      orderDateFormatted,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Text("Kurir Pengiriman : "),
                    Text(
                      courier,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Text("Nomor Resi Pengiriman : "),
                    Text(
                      tracking,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Alamat Tujuan : "),
                    Expanded(
                      child: Text(
                        address,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => InvoicePage(orderId: widget.orderId),
                      ),
                    );
                  },
                  child: const Text(
                    "Lihat INVOICE",
                    style: TextStyle(
                      color: Colors.green,
                      fontWeight: FontWeight.bold,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Detail Produk
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.black),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 🟢 Teks Judul dengan Padding Horizontal
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      "Detail Produk",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),

                  // 🟢 Divider setelah judul (tanpa padding)
                  const Divider(height: 20, color: Colors.black26),

                  // 🔁 Daftar Produk (masing-masing item dengan padding horizontal)
                  ...orderItems.map((item) {
                    String name = item['product_name'] ?? '';
                    int qty = item['quantity'] ?? 0;
                    double price =
                        double.tryParse(item['price_at_time'].toString()) ?? 0;
                    double subtotal =
                        double.tryParse(item['subtotal'].toString()) ?? 0;
                    final String imageUrl = _buildFullImageUrl(item['image_url']);
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  color: Colors.grey[300],
                                  borderRadius: BorderRadius.circular(8),
                                  image: item['image_url'] != null
                                      ? DecorationImage(
                                    image: NetworkImage(
                                      // 🌟 MENGGUNAKAN HELPER BARU
                                      imageUrl,
                                    ),
                                    fit: BoxFit.cover,
                                  )
                                      : null,
                                ),
                                child: item['image_url'] == null
                                    ? const Icon(Icons.image_not_supported)
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text("x$qty  ${formatter.format(price)}"),
                                  ],
                                ),
                              ),
                              Text(
                                formatter.format(subtotal),
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),

                        // 🔹 Divider antar produk tanpa padding
                        const Divider(height: 20, color: Colors.black26),
                      ],
                    );
                  }).toList(),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Biaya Pengiriman",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          shippingCost != null
                              ? formatter.format(double.tryParse(shippingCost!) ?? 0)
                              : "Rp 0",
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Divider(height: 20, color: Colors.black26),
                  const SizedBox(height: 2),
                  // 💰 Total Transaksi (dengan padding horizontal)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Total Transaksi",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          totalFormatted,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.black),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Beri Penilaian",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 12),

                // 🔁 Daftar produk
                ...orderItems.map((item) {
                  final int productId = item['product_id'];
                  final String productName = item['product_name'] ?? 'Produk';

                  // ✅ Jangan buat controller baru setiap build
                  if (!_commentControllers.containsKey(productId)) {
                    _commentControllers[productId] = TextEditingController();
                  }
                  final commentController = _commentControllers[productId]!;

                  // ✅ Pastikan rating tetap tersimpan
                  _productRatings[productId] = _productRatings[productId] ?? 0;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.black26),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Nama Produk + Rating
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              productName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            _buildStarRating(
                              rating: _productRatings[productId]!,
                              onRatingChanged: (value) {
                                setState(() {
                                  _productRatings[productId] = value;
                                });
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: commentController,
                          decoration: InputDecoration(
                            hintText: "Beri komentar di sini ....",
                            contentPadding:
                            const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),

                // Tombol Kirim
                Align(
                  alignment: Alignment.center,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.brown.shade900,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 10,
                      ),
                    ),
                    onPressed: _submitRatings,
                    child: const Text("Kirim"),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // 🆕 Widget reusable untuk menampilkan rating bintang yang bisa diklik
  Widget _buildStarRating({
    required int rating,
    required Function(int) onRatingChanged,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        int starIndex = index + 1;
        bool isFilled = starIndex <= rating;

        return GestureDetector(
          onTap: () {
            onRatingChanged(starIndex);
          },
          child: Icon(
            Icons.star,
            color: isFilled ? Colors.amber : Colors.white,
            size: 28,
            shadows: [
              Shadow(
                blurRadius: 3,
                color: Colors.black,
              ),
            ],
          ),
        );
      }),
    );
  }
}
