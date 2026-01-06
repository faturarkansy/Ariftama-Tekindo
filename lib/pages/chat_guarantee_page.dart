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
import 'claim_guarantee_page.dart';

class ChatGuaranteePage extends StatefulWidget {
  const ChatGuaranteePage({super.key});

  @override
  State<ChatGuaranteePage> createState() => _ChatGuaranteePageState();
}

class _ChatGuaranteePageState extends State<ChatGuaranteePage> {
  final ScrollController _chatController = ScrollController();
  final TextEditingController _reasonController = TextEditingController();
  final TextEditingController _chatInputController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();

  // 🟢 [NEW] Variabel tambahan untuk klaim garansi
  List<Map<String, dynamic>> completedOrders = [];
  int? selectedOrderId;
  File? evidencePhoto;
  bool isSubmittingClaim = false;

  IO.Socket? socket;
  String? jwtToken;
  String? roomId;
  List<Map<String, dynamic>> messages = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _initChat();
  }

  Future<void> _initChat() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      jwtToken = prefs.getString('ACCESS_TOKEN');

      final response = await ApiClient.dio.get('/chat/room');
      final data = response.data;

      setState(() {
        roomId = data['room']['id'].toString();
        messages = List<Map<String, dynamic>>.from(data['messages']);
        isLoading = false;
      });

      _initSocket();
      _fetchUserTickets();
    } catch (e) {
      print("❌ Error init chat: $e");
      setState(() => isLoading = false);
    }
  }

  Future<void> _fetchUserTickets() async {
    try {
      final response = await ApiClient.dio.get(
        '/complaints/tickets',
        options: Options(
          headers: {
            'Authorization': 'Bearer $jwtToken',
          },
        ),
      );

      final List<dynamic> data = response.data;

      setState(() {
        completedOrders = List<Map<String, dynamic>>.from(data);
      });
    } catch (e) {
      print("⚠️ Gagal mengambil data tiket: $e");
    }
  }


  // 🟢 [NEW] Kirim klaim garansi
  // 🟢 [MODIFIED] Kirim klaim garansi dengan validasi tiket duplikat
  Future<void> _submitWarrantyClaim() async {
    try {
      if (selectedOrderId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pilih pesanan terlebih dahulu.')),
        );
        return;
      }

      setState(() => isSubmittingClaim = true);

      // 🔵 [NEW] Ambil detail tiket terpilih
      final selectedTicket = completedOrders.firstWhere(
            (t) => t['order_id'] == selectedOrderId,
        orElse: () => {},
      );

      if (selectedTicket.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tiket tidak ditemukan.')),
        );
        setState(() => isSubmittingClaim = false);
        return;
      }

      final selectedOrderDate = selectedTicket['order_date'];
      final selectedProductName = selectedTicket['product_name'];

      // 🔵 [NEW] Cek apakah ada tiket lain dengan order_date & product_name sama
      final duplicateTicket = completedOrders.firstWhere(
            (t) =>
        t['order_date'] == selectedOrderDate &&
            t['product_name'] == selectedProductName,
        orElse: () => {},
      );

      // 🔵 [NEW] Jika ditemukan tiket yang sama, gunakan id tiket tersebut
      final ticketIdToUse = duplicateTicket.isNotEmpty
          ? duplicateTicket['id']
          : selectedTicket['id'];

      print("🎟️ Tiket yang digunakan untuk klaim: $ticketIdToUse");

      final formData = FormData.fromMap({
        'ticket_id': ticketIdToUse.toString(), // 🔵 gunakan tiket hasil validasi
        'title': _titleController.text.isEmpty
            ? 'Klaim Garansi Pesanan #$ticketIdToUse'
            : _titleController.text,
        'reason': _reasonController.text,
        if (evidencePhoto != null)
          'evidence_photo': await MultipartFile.fromFile(
            evidencePhoto!.path,
            filename: evidencePhoto!.path.split('/').last,
          ),
      });

      print("📦 Data dikirim ke /complaint/tickets: ${formData.fields}");
      print("🖼️ File: ${evidencePhoto?.path}");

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
        print("✅ Klaim berhasil: ${response.data}");
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Klaim garansi berhasil dikirim!')),
        );

        _titleController.clear();
        _reasonController.clear();
        setState(() {
          evidencePhoto = null;
        });
      } else {
        print("⚠️ Status code tidak sesuai: ${response.statusCode}");
        print("📄 Response: ${response.data}");
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal mengirim klaim garansi.')),
        );
      }
    } catch (e) {
      if (e is DioException && e.response != null) {
        print("❌ Error response: ${e.response?.data}");
        print("❌ Status: ${e.response?.statusCode}");
      }
      print("❌ Error submit klaim: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Terjadi kesalahan saat mengirim klaim.')),
      );
    } finally {
      setState(() => isSubmittingClaim = false);
    }
  }


  void _initSocket() {
    if (jwtToken == null) {
      print("❌ JWT Token not found!");
      return;
    }

    // 🎯 Ganti: Ambil URL langsung tanpa '/api'
    const String serverUrl = "https://api.cvariftamatekindo.my.id";

    print("🌐 Socket Server URL: $serverUrl");

    // 🔹 Tutup koneksi lama jika ada
    socket?.disconnect();
    socket?.dispose();

    // 🔹 Buat koneksi baru sesuai mekanisme dari file socketio_test_client.html
    socket = IO.io(
      serverUrl,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': jwtToken})
          .setReconnectionAttempts(5)
          .setReconnectionDelay(2000)
          .disableAutoConnect()
          .build(),
    );

    socket!.onConnect((_) {
      print("✅ Socket connected: ${socket!.id}");
      socket!.emit('join_chat');
    });

    socket!.on('connect_error', (err) {
      print("⚠️ Socket connect_error: ${err.toString()}");
    });

    socket!.on('disconnect', (_) {
      print("❌ Socket disconnected");
    });

    socket!.onAny((event, data) {
      print("📩 Event: $event, Data: $data");
    });

    socket!.on('new_message', (data) {
      final msg = Map<String, dynamic>.from(data);

      // Pastikan field sender valid (default ke admin jika tidak ada)
      final sender = msg['sender'] ?? 'admin';

      // Cegah duplikasi pesan user yang baru dikirim
      if (messages.isEmpty ||
          messages.last['message'] != msg['message'] ||
          messages.last['sender'] != sender) {
        setState(() {
          messages.add(msg);
        });
      }

      _scrollToBottom();
    });

    socket!.on('joined_room', (data) {
      print("📥 Joined Room: $data");
    });

    socket!.connect();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chatController.hasClients) {
        _chatController.animateTo(
          _chatController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _sendMessage() {
    final text = _chatInputController.text.trim();
    if (text.isEmpty || socket == null) return;

    final messageData = {
      'message': text,
      if (roomId != null) 'roomId': roomId,
    };

    print("📤 Emit send_message: $messageData");
    socket!.emit('send_message', messageData);

    // 🚫 Tidak menambah langsung ke messages
    // Karena server akan mem-broadcast ulang ke semua peserta (termasuk user sendiri)

    _chatInputController.clear();
    _scrollToBottom();
  }

  void _markMessagesRead() {
    if (roomId == null || socket == null) return;
    socket!.emit('mark_messages_read', {'roomId': roomId});
  }

  String _getChatDate() {
    if (messages.isEmpty) return "-";

    // Ambil tanggal dari pesan pertama (atau terakhir jika kamu mau)
    final firstMessage = messages.first;
    final timestamp = firstMessage['createdAt'] ?? firstMessage['timestamp'] ?? '';

    if (timestamp.isEmpty) return "-";

    try {
      final date = DateTime.parse(timestamp);
      final formatted = "${date.day.toString().padLeft(2, '0')}/"
          "${date.month.toString().padLeft(2, '0')}/"
          "${date.year}";
      return formatted;
    } catch (e) {
      print("⚠️ Gagal parsing tanggal: $e");
      return "-";
    }
  }


  void _showWarrantyPopup() {
    bool isExpanded = false;
    showDialog(
      context: context,
      builder: (context) {
        int? selectedOrderIdLocal;
        int? selectedProductIdLocal;

        // Ambil daftar unik order_id
        final uniqueOrders = completedOrders.fold<Map<int, Map<String, dynamic>>>({}, (map, ticket) {
          final orderId = ticket['order_id'];
          if (!map.containsKey(orderId)) {
            map[orderId] = ticket;
          }
          return map;
        }).values.toList();

        return StatefulBuilder(builder: (context, setModalState) {
          // Ambil produk berdasarkan order_id terpilih
          final filteredProducts = completedOrders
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
                        hintText: "Masukkan judul klaim (opsional)",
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
                            backgroundColor: const Color(0xFF4A321E),
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: const Color(0xFFE0E0E0), // abu muda
                            disabledForegroundColor: const Color(0xFF757575), // abu tua
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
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
    socket?.disconnect();
    socket?.dispose();
    _chatController.dispose();
    _chatInputController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFFFF),
      appBar: const CustomHeader(height: 70),
      body: isLoading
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
          : Column(
            children: [
              Padding(
                padding:
                const EdgeInsets.symmetric(horizontal:  24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Chat",
                      style: TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.w600,
                        fontSize: 20,
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ClaimGuaranteePage(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                      ),
                      child: const Text(
                        "Klaim Garansi",
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Container(
                  margin: const EdgeInsets.only(left: 24, right: 24, bottom: 24),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.black, width: 1),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                          child: ListView.builder(
                            controller: _chatController,
                            padding: const EdgeInsets.symmetric(horizontal: 0),
                            itemCount: messages.length,
                            itemBuilder: (context, index) {

                              final chat = messages[index];
                              final isCustomer = chat['sender'] == 'user';
                              final text = chat['message'] ?? '';
                              final desc = chat['desc'] ?? '';
                              final List<String> images = (chat['images'] ?? []).cast<String>();
                              print("📨 sender: ${chat['sender']}, message: ${chat['message']}");
                              // Ambil dan format tanggal pesan
                              final timestamp = chat['createdAt'] ?? chat['timestamp'] ?? '';
                              DateTime? messageDate;
                              try {
                                messageDate = DateTime.parse(timestamp);
                              } catch (_) {}

                              // Bandingkan tanggal sebelumnya
                              bool showDateHeader = false;
                              if (messageDate != null) {
                                if (index == 0) {
                                  showDateHeader = true;
                                } else {
                                  final prevChat = messages[index - 1];
                                  final prevTimestamp = prevChat['createdAt'] ?? prevChat['timestamp'] ?? '';
                                  DateTime? prevDate;
                                  try {
                                    prevDate = DateTime.parse(prevTimestamp);
                                  } catch (_) {}

                                  if (prevDate == null ||
                                      prevDate.year != messageDate.year ||
                                      prevDate.month != messageDate.month ||
                                      prevDate.day != messageDate.day) {
                                    showDateHeader = true;
                                  }
                                }
                              }

                              final formattedDate = messageDate != null
                                  ? DateFormat("d MMMM yyyy", "id_ID").format(messageDate)
                                  : "-";

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  if (showDateHeader)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 0, bottom: 6),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
                                        decoration: BoxDecoration(
                                          color: Colors.black,
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          formattedDate,
                                          style: const TextStyle(color: Colors.white, fontSize: 12),
                                        ),
                                      ),
                                    ),
                                  Align(
                                    alignment: isCustomer
                                        ? Alignment.centerRight
                                        : Alignment.centerLeft,
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(vertical: 6),
                                      padding: const EdgeInsets.only(top: 8, bottom: 12, left: 12, right: 12),
                                      constraints: BoxConstraints(
                                        maxWidth: MediaQuery.of(context).size.width * 0.7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isCustomer
                                            ? Colors.brown[800]
                                            : Colors.grey[200],
                                        borderRadius: BorderRadius.only(
                                          topLeft: const Radius.circular(12),
                                          topRight: const Radius.circular(12),
                                          bottomRight: isCustomer
                                              ? Radius.zero
                                              : const Radius.circular(12),
                                          bottomLeft: isCustomer
                                              ? const Radius.circular(12)
                                              : Radius.zero,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          if (images.isNotEmpty)
                                            Wrap(
                                              spacing: 8,
                                              children: images
                                                  .map(
                                                    (url) => ClipRRect(
                                                  borderRadius: BorderRadius.circular(6),
                                                  child: Image.network(
                                                    url,
                                                    width: 100,
                                                    height: 80,
                                                    fit: BoxFit.cover,
                                                  ),
                                                ),
                                              )
                                                  .toList(),
                                            ),
                                          if (text.isNotEmpty)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 4),
                                              child: Text(
                                                text,
                                                style: TextStyle(
                                                  color: isCustomer
                                                      ? Colors.white
                                                      : Colors.black,
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ),
                                          if (desc.isNotEmpty)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 4),
                                              child: Text(
                                                desc,
                                                style: TextStyle(
                                                  color: isCustomer
                                                      ? Colors.white70
                                                      : Colors.black54,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          )
                      ),
                      Container(
                        padding: const EdgeInsets.only(top: 8),
                        color: Colors.white,
                        child: Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 40, // 🔹 samakan tinggi TextField dan tombol
                                child: TextField(
                                  controller: _chatInputController,
                                  decoration: InputDecoration(
                                    hintText: "Ketik di sini.....",
                                    filled: true,
                                    fillColor: Colors.grey[200],
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 0, // biar teks tetap di tengah
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                  onTap: _markMessagesRead,
                                  style: const TextStyle(fontSize: 14),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              height: 40, // 🔹 samakan tinggi dengan TextField
                              child: ElevatedButton(
                                onPressed: _sendMessage,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.black,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 20),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: const Text("Kirim", style: TextStyle(fontSize: 14)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
      ),
      bottomNavigationBar: const CustomNavBar(currentIndex: 4),
    );
  }
}
