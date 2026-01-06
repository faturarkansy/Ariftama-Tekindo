import 'dart:io'; // 🟢 [NEW]
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart'; // 🟢 [NEW]
import 'package:intl/intl.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart'; // 🟢 [NEW]
import '../widgets/custom_navbar.dart';
import '../widgets/custom_header.dart';
import '../api_client.dart';
import '../widgets/custom_app_notification.dart';
import '../widgets/process_screen.dart';

// 🎯 1. DEFINISIKAN KONSTANTA URL DASAR
const String BASE_URL_HARDCODE = "https://api.cvariftamatekindo.my.id";

// 🎯 2. FUNGSI PEMBANTU UNTUK MEMBENTUK URL LENGKAP
String _buildFullImageUrl(String relativePath) {
  if (relativePath.isEmpty) return "";
  try {
    // Pastikan path relatif tidak diawali dengan "/" jika BASE_URL_HARDCODE sudah diakhiri dengan "/"
    final cleanPath = relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;

    // Menggunakan Uri.parse dan resolve untuk penanganan path yang aman
    return Uri.parse(BASE_URL_HARDCODE).resolve(cleanPath).toString();
  } catch (e) {
    print("Error resolving URL for path: $relativePath, Error: $e");
    return relativePath; // Fallback jika gagal
  }
}

class ClaimGuaranteePage extends StatefulWidget {
  const ClaimGuaranteePage({super.key});

  @override
  State<ClaimGuaranteePage> createState() => _ClaimGuaranteePageState();
}

class _ClaimGuaranteePageState extends State<ClaimGuaranteePage> {
  final ScrollController _chatController = ScrollController();
  final TextEditingController _reasonController = TextEditingController();
  final TextEditingController _chatInputController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();

  // 🟢 [NEW] Variabel tambahan untuk klaim garansi
  List<Map<String, dynamic>> completedOrders = [];
  List<Map<String, dynamic>> claimableTickets = [];
  List<Map<String, dynamic>> usedTickets = [];
  int? selectedOrderId;
  File? evidencePhoto;
  int? expandedTicketIndex;
  bool isSubmittingClaim = false;

  String? jwtToken;
  List<Map<String, dynamic>> messages = [];
  bool isLoading = true;

  String _translateStatus(String raw) {
    switch (raw.toLowerCase()) {
      case "pending":
        return "Menunggu";
      case "rejected":
        return "Ditolak";
      case "accepted":
        return "Diterima";
      case "resolved":
        return "Selesai";
      default:
        return raw; // Fallback jika ada status lain
    }
  }

  // 2. Warna Background Status
  Color _statusColor(String raw) {
    switch (raw.toLowerCase()) {
      case "pending":
        return Colors.yellow[700]!; // Yellow
      case "rejected":
        return Colors.red; // Red
      case "accepted":
        return Colors.black; // Black
      case "resolved":
        return Colors.green; // Green
      default:
        return Colors.grey;
    }
  }

  // 3. Warna Teks Status (Agar kontras dengan background)
  Color _statusTextColor(String raw) {
    switch (raw.toLowerCase()) {
      case "pending":
        return Colors.black; // Background kuning -> teks hitam
      case "rejected":
      case "accepted":
      case "resolved":
        return Colors.white; // Background gelap -> teks putih
      default:
        return Colors.white;
    }
  }

  void _showNotification(AppNotificationType type, String title, String message) {
    if (!mounted) return;

    late OverlayEntry overlay;

    overlay = OverlayEntry(
      builder: (context) => Positioned(
        top: 50, // Mengatur posisi notifikasi, 50-104 adalah jarak ideal dari atas.
        left: 0,
        right: 0,
        child: CustomAppNotification(
          type: type,
          title: title,
          message: message,
          onClose: () {
            // Pastikan overlay masih terpasang sebelum menghapusnya
            if (overlay.mounted) overlay.remove();
          },
        ),
      ),
    );

    // Memasukkan overlay ke dalam layar
    Overlay.of(context).insert(overlay);

    // Auto remove after 3 seconds
    Future.delayed(const Duration(seconds: 3)).then((_) {
      // Hanya hapus jika overlay masih ada
      if (overlay.mounted) overlay.remove();
    });
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    jwtToken = prefs.getString('token');

    await _fetchClaimableTickets();  // untuk dropdown
    await _fetchUsedTickets();       // untuk daftar tiket expand

    setState(() {
      isLoading = false;
    });
  }



