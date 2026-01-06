import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_cached_pdfview/flutter_cached_pdfview.dart';
import 'dart:io'; // Untuk Platform.isAndroid
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:dio/dio.dart';

import '../widgets/custom_navbar.dart';
import '../widgets/custom_header.dart';
import '../widgets/custom_app_notification.dart';
import '../api_client.dart';

class ServicesPage extends StatefulWidget {
  const ServicesPage({super.key});

  @override
  State<ServicesPage> createState() => _ServicesPageState();
}

// 🟢 CLASS BARU UNTUK KOMENTAR TIMELINE (Diadaptasi dari sisi Admin)
class TimelineCommentSection extends StatefulWidget {
  final int timelineId;
  final int consultationId;
  final int contractId;

  const TimelineCommentSection({
    super.key,
    required this.timelineId,
    required this.consultationId,
    required this.contractId,
  });

  @override
  State<TimelineCommentSection> createState() => _TimelineCommentSectionState();
}

class _TimelineCommentSectionState extends State<TimelineCommentSection> {
  List<dynamic> comments = [];
  bool isLoadingComments = true;
  final TextEditingController commentController = TextEditingController();
  bool isSubmittingComment = false;
  // Di sisi customer, kolom input akan selalu tersedia, jadi kita tidak perlu state hasCustomerCommented

  @override
  void initState() {
    super.initState();
    fetchComments();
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
    Future.delayed(const Duration(seconds: 3)).then((_) {
      if (overlay.mounted) overlay.remove();
    });
  }

  // 🟢 FUNGSI FETCH COMMENTS
  Future<void> fetchComments() async {
    setState(() => isLoadingComments = true);
    try {
      final response = await ApiClient.dio.get(
        "/consultations/${widget.consultationId}/contracts/${widget.contractId}/timeline/${widget.timelineId}/comments",
      );

      final List<dynamic> fetchedComments = response.data['comments'] ?? [];

      setState(() {
        // Asumsikan backend mengembalikan urutan yang benar (lama ke baru)
        comments = fetchedComments;
        isLoadingComments = false;
      });

    } on DioException catch (e) {
      print("Gagal memuat komentar: ${e.message}");
      if (mounted) {
        _showNotification(
            AppNotificationType.error,
            "Gagal",
            'Gagal memuat komentar: ${e.response?.data['message'] ?? e.message}'
        );
      }
      setState(() => isLoadingComments = false);
    } catch (e) {
      setState(() => isLoadingComments = false);
    }
  }

  // 🟢 FUNGSI SUBMIT KOMENTAR
  Future<void> submitComment() async {
    final message = commentController.text.trim();
    if (message.isEmpty) return;

    setState(() => isSubmittingComment = true);

    try {
      await ApiClient.dio.post(
        "/consultations/${widget.consultationId}/contracts/${widget.contractId}/timeline/${widget.timelineId}/comments",
        data: {
          "message": message,
          // Catatan: author_type: user otomatis dari token Customer yang dipakai
        },
      );

      commentController.clear();
      if (mounted) {
        _showNotification(AppNotificationType.success, "Berhasil", "Komentar terkirim!");
      }

      await fetchComments(); // Refresh daftar komentar

    } on DioException catch (e) {
      String msg = "Gagal mengirim komentar";
      if (e.response?.data is Map) {
        msg = e.response?.data['message']?.toString() ?? e.message ?? msg;
      }
      if (mounted) {
        _showNotification(AppNotificationType.error, "Gagal", msg);
      }
    } finally {
      setState(() => isSubmittingComment = false);
    }
  }


  // 🟢 WIDGET KOMENTAR ITEM
  Widget _buildCommentItem(Map<String, dynamic> comment) {
    // Di sisi customer, role yang tampil harus Admin atau Customer/Saya
    final isCustomer = comment['author_type'] == 'user';
    final name = isCustomer ? 'Saya' : (comment['author_name'] == 'System Administrator' ? 'Admin' : comment['author_name'] ?? 'Admin');
    final message = comment['message'] ?? 'Tidak ada pesan';
    final timeRaw = comment['created_at'];
    String formattedTime = '-';

    if (timeRaw != null) {
      try {
        // Ganti toLocal() jika server kirim waktu lokal, jika tidak, pakai saja.
        final dt = DateTime.parse(timeRaw).toLocal();
        formattedTime = DateFormat('HH:mm, d MMM').format(dt);
      } catch (_) {
        formattedTime = '-';
      }
    }

    return Align(
      alignment: isCustomer ? Alignment.centerRight : Alignment.centerLeft, // Customer (Saya) di kanan
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.5),
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 0),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: isCustomer ? const Color(0xFF3B1F0E) : Colors.white, // Customer berwarna gelap
            borderRadius: BorderRadius.circular(12).copyWith(
              topRight: isCustomer ? const Radius.circular(4) : const Radius.circular(12),
              topLeft: isCustomer ? const Radius.circular(12) : const Radius.circular(4),
            ),
            border: Border.all(color: isCustomer ? const Color(0xFF3B1F0E) : Colors.grey.shade300)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: isCustomer ? Colors.white : Colors.black,
                  ),
                ),
                Text(
                  formattedTime,
                  style: TextStyle(fontSize: 10, color: isCustomer ? Colors.grey[300] : Colors.grey),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(message, style: TextStyle(fontSize: 13, color: isCustomer ? Colors.white : Colors.black)),
          ],
        ),
      ),
    );
  }

  // 🟢 WIDGET SECTION KOMENTAR UTAMA
  Widget _buildCommentSection() {

    // Di sisi customer, input selalu tersedia, tidak ada logika `isInputDisabled` seperti di Admin.
    final inputDecoration = InputDecoration(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: Colors.black, width: 1),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      hintText: isSubmittingComment ? "Mengirim komentar..." : "Ketik komentar Anda disini...",
      hintStyle: const TextStyle(fontSize: 13, color: Colors.grey),
      fillColor: Colors.white,
      filled: true,
      enabled: !isSubmittingComment,
      isDense: true,
    );

    // Konten Daftar Komentar
    Widget commentListContent;
    if (isLoadingComments) {
      commentListContent = const Center(child: Padding(padding: EdgeInsets.all(20.0), child: CircularProgressIndicator(strokeWidth: 2)));
    } else if (comments.isEmpty) {
      commentListContent = const Center(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: Text(
            "Belum ada komentar. Jadilah yang pertama berkomentar!",
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54, fontSize: 12),
          ),
        ),
      );
    } else {
      commentListContent = ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: comments.length,
        itemBuilder: (context, index) => _buildCommentItem(comments[index]),
      );
    }


    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Diskusi Timeline", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        const SizedBox(height: 8),

        // Daftar Komentar
        Container(
          constraints: const BoxConstraints(maxHeight: 300),
          padding: comments.isEmpty && !isLoadingComments ? null : const EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
          decoration: BoxDecoration(
            color: comments.isEmpty ? Colors.grey[200] : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: comments.isNotEmpty ? Border.all(color: Colors.black) : null,
          ),
          child: SingleChildScrollView(
            child: commentListContent,
          ),
        ),

        // Input Balasan
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: TextField(
                controller: commentController,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                enabled: !isSubmittingComment,
                style: const TextStyle(fontSize: 13),
                decoration: inputDecoration,
              ),
            ),
            const SizedBox(width: 8),

            ElevatedButton(
              onPressed: isSubmittingComment ? null : submitComment,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF301D02),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                disabledBackgroundColor: Colors.grey,
              ),
              child: isSubmittingComment
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text("Kirim", style: TextStyle(fontSize: 13)),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _buildCommentSection();
  }
}

