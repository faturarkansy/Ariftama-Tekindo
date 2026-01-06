import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dio/dio.dart';
import '../api_client.dart'; // Pastikan path ini sesuai
import '../widgets/custom_app_notification.dart'; // 🟢 Import file notifikasi custom

class NotificationPage extends StatefulWidget {
  const NotificationPage({super.key});

  @override
  State<NotificationPage> createState() => _NotificationPageState();
}

class _NotificationPageState extends State<NotificationPage> {
  List<dynamic> _notifications = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchNotifications();
  }

  // 🟢 Helper: Menampilkan Custom Notification (Overlay)
  void _showAppNotification(AppNotificationType type, String title, String message) {
    final overlay = Overlay.of(context);
    late OverlayEntry entry;

    entry = OverlayEntry(
      builder: (context) => Positioned(
        top: 105, // Muncul di area atas (SafeArea)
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

    // Hapus otomatis setelah 3 detik
    Future.delayed(const Duration(seconds: 3), () {
      if (entry.mounted) {
        entry.remove();
      }
    });
  }

  // 🟢 GET: Ambil semua notifikasi
  Future<void> _fetchNotifications() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await ApiClient.dio.get('/notifications');

      if (response.statusCode == 200) {
        setState(() {
          _notifications = response.data['notifications'];
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = "Gagal memuat notifikasi";
        _isLoading = false;
      });
      // Opsional: Tampilkan notifikasi error juga jika mau
      // _showAppNotification(AppNotificationType.error, "Error", "Gagal mengambil data");
      print("Error fetching notifications: $e");
    }
  }

  // 🟢 POST: Tandai satu notifikasi sudah dibaca
  Future<void> _markAsRead(int id, int index) async {
    if (_notifications[index]['status'] == 'unread') {
      setState(() {
        _notifications[index]['status'] = 'read';
        _notifications[index]['read_at'] = DateTime.now().toString();
      });

      try {
        await ApiClient.dio.post('/notifications/$id/read');
      } catch (e) {
        print("Gagal menandai notifikasi: $e");
        // Kembalikan status jika gagal (opsional)
      }
    }
  }

  // 🟢 POST: Tandai semua sudah dibaca
  Future<void> _markAllAsRead() async {
    try {
      await ApiClient.dio.post('/notifications/read-all');

      setState(() {
        for (var notification in _notifications) {
          notification['status'] = 'read';
          notification['read_at'] = DateTime.now().toString();
        }
      });

      // 🟢 GANTI SNACKBAR DENGAN CUSTOM NOTIFICATION
      _showAppNotification(
        AppNotificationType.success,
        "Berhasil",
        "Semua notifikasi ditandai sudah dibaca",
      );
    } catch (e) {
      // 🟢 GANTI SNACKBAR DENGAN CUSTOM NOTIFICATION
      _showAppNotification(
        AppNotificationType.error,
        "Gagal",
        "Gagal memproses permintaan",
      );
    }
  }

  // Helper format tanggal
  String _formatDate(String? dateStr) {
    if (dateStr == null) return "";
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('d MMM yyyy, HH:mm').format(date);
    } catch (e) {
      return dateStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFF301D02),
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text("Notifikasi", style: TextStyle(color: Colors.white, fontSize: 16)),
        centerTitle: true,
        actions: [
          if (_notifications.isNotEmpty)
            IconButton(
              tooltip: "Tandai semua sudah dibaca",
              icon: const Icon(Icons.done_all, color: Colors.white),
              onPressed: _markAllAsRead,
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text(_errorMessage!),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _fetchNotifications,
              child: const Text("Coba Lagi"),
            )
          ],
        ),
      );
    }

    if (_notifications.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.notifications_off_outlined, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text("Belum ada notifikasi", style: TextStyle(color: Colors.grey[600])),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchNotifications,
      child: ListView.separated(
        padding: const EdgeInsets.all(24),
        itemCount: _notifications.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = _notifications[index];
          final isUnread = item['status'] == 'unread';

          return Container(
            decoration: BoxDecoration(
              color: isUnread ? const Color(0xFFFFF8E1) : Colors.white,
              border: Border.all(color: Colors.black),
              borderRadius: BorderRadius.circular(12),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                _markAsRead(item['id'], index);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      child: Icon(
                        isUnread ? Icons.notifications_active : Icons.notifications_none,
                        color: isUnread ? const Color(0xFF301D02) : Colors.grey,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 16),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  item['title'] ?? 'Notifikasi',
                                  style: TextStyle(
                                    fontWeight: isUnread ? FontWeight.bold : FontWeight.normal,
                                    fontSize: 15,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                              if (isUnread)
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: Colors.red,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item['body'] ?? '',
                            style: TextStyle(
                              fontSize: 13,
                              color: isUnread ? Colors.black87 : Colors.grey[600],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.bottomRight,
                            child: Text(
                              _formatDate(item['created_at']),
                              style: TextStyle(fontSize: 11, color: Colors.black),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}