  Future<void> _fetchUsedTickets() async {
    try {
      final response = await ApiClient.dio.get(
        '/complaints/my-complaints',
        options: Options(headers: { 'Authorization': 'Bearer $jwtToken' }),
      );

      setState(() {
        usedTickets = List<Map<String, dynamic>>.from(response.data);
      });

    } catch (e) {
      print("⚠️ Gagal mengambil tiket my-complaints: $e");
      _showNotification(AppNotificationType.error, "Gagal", "Gagal memuat riwayat klaim garansi.");
    }
  }

  Future<void> _fetchClaimableTickets() async {
    try {
      final response = await ApiClient.dio.get(
        '/complaints/tickets',
        options: Options(headers: { 'Authorization': 'Bearer $jwtToken' }),
      );

      final allTickets = List<Map<String, dynamic>>.from(response.data);

      // 🟢 Filter hanya tiket yang berstatus "active"
      final activeTickets = allTickets.where((ticket) {
        final status = (ticket['STATUS'] ?? '').toString().toLowerCase();
        return status == 'active';
      }).toList();

      setState(() {
        claimableTickets = activeTickets;
      });

      print("✅ Tiket aktif yang ditampilkan di dropdown: ${activeTickets.length}");
    } catch (e) {
      print("⚠️ Gagal mengambil tiket claimable: $e");
    }
  }

  Future<void> _submitReclaim(int complaintId, String ticketId) async {
    // 1. Cek jika sedang proses, return agar tidak double submit
    if (isSubmittingClaim) return;

    // 2. Set State Loading
    setState(() => isSubmittingClaim = true);

    try {
      final formData = FormData.fromMap({
        'ticket_id': ticketId,
        'title': _titleController.text.isEmpty ? 'Klaim Ulang #$ticketId' : _titleController.text,
        'reason': _reasonController.text,
        if (evidencePhoto != null)
          'evidence_photo': await MultipartFile.fromFile(
            evidencePhoto!.path,
            filename: evidencePhoto!.path.split('/').last,
          ),
      });

      final response = await ApiClient.dio.patch(
        '/complaints/$complaintId/resubmit',
        data: formData,
        options: Options(
          headers: {
            'Authorization': 'Bearer $jwtToken',
            'Content-Type': 'multipart/form-data',
          },
        ),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        _showNotification(AppNotificationType.success, "Berhasil", 'Klaim ulang berhasil dikirim!');
        _titleController.clear();
        _reasonController.clear();
        setState(() { evidencePhoto = null; });
        await _fetchUsedTickets();
      } else {
        _showNotification(AppNotificationType.error, "Gagal", 'Gagal mengirim klaim ulang.');
      }
    } catch (e) {
      print("❌ Error resubmit klaim: $e");
      _showNotification(AppNotificationType.error, "Error", 'Terjadi kesalahan saat klaim ulang.');
    } finally {
      // 3. Matikan State Loading (Wajib di dalam mounted check)
      if (mounted) {
        setState(() => isSubmittingClaim = false);
      }
    }
  }