String buildDesc(Map item) {
  final service = item["service_name"] ?? "-";
  final category = item["design_category_name"];
  final style = item["design_style_name"];

  // Jika category dan style sama-sama null → tampilkan hanya service
  if ((category == null || category.isEmpty) &&
      (style == null || style.isEmpty)) {
    return service;
  }

  // Jika hanya category yang null → tampilkan tanpa strip pertama
  if ((category == null || category.isEmpty) &&
      (style != null && style.isNotEmpty)) {
    return "$service - $style";
  }

  // Jika hanya style yang null → tampilkan tanpa strip terakhir
  if ((style == null || style.isEmpty) &&
      (category != null && category.isNotEmpty)) {
    return "$service - $category";
  }

  // Jika semua ada → tampilkan lengkap
  return "$service - $category - $style";
}

const String BASE_URL_HARDCODE = "https://api.cvariftamatekindo.my.id";


// 🌟 FUNGSI BARU UNTUK MEMBUAT URL YANG AMAN DENGAN HARDCODE
String _buildFullUrl(String relativePath) {
  // Ganti backslash jika ada (seperti pada path Windows/Laravel)
  final cleanPath = relativePath.replaceAll('\\', '/');

  // Gunakan Uri.resolve untuk penggabungan yang aman (mengatasi double slash)
  try {
    final Uri baseUri = Uri.parse(BASE_URL_HARDCODE);
    return baseUri.resolve(cleanPath).toString();
  } catch (e) {
    print("Error resolving URL for path: $relativePath, Error: $e");
    return relativePath; // Kembalikan path asli jika gagal (untuk error debugging)
  }
}

Widget _buildImageBoxFromAdmin(String? url) {
  if (url == null) {
    return Container(
      height: 120,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.black),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Center(child: Text("Tidak ada gambar")),
    );
  }
  final fullImageUrl = _buildFullUrl(url);
  return Container(
    height: 120,
    decoration: BoxDecoration(
      border: Border.all(color: Colors.black),
      borderRadius: BorderRadius.circular(12),
      image: DecorationImage(
        image: NetworkImage(fullImageUrl),
        fit: BoxFit.cover,
      ),
    ),
  );
}


String getImageUrl(String path) {
  final apiBase = ApiClient.dio.options.baseUrl; // ex: https://xxx.ngrok-free.app/api
  final base = apiBase.replaceFirst("/api", ""); // jadikan: https://xxx.ngrok-free.app
  return "$base/$path";
}

String translateStatus(String raw) {
  switch (raw) {
    case "pending":
      return "Menunggu";
    case "confirmed":
      return "Diterima";
    case "cancelled":
      return "Batal";
    case "contract_uploaded":
    case "timeline_in_progress":
    case "in_progress":
    case "completed":
    case "awaiting_payment":
    case "finalized":
  return "Memiliki Kontrak";
    default:
      return raw;
  }
}

Color statusColor(String raw) {
  switch (raw) {
    case "pending":
      return Colors.yellow[700]!;
    case "cancelled":
      return Colors.red;
    case "confirmed":
      return Colors.green;
    case "contract_uploaded":
    case "timeline_in_progress":
    case "in_progress":
    case "completed":
    case "awaiting_payment":
    case "finalized":
      return Colors.black;
    default:
      return Colors.grey;
  }
}

Color statusTextColor(String raw) {
  switch (raw) {
    case "completed": // Selesai
    case "cancelled": // Batal
    case "contract_uploaded":
    case "timeline_in_progress":
    case "in_progress":
    case "awaiting_payment":
    case "finalized":
    case "confirmed":
      return Colors.white;
    case "pending": // Menunggu
    default:
      return Colors.black;
  }
}

String translateStatusContract(Map<String, dynamic> item) {
  String raw = item['status'] ?? '';
  String paymentStatus = item['payment_status'] ?? ''; // Pastikan field ini ada di API

  // 🟢 LOGIKA BARU SESUAI REQUEST
  if (raw == 'awaiting_payment') {
    if (paymentStatus == 'awaiting_payment') {
      return "Menunggu Pembayaran DP";
    } else if (paymentStatus == 'not_ready_final') {
      return "Pembayaran DP Lunas";
    } else if (paymentStatus == 'awaiting_final_payment') {
      return "Menunggu Pembayaran Akhir";
    } else if (paymentStatus == 'paid') {
      return "Pembayaran Akhir Lunas";
    } return "Menunggu Pembayaran"; // Default fallback
  }

  // LOGIKA LAMA (Switch Case)
  switch (raw) {
    case "timeline_in_progress":
      return "Dalam Pengerjaan";
    case "in_progress":
      return "Menunggu Pelunasan";
    case "completed":
      return "Selesai";
    case "finalized":
      return "Finalisasi";
    case "contract_uploaded":
      return "Memiliki kontrak";
    case "pending":
      return "Menunggu";
    case "cancelled":
      return "Batal";
    case "confirmed":
      return "Diterima";
    default:
      return raw;
  }
}