  // 🟢 METHOD POST (Klaim Baru) dengan Loading ProcessScreen
  Future<void> _submitWarrantyClaim() async {
    if (selectedOrderId == null) {
      _showNotification(AppNotificationType.warning, "Perhatian", 'Pilih pesanan terlebih dahulu.');
      return;
    }

    // 1. Cek & Set State Loading
    if (isSubmittingClaim) return;
    setState(() => isSubmittingClaim = true);

    try {
      final selectedTicket = claimableTickets.firstWhere(
            (t) => t['order_id'] == selectedOrderId,
        orElse: () => {},
      );

      if (selectedTicket.isEmpty) {
        _showNotification(AppNotificationType.error, "Gagal", 'Tiket tidak ditemukan.');
        // Jika gagal validasi awal, matikan loading disini
        setState(() => isSubmittingClaim = false);
        return;
      }

      final selectedOrderDate = selectedTicket['order_date'];
      final selectedProductName = selectedTicket['product_name'];

      final duplicateTicket = claimableTickets.firstWhere(
            (t) => t['order_date'] == selectedOrderDate && t['product_name'] == selectedProductName,
        orElse: () => {},
      );

      final ticketIdToUse = duplicateTicket.isNotEmpty ? duplicateTicket['id'] : selectedTicket['id'];

      final formData = FormData.fromMap({
        'ticket_id': ticketIdToUse.toString(),
        'title': _titleController.text.isEmpty ? 'Klaim Garansi Pesanan #$ticketIdToUse' : _titleController.text,
        'reason': _reasonController.text,
        if (evidencePhoto != null)
          'evidence_photo': await MultipartFile.fromFile(
            evidencePhoto!.path,
            filename: evidencePhoto!.path.split('/').last,
          ),
      });

      final response = await ApiClient.dio.post(
        '/complaints/create',
        data: formData,
        options: Options(
          headers: {
            'Authorization': 'Bearer $jwtToken',
            'Content-Type': 'multipart/form-data',
          },
        ),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        _showNotification(AppNotificationType.success, "Berhasil", 'Klaim garansi berhasil dikirim!');
        _titleController.clear();
        _reasonController.clear();
        setState(() { evidencePhoto = null; });
        _fetchUsedTickets();
      } else {
        _showNotification(AppNotificationType.error, "Gagal", 'Gagal mengirim klaim garansi.');
      }
    } catch (e) {
      _showNotification(AppNotificationType.error, "Error", 'Terjadi kesalahan saat mengirim klaim.');
    } finally {
      // 3. Matikan State Loading
      if (mounted) {
        setState(() => isSubmittingClaim = false);
      }
    }
  }