Color statusColorContract(Map<String, dynamic> item) {
  String raw = item['status'] ?? '';
  String paymentStatus = item['payment_status'] ?? '';

  // 🌟 LOGIKA KHUSUS: Jika Awaiting Payment, cek status pelunasan detail
  if (raw == 'awaiting_payment') {
    if (paymentStatus == 'not_ready_final' || paymentStatus == 'paid') {
      return Colors.green; // 🌟 HITAM jika DP Lunas atau Akhir Lunas
    }
    return Colors.yellow[700]!; // Kuning untuk yang masih menunggu pembayaran
  }

  // LOGIKA LAMA (untuk status non-awaiting_payment)
  switch (raw) {
    case "timeline_in_progress": return Colors.black;
    case "in_progress":
    case "pending": return Colors.yellow[700]!;
    case "completed":
    case "confirmed": return Colors.green;
    case "finalized":
    case "contract_uploaded": return Colors.black;
    case "cancelled": return Colors.red;
    default: return Colors.grey;
  }
}

Color statusTextColorContract(Map<String, dynamic> item) {
  String raw = item['status'] ?? '';
  String paymentStatus = item['payment_status'] ?? '';

  // 🌟 LOGIKA KHUSUS: Jika Awaiting Payment dan lunas, teks harus putih
  if (raw == 'awaiting_payment') {
    if (paymentStatus == 'not_ready_final' || paymentStatus == 'paid') {
      return Colors.white; // 🌟 PUTIH jika DP Lunas atau Akhir Lunas
    }
    return Colors.black; // Hitam untuk status menunggu pembayaran (background kuning)
  }

  // LOGIKA LAMA (untuk status non-awaiting_payment)
  if (['pending', 'in_progress', 'awaiting_payment'].contains(raw)) return Colors.black;
  return Colors.white;
}

// --- Status Helpers (Item Timeline) ---
String translateStatusTimeline(String raw) {
  switch (raw) {
    case "pending": return "Sedang Dikerjakan";
    case "in_progress": return "Progress Selesai";
    case "completed": return "Progress Selesai";
    case "cancel": return "Batal";
    default: return raw;
  }
}

Color statusColorTimeline(String raw) {
  switch (raw) {
    case "pending": return Colors.black;
    case "in_progress":
    case "completed": return Colors.green;
    case "cancel": return Colors.red;
    default: return Colors.grey;
  }
}

Color statusTextColorTimeline(String raw) {
  return Colors.white;
}

final _rupiahFormatter = NumberFormat.currency(
  locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0,
);

class _ServicesPageState extends State<ServicesPage> {
  int _selectedTabIndex = 0;

  final List<String> tabs = [
    "Konsultasi",
    "Timeline",
  ];

  List<dynamic> consultations = [];
  bool isLoading = false;
  int? expandedIndex;
  Set<int> _expandedTimelineIds = {}; // ID Konsultasi yang sedang dibuka timelinenya
  Map<int, int> _consultationContractIds = {}; // Cache ID Kontrak
  Map<int, List<dynamic>> _timelineDataMap = {}; // Cache Data Timeline
  Map<int, bool> _timelineLoadingMap = {}; // Loading state per accordion
  WebViewController? paymentWebViewController;
  String? snapRedirectUrl;
  bool isGettingSnap = false;

  @override
  void initState() {
    super.initState();
    _fetchConsultations(); // 🟢 DITAMBAHKAN – panggil fungsi API saat halaman dibuka
  }