  void _showReclaimPopup(Map<String, dynamic> item) {
    // Reset form sebelum dibuka
    _titleController.clear();
    _reasonController.clear();
    setState(() {
      evidencePhoto = null;
    });

    final int complaintId = item['id']; // ID dari tabel complaints
    final String ticketId = item['ticket_id'].toString();
    final String productName = item['product_name'] ?? 'Produk';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(builder: (context, setModalState) {
          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text("Form Klaim Ulang Garansi",
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black)),
                    const SizedBox(height: 16),

                    // Info Statis Tiket
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("ID Tiket: $ticketId", style: const TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          Text("Produk: $productName", style: const TextStyle(color: Colors.black87)),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),
                    const Text("Judul Klaim"),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        hintText: "Masukkan judul revisi",
                        filled: true,
                        fillColor: Colors.white,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Colors.black, width: 1),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Colors.black, width: 1.2),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),
                    const Text("Alasan Klaim"),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _reasonController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: "Jelaskan alasan perbaikan...",
                        filled: true,
                        fillColor: Colors.white,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Colors.black, width: 1),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Colors.black, width: 1.2),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),
                    const Text("Upload Foto Bukti Baru"),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        ElevatedButton(
                          onPressed: () async {
                            final picker = ImagePicker();
                            final XFile? picked = await picker.pickImage(source: ImageSource.gallery);
                            if (picked != null) {
                              setModalState(() {
                                evidencePhoto = File(picked.path);
                              });
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF4A321E),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          ),
                          child: const Text("Pilih File", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            evidencePhoto != null ? evidencePhoto!.path.split('/').last : "Belum ada file dipilih",
                            style: const TextStyle(fontSize: 14, color: Colors.black, fontWeight: FontWeight.w500),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),
                    ElevatedButton(
                      // 🟢 [MODIFIED] Tombol hanya trigger, loading screen akan muncul overlay
                      onPressed: () {
                        Navigator.pop(context); // Tutup dialog
                        _submitReclaim(complaintId, ticketId); // Jalankan proses
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 45),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                      ),
                      child: const Text("Gunakan Tiket Kembali"),
                    ),
                  ],
                ),
              ),
            ),
          );
        });
      },
    );
  }

  void _showWarrantyPopup() {
    bool isExpanded = false;
    showDialog(
      context: context,
      builder: (context) {
        int? selectedOrderIdLocal;
        int? selectedProductIdLocal;

        // Ambil daftar unik order_id
        final uniqueOrders = claimableTickets
            .fold<Map<int, Map<String, dynamic>>>({}, (map, ticket) {
          final orderId = ticket['order_id'];
          if (!map.containsKey(orderId)) {
            map[orderId] = ticket;
          }
          return map;
        }).values.toList();


        return StatefulBuilder(builder: (context, setModalState) {
          // Ambil produk berdasarkan order_id terpilih
          final filteredProducts = claimableTickets
              .where((item) => item['order_id'] == selectedOrderIdLocal)
              .toList();

          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text("Form Klaim Garansi",
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black)),
                    const SizedBox(height: 16),

                    // ===============================
                    // 🟤 Dropdown 1 - Pilih Tiket Garansi (Styling disamakan dengan Dropdown 2)
                    // ===============================
                    const Text("Pilih Tiket Garansi"),
                    const SizedBox(height: 6),

                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.black),
                        borderRadius: BorderRadius.circular(8),
                        color: Colors.white,
                      ),
                      child: ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        title: Text(
                          selectedOrderIdLocal != null
                              ? (() {
                            final selected = uniqueOrders.firstWhere(
                                  (t) => t['order_id'] == selectedOrderIdLocal,
                              orElse: () => <String, dynamic>{},
                            );

                            if (selected.isEmpty) return "Pilih Tiket";

                            final orderDate = DateTime.parse(selected['order_date']);
                            final formattedDate =
                            DateFormat('dd MMM yyyy - HH:mm', 'id_ID').format(orderDate);
                            return "Pesanan - $formattedDate";
                          })()
                              : "Pilih Tiket",
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: Colors.black,
                          ),
                        ),
                        trailing: const Icon(Icons.keyboard_arrow_down, color: Colors.black),

                        // 🔽 bagian dropdown scrollable
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 100),
                            child: SingleChildScrollView(
                              child: Column(
                                children: uniqueOrders.map((ticket) {
                                  final orderDate = DateTime.parse(ticket['order_date']);
                                  final formatted =
                                  DateFormat('dd MMM yyyy - HH:mm', 'id_ID').format(orderDate);
                                  final label = "Pesanan - $formatted";

                                  return InkWell(
                                    onTap: () {
                                      setModalState(() {
                                        selectedOrderIdLocal = ticket['order_id'];
                                        selectedProductIdLocal = null; // reset produk saat order berubah
                                        isExpanded = false;
                                      });
                                      print("🎫 Tiket dipilih: ${ticket['order_id']}");
                                    },
                                    child: Container(
                                      width: double.infinity,
                                      padding:
                                      const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                                      decoration: const BoxDecoration(
                                        border: Border(
                                          top: BorderSide(color: Colors.black12),
                                        ),
                                      ),
                                      child: Text(
                                        label,
                                        style: TextStyle(
                                          color: selectedOrderIdLocal == ticket['order_id']
                                              ? const Color(0xFF7B5A35)
                                              : Colors.black87,
                                          fontWeight: selectedOrderIdLocal == ticket['order_id']
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

// ===============================
// 🟤 Dropdown 2 - Pilih Produk yang Diklaim (Teks abu-abu + disable jika belum pilih tiket)
// ===============================
                    const Text("Pilih Produk yang Diklaim"),
                    const SizedBox(height: 6),

                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.black),
                        borderRadius: BorderRadius.circular(8),
                        color: Colors.white,
                      ),
                      child: IgnorePointer(
                        ignoring: selectedOrderIdLocal == null, // ⛔ tidak bisa di-klik kalau belum pilih tiket
                        child: Opacity(
                          opacity: selectedOrderIdLocal == null ? 0.6 : 1.0, // efek visual nonaktif
                          child: ExpansionTile(
                            tilePadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            title: Text(
                              selectedProductIdLocal != null
                                  ? (() {
                                final selected = filteredProducts.firstWhere(
                                      (p) => p['id'] == selectedProductIdLocal,
                                  orElse: () => <String, dynamic>{},
                                );

                                if (selected.isEmpty) return "Pilih Produk";
                                return selected['product_name'] ?? "Pilih Produk";
                              })()
                                  : "Pilih Produk",
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: selectedOrderIdLocal == null
                                    ? Colors.grey // teks abu-abu bila nonaktif
                                    : Colors.black,
                              ),
                            ),
                            trailing: Icon(
                              Icons.keyboard_arrow_down,
                              color: selectedOrderIdLocal == null ? Colors.grey : Colors.black,
                            ),

                            // 🔽 bagian dropdown yang bisa di-scroll
                            children: [
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxHeight: 100),
                                child: SingleChildScrollView(
                                  child: Column(
                                    children: filteredProducts.map((product) {
                                      final label = product['product_name'] ?? '';

                                      return InkWell(
                                        onTap: () {
                                          setModalState(() {
                                            selectedProductIdLocal = product['id'];
                                            isExpanded = false;
                                          });
                                          print("📦 Produk dipilih: ${product['id']}");
                                        },
                                        child: Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 12, horizontal: 16),
                                          decoration: const BoxDecoration(
                                            border: Border(
                                              top: BorderSide(color: Colors.black12),
                                            ),
                                          ),
                                          child: Text(
                                            label,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: selectedProductIdLocal == product['id']
                                                  ? const Color(0xFF7B5A35)
                                                  : Colors.black87,
                                              fontWeight: selectedProductIdLocal == product['id']
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),
                    const Text("Judul Klaim"),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        hintText: "Masukkan judul klaim",
                        hintStyle: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: Colors.black, // opsional, bisa diganti
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Colors.black, width: 1),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Colors.black, width: 1.2),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),
                    const Text("Alasan Klaim"),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _reasonController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: "Masukkan alasan klaim...",
                        hintStyle: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: Colors.black, // opsional, bisa diganti
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Colors.black, width: 1),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Colors.black, width: 1.2),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),
                    const Text("Upload Foto Bukti"),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        ElevatedButton(
                          onPressed: () async {
                            final picker = ImagePicker();
                            final XFile? picked =
                            await picker.pickImage(source: ImageSource.gallery);
                            if (picked != null) {
                              setModalState(() {
                                evidencePhoto = File(picked.path);
                              });
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF4A321E),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 12),
                          ),
                          child: const Text(
                            "Pilih File",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            evidencePhoto != null
                                ? evidencePhoto!.path.split('/').last
                                : "Belum ada file dipilih",
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.black,
                              fontWeight: FontWeight.w500,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),
                    Builder(
                      builder: (context) {
                        final bool isFormIncomplete =
                            selectedOrderIdLocal == null ||
                                selectedProductIdLocal == null ||
                                _reasonController.text.isEmpty;

                        return ElevatedButton(
                          onPressed: (isSubmittingClaim || isFormIncomplete)
                              ? null
                              : () {
                            setState(() {
                              // 🟢 simpan id order & product ke variabel utama
                              selectedOrderId = selectedOrderIdLocal;
                            });

                            Navigator.pop(context);
                            _submitWarrantyClaim();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.black,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 45),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                          ),
                          child: isSubmittingClaim
                              ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                              : const Text("Gunakan Tiket"),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        });
      },
    );
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Widget _buildTicketCard(Map<String, dynamic> item, int index) {
    final isExpanded = expandedTicketIndex == index;

    final String statusRaw = (item['STATUS'] ?? 'pending').toString();
    final String reason = item['reason'] ?? '-';
    final String title = item['title'] ?? '-';
    final String productName = item['product_name'] ?? '-';
    final String productImageUrl = item['product_image'] != null
        ? _buildFullImageUrl(item['product_image'])
        : "";
    final String evidenceUrl = item['evidence_photo'] != null
        ? _buildFullImageUrl(item['evidence_photo']) // <-- PANGGIL FUNGSI BARU
        : "";

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black),
      ),
      child: Column(
        children: [
          // ====================== BAGIAN ATAS =======================
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ================= KIRI ==================
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // STATUS
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: _statusColor(statusRaw), // <-- Warna Background Dinamis
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            _translateStatus(statusRaw), // <-- Teks Dinamis
                            style: TextStyle(
                              color: _statusTextColor(statusRaw), // <-- Warna Teks Dinamis
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),

                        const SizedBox(height: 6),

                        Text(
                          "ID Tiket : ${item['ticket_id'] ?? '-'}",
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 12),
                        ),

                        const SizedBox(height: 10),

                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // 🖼️ Gambar Produk
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(7),
                                child: productImageUrl.isNotEmpty
                                    ? Image.network(
                                  productImageUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return const Icon(Icons.broken_image, size: 20, color: Colors.grey);
                                  },
                                )
                                    : const Icon(Icons.image, size: 20, color: Colors.grey),
                              ),
                            ),

                            const SizedBox(width: 10), // Jarak antara gambar dan teks

                            // 📝 Nama Produk
                            Expanded(
                              child: Text(
                                productName,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.black,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // ================= KANAN (FOTO BUKTI) ================
                Container(width: 1, color: Colors.black),

                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Alasan Klaim :",
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: Color(0xFF7C684C),
                          ),
                        ),
                        Text(
                          reason,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ====================== BAGIAN BAWAH (HEADER) =======================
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
                const Expanded(
                  child: Text(
                    "Detail",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
                Container(
                  width: 25,
                  height: 25,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      setState(() {
                        expandedTicketIndex = isExpanded ? null : index;
                      });
                    },
                    iconSize: 22,
                    icon: Icon(
                      isExpanded
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      color: Colors.black,
                    ),
                  ),
                )
              ],
            ),
          ),

          // ====================== EXPANDED CONTENT =======================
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
                  // 🟤 Respon admin
                  const Text(
                    "Respon Admin :",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    item["admin_comment"] ?? "Belum ada respon",
                    style: const TextStyle(fontSize: 13),
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    "Foto Bukti :",
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),

                  Container(
                    width: double.infinity,
                    height: 140,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.black, width: 1),
                    ),
                    child: evidenceUrl.isEmpty
                        ? const Center(child: Text("Tidak ada foto"))
                        : Image.network(
                      evidenceUrl,
                      fit: BoxFit.cover,
                    ),
                  ),
                  if (statusRaw.toLowerCase() == 'rejected') ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => _showReclaimPopup(item), // Buka popup klaim ulang
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.black,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text("Klaim Ulang"),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // 1. KONTEN UTAMA
        Scaffold(
          backgroundColor: const Color(0xFFFFFFFF),
          appBar: const CustomHeader(height: 70),
          body: isLoading
              ? const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text("Loading", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.black)),
              ],
            ),
          )
              : Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Klaim Garansi", style: TextStyle(color: Colors.black, fontWeight: FontWeight.w600, fontSize: 20)),
                    ElevatedButton(
                      onPressed: _showWarrantyPopup,
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8)),
                      child: const Text("Ajukan Klaim", style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: usedTickets.isEmpty
                    ? const Center(child: Text("Belum ada klaim garansi."))
                    : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  itemCount: usedTickets.length,
                  itemBuilder: (context, index) {
                    return _buildTicketCard(usedTickets[index], index);
                  },
                ),
              ),
            ],
          ),
          bottomNavigationBar: const CustomNavBar(currentIndex: 4),
        ),

        // 2. OVERLAY PROCESS SCREEN (LOADING)
        // Muncul ketika isSubmittingClaim = true (saat POST atau PATCH)
        if (isSubmittingClaim)
          Positioned.fill(
            child: Container(
              color: Colors.black.withOpacity(0.50), // Gelap transparan
              child: const Center(
                child: ProcessScreen(), // Animasi Loading Orbit
              ),
            ),
          ),
      ],
    );
  }
}