  // 🟢 DITAMBAHKAN – fungsi untuk ambil data dari endpoint /consultations/admin/all
  Future<void> _fetchConsultations() async {
    setState(() => isLoading = true);
    try {
      final response = await ApiClient.dio.get('/consultations');
      setState(() {
        consultations = response.data;
      });
      await _fetchContractIdsForTimeline();
    } catch (e) {
      print("❌ Gagal memuat data konsultasi: $e");
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> _fetchContractIdsForTimeline() async {
    final allowedStatuses = [
      'timeline_in_progress', 'awaiting_payment', 'in_progress',
      'completed', 'finalized', 'contract_uploaded'
    ];

    final timelineCandidates = consultations.where((item) {
      return allowedStatuses.contains(item['status']);
    }).toList();

    for (var item in timelineCandidates) {
      final int consultationId = item['id'];
      if (!_consultationContractIds.containsKey(consultationId)) {
        try {
          final response = await ApiClient.dio.get("/consultations/$consultationId/contracts");
          final contractData = response.data['contract'];
          if (contractData != null && contractData['id'] != null) {
            if (mounted) {
              setState(() {
                _consultationContractIds[consultationId] = contractData['id'];
              });
            }
          }
        } catch (e) {
          print("Gagal ambil kontrak untuk konsultasi $consultationId: $e");
        }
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
    Future.delayed(const Duration(seconds: 3)).then((_) {
      if (overlay.mounted) overlay.remove();
    });
  }

  // Ambil data item timeline dari API saat accordion dibuka
  Future<void> _fetchTimelineForConsultation(int consultationId) async {
    if (_timelineDataMap.containsKey(consultationId)) return;

    setState(() => _timelineLoadingMap[consultationId] = true);

    try {
      int? contractId = _consultationContractIds[consultationId];

      // Fallback fetch contract ID jika belum ada
      if (contractId == null) {
        final contractRes = await ApiClient.dio.get("/consultations/$consultationId/contracts");
        contractId = contractRes.data['contract']['id'];
        setState(() => _consultationContractIds[consultationId] = contractId!);
      }

      final timelineRes = await ApiClient.dio.get(
        "/consultations/$consultationId/contracts/$contractId/timeline",
      );

      final List<dynamic> timelineList = timelineRes.data['timeline'] ?? [];

      if (mounted) {
        setState(() {
          _timelineDataMap[consultationId] = timelineList;
        });
      }
    } catch (e) {
      _showNotification(AppNotificationType.error, "Gagal", "Gagal memuat timeline: $e");
    } finally {
      setState(() => _timelineLoadingMap[consultationId] = false);
    }
  }

  Future<void> _cancelConsultation(String consultationId) async {
    try {
      final response = await ApiClient.dio.patch(
        "/consultations/$consultationId/cancel",
      );

      if (response.statusCode == 200) {
        _showNotification(AppNotificationType.success, "Sukses", "Konsultasi berhasil dibatalkan");
        _fetchConsultations(); // refresh data
      }
    } catch (e) {
      _showNotification(AppNotificationType.error, "Error", "Gagal membatalkan konsultasi: $e");
    }
  }

  Future<void> _payDP(int consultationId) async {
    setState(() => isGettingSnap = true); // Tampilkan loading

    try {
      print("🚀 Mengirim request Snap untuk Consultation ID: $consultationId");

      // Request API Token Snap
      final response = await ApiClient.dio.post(
        "/payments/consultations/$consultationId/snap",
        data: { "paymentType": "dp", "forceNew": true },
        options: Options(headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        }),
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        final String redirectUrl = data['redirectUrl'];

        if (redirectUrl.isEmpty) throw Exception("Redirect URL kosong");

        // 🟢 Konfigurasi WebViewController untuk Midtrans
        final controller = WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setBackgroundColor(const Color(0x00000000))
          ..setNavigationDelegate(
            NavigationDelegate(
              onPageFinished: (String url) {
                print("WebView finished loading: $url");
                // Anda bisa menambahkan logika pengecekan URL di sini
                // misal jika url mengandung 'finish', tutup webview
              },
            ),
          )
          ..loadRequest(Uri.parse(redirectUrl));

        // Update state untuk menampilkan WebView
        setState(() {
          snapRedirectUrl = redirectUrl;
          paymentWebViewController = controller;
        });

      } else {
        _showNotification(AppNotificationType.warning, "Peringatan", "Gagal: ${response.statusMessage}");
      }
    } catch (e) {
      print("❌ Error Snap: $e");
      if (mounted) {
        _showNotification(AppNotificationType.error, "Pembayaran Gagal", "Gagal memproses pembayaran: $e");
      }
    } finally {
      setState(() => isGettingSnap = false);
    }
  }

  Future<void> _payFinalPayment(int consultationId) async {
    // 🌟 Placeholder untuk logika pembayaran pelunasan akhir
    // Logika di sini harus memanggil API untuk mendapatkan token SNAP/redirect URL
    // dengan payload yang menandakan 'final_payment' (bukan 'dp').

    setState(() => isGettingSnap = true);
    try {
      print("🚀 Mengirim request Snap untuk Pelunasan Akhir Order ID: $consultationId");

      // Request API Token Snap untuk Pelunasan Akhir
      final response = await ApiClient.dio.post(
        "/payments/consultations/$consultationId/snap",
        data: { "paymentType": "final", "forceNew": true }, // 🌟 paymentType: final
        options: Options(headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        }),
      );

      // ... (lanjutkan logika WebViewController seperti di _payDP)
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        final String redirectUrl = data['redirectUrl'];

        if (redirectUrl.isEmpty) throw Exception("Redirect URL kosong");

        final controller = WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setBackgroundColor(const Color(0x00000000))
          ..loadRequest(Uri.parse(redirectUrl));

        setState(() {
          snapRedirectUrl = redirectUrl;
          paymentWebViewController = controller;
        });

      } else {
        _showNotification(AppNotificationType.warning, "Peringatan", "Gagal: ${response.statusMessage}");
      }

    } catch (e) {
      print("❌ Error Final Payment Snap: $e");
      if (mounted) {
        _showNotification(AppNotificationType.error, "Pembayaran Gagal", "Gagal memproses pembayaran: $e");
      }
    } finally {
      setState(() => isGettingSnap = false);
    }
  }

  Future<void> _downloadPdf(String url) async {
    _showNotification(AppNotificationType.info, "Unduh", "Mulai mengunduh...");

    try {
      // 1. Cari folder penyimpanan yang aman (App Specific)
      Directory? dir;
      if (Platform.isAndroid) {
        dir = await getExternalStorageDirectory(); // /storage/emulated/0/Android/data/...
      } else {
        dir = await getApplicationDocumentsDirectory();
      }

      if (dir == null) {
        throw Exception("Direktori penyimpanan tidak ditemukan");
      }

      // 2. Siapkan nama file
      String fileName = url.split('/').last;
      if (fileName.contains("?")) fileName = fileName.split("?").first;
      if (!fileName.toLowerCase().endsWith(".pdf")) fileName = "$fileName.pdf";

      final String savePath = "${dir.path}/$fileName";

      // 3. Download file
      await ApiClient.dio.download(url, savePath);

      // 4. Notifikasi & Opsi Buka
      if (mounted) {
        _showNotification(AppNotificationType.success, "Selesai", "Berhasil diunduh: $fileName");
      }

      // Auto open (Opsional)
      // await OpenFilex.open(savePath);

    } catch (e) {
      print("Download Error: $e");
      if (mounted) {
        _showNotification(AppNotificationType.error, "Gagal", "Gagal mengunduh: $e");
      }
    }
  }

  // 🟢 MODIFIKASI: Tampilan Dialog Kontrak menggunakan flutter_cached_pdfview
  Future<void> _showContractDialog(int consultationId) async {
    try {
      final response = await ApiClient.dio.get("/consultations/$consultationId/contracts");
      final contract = response.data['contract'];

      if (contract == null) {
        _showNotification(AppNotificationType.warning, "Data Kosong", "Kontrak tidak ditemukan");
        return;
      }

      final int contractId = contract['id'] ?? 0; // Ambil ID Kontrak
      final String filePath = contract['filePath'] ?? '';
      final int projectCost = contract['projectCost'] ?? 0;
      final String pdfUrl = _buildFullUrl(filePath);
      final String formattedCost = _rupiahFormatter.format(projectCost);

      showDialog(
        context: context,
        barrierDismissible: true,
        builder: (ctx) {
          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500, maxHeight: 600),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 🌟 MODIFIKASI DISINI: Menampilkan ID di samping Judul
                    Row(
                      mainAxisAlignment: MainAxisAlignment.start,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                            "Kontrak Kerja",
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // === AREA PDF VIEWER (EMBEDDED) ===
                    Expanded(
                      flex: 7,
                      child: Container(
                        decoration: BoxDecoration(border: Border.all(color: Colors.black54)),
                        child: const PDF(
                          enableSwipe: true,
                          swipeHorizontal: false,
                          autoSpacing: false,
                          pageFling: false,
                        ).fromUrl(
                          pdfUrl,
                          placeholder: (progress) => Center(child: Text('$progress %')),
                          errorWidget: (error) => Center(child: Text("Gagal memuat PDF: $error")),
                        ),
                      ),
                    ),

                    const SizedBox(height: 15), // Ubah width jadi height karena ini Column

                    // === AREA INFO ===
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: () => _downloadPdf(pdfUrl),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF3B2504),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                              ),
                              child: const Text("Unduh"),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                              "Nomor Kontrak : $contractId", // Menampilkan ID Kontrak
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13
                              )
                          ),
                          const SizedBox(height: 8), // Jarak antara teks
                          Text("Biaya Proyek : $formattedCost", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    } catch (e) {
      _showNotification(AppNotificationType.error, "Kesalahan", "Gagal memuat kontrak: $e");
    }
  }

  // --- Logic Popup Detail Timeline ---
  void _showDetailDialog(Map<String, dynamic> item) {
    final int consultationId = item['consultation_id'] ?? 0;
    final int timelineId = item['id'] ?? 0;
    final int? contractId = _consultationContractIds[consultationId];

    // Periksa ID konsultasi valid dan ID kontrak tersedia di cache
    if (consultationId == 0) {
      print("FATAL: Timeline item missing 'consultation_id'. Data item: $item");
      _showNotification(AppNotificationType.error, "Error", "Detail gagal dimuat: ID Konsultasi hilang.");
      return;
    }

    if (contractId == null) {
      print("DEBUG: contractId for $consultationId is NULL. User may need to wait/reopen tab.");
      _showNotification(AppNotificationType.warning, "Sabar", "ID Kontrak belum termuat. Mohon tunggu.");
      return;
    }

    final String title = item['title'] ?? '-';
    final String description = item['description'] ?? '-';
    final String activityType = item['activity_type'] ?? 'progress';
    final String status = item['status'] ?? 'pending';
    final String dueDateRaw = item['due_date'] ?? '';
    final String? meetingTimeRaw = item['meeting_datetime'];
    final String? meetingLink = item['meeting_link'];
    final String? resultFilePath = item['result_file_path'];

    String formatFullDate(String? raw) {
      if (raw == null || raw.isEmpty) return "-";
      try {
        final dt = DateTime.parse(raw);
        return DateFormat("d MMMM yyyy", "id_ID").format(dt);
      } catch (_) { return raw; }
    }
    String formatDateTimeStr(String? raw) {
      if (raw == null || raw.isEmpty) return "-";
      try {
        final dt = DateTime.parse(raw);
        return DateFormat("d MMMM yyyy, HH:mm", "id_ID").format(dt);
      } catch (_) { return raw; }
    }

    const TextStyle labelStyle = TextStyle(fontSize: 12, color: Colors.black54, fontWeight: FontWeight.bold);
    const TextStyle valueStyle = TextStyle(fontSize: 14, color: Colors.black);

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Container(
            width: 500,
            padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 20),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      const Text("Detail Timeline", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),

                    ],
                  ),
                  const SizedBox(height: 10),

                  Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text("Judul Kegiatan", style: labelStyle), const SizedBox(height: 2), Text(title, style: valueStyle),
                    ])),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(4)),
                      child: Text(activityType.toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                    ),
                  ]),
                  const SizedBox(height: 12),

                  const Text("Deskripsi", style: labelStyle), const SizedBox(height: 2), Text(description, style: valueStyle),
                  const SizedBox(height: 12),

                  Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text("Status", style: labelStyle), const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: statusColorTimeline(status), borderRadius: BorderRadius.circular(4)),
                        child: Text(translateStatusTimeline(status), style: TextStyle(fontSize: 11, color: statusTextColorTimeline(status), fontWeight: FontWeight.bold)),
                      ),
                    ])),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text("Deadline", style: labelStyle), const SizedBox(height: 2), Text(formatFullDate(dueDateRaw), style: valueStyle),
                    ])),
                  ]),
                  const SizedBox(height: 12), const Divider(), const SizedBox(height: 12),

                  if (activityType == 'meeting') ...[
                    const Text("Informasi Meeting", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    const Text("Waktu Meeting", style: labelStyle), Text(formatDateTimeStr(meetingTimeRaw), style: valueStyle),
                    const SizedBox(height: 8),
                    const Text("Link Meeting", style: labelStyle),
                    InkWell(
                      onTap: () {
                        if (meetingLink != null && meetingLink.isNotEmpty) {
                          // Salin link ke clipboard
                          Clipboard.setData(ClipboardData(text: meetingLink));
                          // Tampilkan notifikasi
                          _showNotification(AppNotificationType.info, "Clipboard", "Link disalin ke clipboard!");
                        }
                      },
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              (meetingLink == null || meetingLink.isEmpty) ? "-" : meetingLink,
                              style: const TextStyle(color: Colors.blue, fontSize: 13, decoration: TextDecoration.underline),
                              overflow: TextOverflow.ellipsis, // Agar link panjang tidak merusak layout
                            ),
                          ),
                          const SizedBox(width: 8),
                          // 🌟 IKON COPAS
                          Icon(
                            Icons.copy,
                            size: 16,
                            color: (meetingLink == null || meetingLink.isEmpty) ? Colors.grey : Colors.blue,
                          ),
                        ],
                      ),
                    ),
                  ] else if (status == 'completed') ...[
                    const Text("Bukti Pekerjaan", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    if (resultFilePath != null && resultFilePath.isNotEmpty)
                      _buildImageBoxFromAdmin(resultFilePath)
                    else
                      const Text("Tidak ada file bukti yang diunggah.", style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ] else ...[
                    const Center(child: Text("Belum ada data tambahan.", style: TextStyle(color: Colors.grey, fontSize: 12))),
                  ],
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 16),

                  // 🌟 MASUKKAN WIDGET KOMENTAR BARU
                  TimelineCommentSection(
                    timelineId: timelineId,
                    consultationId: consultationId,
                    contractId: contractId,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (snapRedirectUrl != null && paymentWebViewController != null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text("Pembayaran", style: TextStyle(color: Colors.black)),
          backgroundColor: Colors.white,
          elevation: 1,
          leading: IconButton(
            icon: const Icon(Icons.close, color: Colors.black),
            onPressed: () {
              // Tutup WebView dan reset state
              setState(() {
                snapRedirectUrl = null;
                paymentWebViewController = null;
              });
              // Refresh data konsultasi untuk melihat apakah pembayaran berhasil
              _fetchConsultations();
            },
          ),
        ),
        body: WebViewWidget(controller: paymentWebViewController!),
      );
    }
    return Scaffold(
      backgroundColor: const Color(0xFFFFFFFF),
      bottomNavigationBar: const CustomNavBar(currentIndex: 3),
      appBar: const CustomHeader(height: 70),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Tabs horizontal
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ...List.generate(tabs.length, (index) {
                          final isActive = _selectedTabIndex == index;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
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

                  const SizedBox(height: 12),

                  IndexedStack(
                    index: _selectedTabIndex,
                    children: [
                      // ================== Tab Konsultasi ==================
                      _buildKonsultasiTab(),

                      // ================== Tab Timeline ==================
                      _buildTimelineTab(),

                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKonsultasiTab() {
    if (isLoading) {
      return SizedBox(
        height: MediaQuery.of(context).size.height * 0.65, // memberi ruang vertikal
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
      );
    }

    if (consultations.isEmpty) {
      return SizedBox(
        height: MediaQuery.of(context).size.height * 0.65,
        child: const Center(
          child: Text(
            "Belum ada data konsultasi",
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.black,
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: consultations.asMap().entries.map((entry) {
        final index = entry.key;
        final item = entry.value;

        final dateTime = DateTime.tryParse(item["consultation_date"] ?? "");
        final formattedDate = dateTime != null
            ? DateFormat("d - M - yyyy", "id_ID").format(dateTime)
            : "-";
        final day =
        dateTime != null ? DateFormat("EEEE", "id_ID").format(dateTime) : "-";
        final rawTime = item["consultation_time"];
        final parsedTime =
        rawTime != null ? DateFormat("HH:mm:ss").parse(rawTime) : null;

        final time = parsedTime != null
            ? "Pukul ${DateFormat("HH:mm").format(parsedTime)}"
            : "Pukul -";

        return _buildConsultationCard(
          day: day,
          date: formattedDate,
          time: time,
          title: item["consultation_type_name"] ?? "Tidak diketahui",
          desc: buildDesc(item),
          isNew: item["status"] == "pending",
          item: item,
          index: index, // ✅ tambahkan ini
        );
      }).toList(),
    );
  }

  // ================== Tab Kontrak ==================
  Widget _buildKontrakTab() {
    if (isLoading) {
      return SizedBox(
        height: MediaQuery.of(context).size.height * 0.65, // memberi ruang vertikal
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
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildContractCard(
          title: "Desainer Interior Profesional",
          date: "14 April 2025",
        ),
        _buildContractCard(
          title: "Desainer Konstruksi Profesional",
          date: "14 April 2025",
        ),
        _buildContractCard(
          title: "Instalasi Elektika",
          date: "14 April 2025",
        ),
      ],
    );
  }

  // ============== Tab Timeline ===============
  Widget _buildTimelineTab() {
    // Filter hanya status yang relevan dengan timeline
    final allowedStatuses = [
      'contract_uploaded', 'timeline_in_progress', 'awaiting_payment',
      'in_progress', 'completed', 'finalized',
    ];

    final timelineCandidates = consultations.where((item) {
      return allowedStatuses.contains(item['status']);
    }).toList();

    if (timelineCandidates.isEmpty) {
      return SizedBox(
        height: MediaQuery.of(context).size.height * 0.65,
        child: const Center(child: Text("Belum ada konsultasi yang memiliki kontrak/timeline.")),
      );
    }

    return Column(
      children: timelineCandidates.map((item) {
        final int consultationId = item['id'];
        final String serviceName = buildDesc(item);
        final String status = item['status'];
        final String paymentStatus = item['payment_status'] ?? '';
        final bool isExpanded = _expandedTimelineIds.contains(consultationId);
        final bool isLoadingInner = _timelineLoadingMap[consultationId] ?? false;
        final List<dynamic> timelineList = _timelineDataMap[consultationId] ?? [];
        final bool isAwaitingDP = status == 'awaiting_payment' &&
            (paymentStatus == 'awaiting_payment' || paymentStatus == 'not_ready');
        final bool isAwaitingFinalPayment = status == 'awaiting_payment' &&
            paymentStatus == 'awaiting_final_payment';
        final borderRadius = BorderRadius.vertical(
          top: const Radius.circular(16),
          bottom: Radius.circular(isExpanded ? 0 : 16),
        );

        final int? contractId = _consultationContractIds[consultationId];
        final String contractIdText = contractId != null ? 'Nomor Kontrak : $contractId' : 'ID Kontrak: -';

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          child: Column(
            children: [
              // HEADER ACCORDION
              // HEADER ACCORDION
              InkWell(
                onTap: () {
                  setState(() {
                    if (isExpanded) {
                      _expandedTimelineIds.remove(consultationId);
                    } else {
                      _expandedTimelineIds.add(consultationId);
                      _fetchTimelineForConsultation(consultationId);
                    }
                  });
                },
                child: Container(
                  // Hapus padding di sini, pindahkan ke container masing-masing (atas/bawah)
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.black),
                    borderRadius: borderRadius,
                    // Hapus color: Colors.white disini karena warna diatur per bagian
                  ),
                  child: ClipRRect(
                    // ClipRRect penting agar warna background tidak 'bocor' keluar dari border radius
                    borderRadius: borderRadius, // Gunakan radius yang sama
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch, // Agar lebar penuh
                      children: [

                        // ============================================
                        // 1. BAGIAN ATAS (KONTEN LAMA - BACKGROUND PUTIH)
                        // ============================================
                        Container(
                          color: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Row (
                            children: [
                              Expanded(
                                flex: 3,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: statusColorContract(item),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        translateStatusContract(item),
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: statusTextColorContract(item),
                                        ),
                                      ),
                                    ),

                                    const SizedBox(height: 4), // Jarak antara badge dan ID
                                    Text(
                                      contractIdText,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.black54,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),

                              // Tombol Lihat Kontrak
                              if (['contract_uploaded', 'timeline_in_progress', 'in_progress', 'completed', 'finalized', 'awaiting_payment'].contains(status))
                                ElevatedButton(
                                  onPressed: () => _showContractDialog(consultationId),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF301D02),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                  ),
                                  child: const Text("Lihat Kontrak", style: TextStyle(fontSize: 12)),
                                ),

                              const SizedBox(width: 10),
                              Icon(isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, size: 24),
                            ],
                          ),
                        ),

                        // ============================================
                        // 2. BAGIAN BAWAH (BACKGROUND COKELAT)
                        // ============================================
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          color: const Color(0xFF3B1F0E), // Warna Cokelat Tua
                          child: Row( // Menggunakan Row jika ingin menambahkan icon/konten lain
                            children: [
                              Expanded(
                                child: Text(
                                  // 💡 Anda bisa ganti teks ini dengan data dinamis, misal: item['notes']
                                  serviceName,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // ISI ACCORDION (TIMELINE LIST)
              if (isExpanded)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(12)),
                    border: Border(
                      left: BorderSide(color: Colors.black),
                      right: BorderSide(color: Colors.black),
                      bottom: BorderSide(color: Colors.black),
                    ),
                  ),
                  child: isLoadingInner
                      ? const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
                      : Column( // 🌟 Gunakan Column untuk menampung List dan Tombol di bawahnya
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // --- LIST TIMELINE ---
                      if (timelineList.isNotEmpty)
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: timelineList.length,
                          separatorBuilder: (ctx, i) => const Divider(color: Colors.grey),
                          itemBuilder: (ctx, i) {
                            // ... (Kode Item Timeline Berulang)
                            final tData = timelineList[i];
                            final String title = tData['title'] ?? '-';
                            final String desc = tData['description'] ?? '-';
                            final String tStatus = tData['status'] ?? 'pending';
                            final String rawDueDate = tData['due_date'] ?? '';
                            final int timelineConsultationId = consultationId;
                            String formattedDate = "-";
                            if (rawDueDate.isNotEmpty) {
                              try {
                                formattedDate = DateFormat("d MMMM yyyy", "id_ID").format(DateTime.parse(rawDueDate));
                              } catch (_) { formattedDate = rawDueDate; }
                            }

                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                      const SizedBox(height: 4),
                                      Text(desc, style: const TextStyle(fontSize: 12, color: Colors.black87)),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: statusColorTimeline(tStatus),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              translateStatusTimeline(tStatus),
                                              style: TextStyle(fontSize: 10, color: statusTextColorTimeline(tStatus), fontWeight: FontWeight.bold),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          const Icon(Icons.calendar_today, size: 14, color: Colors.grey),
                                          const SizedBox(width: 4),
                                          Text(formattedDate, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                        ],
                                      )
                                    ],
                                  ),
                                ),
                                // Tombol Detail Timeline
                                ElevatedButton(
                                  onPressed: () {
                                    // Masukkan consultationId ke tData jika belum ada, atau buat Map baru
                                    final Map<String, dynamic> detailData = Map.from(tData as Map<String, dynamic>);
                                    detailData['consultation_id'] = timelineConsultationId; // Injeksi ID Konsultasi

                                    _showDetailDialog(detailData);
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF301D02),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                  ),
                                  child: const Text("Detail", style: TextStyle(fontSize: 12)),
                                ),
                              ],
                            );
                          },
                        )
                      else if (isAwaitingDP || isAwaitingFinalPayment)
                      // Jika timeline kosong, tapi sedang menunggu pembayaran DP/Final
                        const SizedBox.shrink()
                      else
                      // Jika timeline kosong dan tidak sedang menunggu pembayaran
                        const Padding(
                          padding: EdgeInsets.all(4.0),
                          child: Text(
                            "Pembayaran Berhasil, namun belum ada data timeline. Tunggu Admin menginputkan progres aktivitas",
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),

                      // KONDISI 1: BAYAR DP
                      if (isAwaitingDP)
                        Column(
                          children: [
                            const Text(
                              "Silahkan lakukan pembayaran DP sebesar 10% dari biaya total yang disepakati pada kontrak",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Colors.black54, fontSize: 13),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                ),
                                onPressed: () => _payDP(consultationId),
                                child: const Text("Bayar DP",
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold)),
                              ),
                            ),
                          ],
                        )

                      // KONDISI 2: BAYAR PELUNASAN AKHIR
                      else if (isAwaitingFinalPayment)
                        Column(
                          children: [
                            // 🌟 GARIS DI SISI ATAS (Divider)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 15.0), // Memberi jarak dari konten di atasnya
                              child: Divider(
                                color: Colors.black26,
                                height: 1,
                                thickness: 1,
                              ),
                            ),

                            const Text(
                              "Lakukan pembayaran untuk menerima hasil finalisasi", // 🌟 DESKRIPSI BARU
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Colors.black54, fontSize: 13),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.black, // 🌟 STYLE TOMBOL SAMA
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                ),
                                onPressed: () => _payFinalPayment(consultationId), // 🌟 PANGGIL FUNGSI BARU
                                child: const Text("Bayar Pelunasan Akhir", // 🌟 TEKS TOMBOL BARU
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold)),
                              ),
                            ),
                          ],
                        )
                    ],
                  ),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildContractCard({
    required String title,
    required String date,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF3B1F0E), // coklat tua
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Bagian atas: judul & tombol unduh
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.white),
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.transparent,
                  padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                onPressed: () {
                  // aksi unduh
                },
                child: const Text("Unduh"),
              ),
            ],
          ),

          const Divider(color: Colors.white54, height: 20),

          Text(
            "Dibuat pada : $date",
            style: const TextStyle(color: Colors.white),
          ),
        ],
      ),
    );
  }


  Widget _buildConsultationCard({
    required String day,
    required String date,
    required String time,
    required String title,
    required String desc,
    bool isNew = false,
    Map<String, dynamic>? item,
    required int index,
  }) {
    final isExpanded = expandedIndex == index;
    final int consultationId = item?['id'] ?? 0;
    final rawStatus = item?["status"] ?? "";
    final displayStatus = translateStatus(rawStatus);
    final colorStatus = statusColor(rawStatus);
    final int typeId = item?["consultation_type_id"] ?? 0;
    final String? meetLink = item?["pre_contract_meet_link"];
    final String? address = item?["address"];

    bool _isMeetingTimeReached(String? dateStr, String? timeStr) {
      if (dateStr == null || timeStr == null) return false;
      try {
        // Gabungkan tanggal (yyyy-MM-dd) dan waktu (HH:mm:ss)
        final String dateTimeStr = "${dateStr.split(' ')[0]} $timeStr";
        final DateTime meetingDateTime = DateTime.parse(dateTimeStr);
        final DateTime now = DateTime.now();

        // Mengembalikan true jika waktu sekarang >= waktu meeting
        return now.isAfter(meetingDateTime) || now.isAtSameMomentAs(meetingDateTime);
      } catch (e) {
        return false;
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ✅ Kontainer Atas
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Kalender kiri
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),

                    // ✅ Diubah menjadi Column agar badge bisa berada di atas Row
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ✅ Badge Status tepat di atas Row kalender
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
                          decoration: BoxDecoration(
                            color: colorStatus,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            displayStatus,
                            style: TextStyle(
                              color: statusTextColor(rawStatus), // <-- gunakan di sini
                              fontWeight: FontWeight.bold,
                              fontSize: 10,
                            ),
                          ),
                        ),

                        const SizedBox(height: 8),

                        // ✅ Row asli tetap utuh, hanya dipindahkan ke bawah badge
                        Row(
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Transform.translate(
                                  offset: const Offset(0, -12), // geser ikon ke atas sedikit
                                  child: const Icon(
                                    Icons.calendar_today,
                                    color: Colors.black,
                                    size: 30,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  day,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  time.replaceAll("Pukul ", ""),
                                  style: const TextStyle(fontSize: 13),
                                ),
                                Text(
                                  date,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Bagian kanan
                  Expanded(
                    child: Container(
                      decoration: const BoxDecoration(
                        border: Border(
                          left: BorderSide(color: Colors.black, width: 1),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 14)),
                            const SizedBox(height: 4),
                            if (typeId == 1) ...[
                              // Tipe 1: Online -> Tampilkan Link
                              if (meetLink != null && meetLink.isNotEmpty) ...[
                                (() {
                                  // 1. Cek apakah sudah waktunya
                                  final bool isTimeReached = _isMeetingTimeReached(
                                      item?["consultation_date"],
                                      item?["consultation_time"]
                                  );

                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      InkWell(
                                        onTap: isTimeReached && rawStatus != 'cancelled' // Tambahkan pengecekan status di sini
                                            ? () {
                                          Clipboard.setData(ClipboardData(text: meetLink));
                                          _showNotification(AppNotificationType.info, "Clipboard", "Link disalin ke clipboard!");
                                        }
                                            : null,
                                        child: Opacity(
                                          opacity: isTimeReached && rawStatus != 'cancelled' ? 1.0 : 0.5, // Pudar jika cancelled atau belum waktunya
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  rawStatus == 'cancelled'
                                                      ? "Link tidak tersedia" // Teks jika batal
                                                      : (isTimeReached ? meetLink : "Link akan tersedia.."),
                                                  style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w500,
                                                      color: isTimeReached && rawStatus != 'cancelled' ? Colors.blue : Colors.grey,
                                                      decoration: isTimeReached && rawStatus != 'cancelled' ? TextDecoration.underline : TextDecoration.none
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Icon(
                                                  rawStatus == 'cancelled'
                                                      ? Icons.block // Ikon blokir jika batal
                                                      : (isTimeReached ? Icons.copy : Icons.lock_clock),
                                                  size: 16,
                                                  color: isTimeReached && rawStatus != 'cancelled' ? Colors.blue : Colors.grey
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),

                                      // Info Box
                                      if (rawStatus != 'cancelled') ...[
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: isTimeReached ? Colors.blue.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(color: isTimeReached ? Colors.blue.shade200 : Colors.orange.shade200),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                  isTimeReached ? Icons.info_outline : Icons.warning_amber_rounded,
                                                  size: 14,
                                                  color: isTimeReached ? Colors.blue : Colors.orange
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  isTimeReached
                                                      ? "Silahkan klik link di atas untuk bergabung ke meeting."
                                                      : "Akses link konsultasi akan terbuka otomatis pada jadwal yang ditentukan.",
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: isTimeReached ? Colors.blue : Colors.orange.shade900,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  );
                                }()),
                              ] else
                                const Text(
                                    "Belum ada link meeting",
                                    style: TextStyle(fontSize: 12, color: Colors.black87, fontStyle: FontStyle.italic)
                                ),
                            ] else if (typeId == 2) ...[
                              // Tipe 2: Offline -> Tampilkan Alamat
                              Text(
                                address ?? "Tidak ada alamat tujuan",
                                style: const TextStyle(fontSize: 12, color: Colors.black87),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),

                            ] else if (typeId == 3) ...[
                              // Tipe 3: Kosong (Tidak tampil apa2 selain judul)
                              const SizedBox.shrink(),

                            ] else ...[
                              // Default fallback
                              const SizedBox.shrink(),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Kontainer bawah
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
            decoration: const BoxDecoration(
              color: Color(0xFF3B1F0E),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(15),
                bottomRight: Radius.circular(15),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    desc,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 20),
                Container(
                  width: 25,
                  height: 25,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    alignment: Alignment.center,
                    onPressed: () {
                      setState(() {
                        expandedIndex = isExpanded ? null : index;
                      });
                    },
                    iconSize: 22,
                    icon: Icon(
                      isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                      color: Colors.black,
                    ),
                  ),
                )
              ],
            ),
          ),

          // ✅ Expand section
          if (isExpanded)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(16),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Catatan dan Referensi :",
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  Text(item?["notes"] ?? "Tidak ada catatan",
                      style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 10),

                  Row(
                    children: [
                      Expanded(
                        child: _buildImageBox(
                          item?["reference_image_primary"],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildImageBox(
                          item?["reference_image_secondary"],
                        ),
                      ),
                    ],
                  ),

                  // buat height nya jadi 0 ketika tombol batalkan konsultasi dihilangkan
                  SizedBox(height: rawStatus != "cancelled" ? 16 : 0),

                  // ✅ Hilangkan tombol kalau status cancelled
                  if (rawStatus == 'cancelled')
                  // Jika dibatalkan, tidak menampilkan tombol apa-apa (widget kosong)
                    const SizedBox.shrink()
                  else if (rawStatus == 'pending' || rawStatus == 'confirmed')
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () {
                          final id = item?["id"].toString();
                          if (id != null) _cancelConsultation(id);
                        },
                        child: const Text("Batalkan Konsultasi",
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold)),
                      ),
                    )
                  else if ([
                      'contract_uploaded',
                      'timeline_in_progress',
                      'in_progress',
                      'completed',
                      'finalized',
                      'awaiting_payment'
                    ].contains(rawStatus))
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: () {
                            _showContractDialog(consultationId);
                          },
                          child: const Text("Lihat Kontrak",
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

Widget _buildImageBox(String? imageUrl) {
  if (imageUrl == null || imageUrl.isEmpty) {
    return Container(
      height: 100,
      decoration: BoxDecoration(
        color: Colors.grey[300],
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(Icons.image_not_supported, color: Colors.grey),
    );
  }
  final fullUrl = _buildFullUrl(imageUrl);
  return ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: Image.network(
      fullUrl,
      height: 100,
      fit: BoxFit.cover,

      // 👇 Tampilkan CircularProgressIndicator saat gambar belum selesai load
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child; // gambar sudah selesai

        return Container(
          height: 100,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.grey[200],
          ),
          child: const CircularProgressIndicator(),
        );
      },

      // Jika gagal load → tampilkan ikon error
      errorBuilder: (context, error, stackTrace) {
        return Container(
          height: 100,
          color: Colors.grey[300],
          alignment: Alignment.center,
          child: const Icon(Icons.broken_image, color: Colors.grey),
        );
      },
    ),
  );
}

