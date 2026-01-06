import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../api_client.dart';
import 'login_page.dart';
import '../widgets/custom_app_notification.dart'; // 🟢 Import Custom Notification

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  bool _isLoading = true;

  String username = '';
  String email = '';
  String phone = '';
  String address = '';

  int totalOrders = 0;
  double totalSpent = 0;
  int cartItems = 0;
  int consultations = 0;

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchProfile();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _usernameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    super.dispose();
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

  Future<void> _fetchProfile() async {
    try {
      final response = await ApiClient.dio.get("/users/profile");
      final data = response.data;

      if (data != null && data['user'] != null) {
        final user = data['user'];
        final stats = data['stats'];

        setState(() {
          username = (user['username'] != null && user['username'].toString().trim().isNotEmpty)
              ? user['username']
              : '';

          email = (user['email'] != null && user['email'].toString().trim().isNotEmpty)
              ? user['email']
              : '';

          phone = (user['phone'] != null && user['phone'].toString().trim().isNotEmpty)
              ? user['phone']
              : '';

          address = (user['address'] != null && user['address'].toString().trim().isNotEmpty)
              ? user['address']
              : '';

          _usernameController.text = username;
          _emailController.text = email;
          _addressController.text = address;
          _phoneController.text = phone;

          totalOrders = stats['total_orders'] ?? 0;
          totalSpent = double.tryParse(stats['total_spent'].toString()) ?? 0.0;
          cartItems = stats['cart_items'] ?? 0;
          consultations = stats['consultations'] ?? 0;
          _isLoading = false;
        });
      }
    } on DioException catch (e) {
      debugPrint("Fetch profile error: ${e.response?.data ?? e.message}");
      setState(() => _isLoading = false);
      // Optional: Tampilkan error saat load
      // _showAppNotification(AppNotificationType.error, "Error", "Gagal memuat profil");
    }
  }

  Future<void> _updateProfile(String username, String email, String phone, String address) async {
    try {
      final response = await ApiClient.dio.patch(
        "/users/profile",
        data: {
          "username": username,
          "email": email,
          "phone": phone,
          "address": address,
        },
      );

      if (response.statusCode == 200) {
        // 🟢 Ganti SnackBar dengan Custom Notification
        _showAppNotification(
          AppNotificationType.success,
          "Berhasil",
          "Profil berhasil diperbarui",
        );
        _fetchProfile();
      }
    } on DioException catch (e) {
      // 🟢 Ganti SnackBar dengan Custom Notification
      _showAppNotification(
        AppNotificationType.error,
        "Gagal",
        "Gagal update profil: ${e.response?.statusMessage ?? 'Terjadi kesalahan'}",
      );
    }
  }

  Future<void> _logout() async {
    // Tambahkan baris untuk menghapus sesi Google Sign-In
    try {
      // Menghapus sesi Google (memastikan dialog muncul saat login berikutnya)
      await _googleSignIn.signOut();
    } catch (e) {
      debugPrint("Google sign out error: $e");
    }

    // Logout dari server (optional, hanya menghapus token server)
    try {
      await ApiClient.dio.post("/auth/logout");
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    // Menghapus semua token aplikasi dari SharedPreferences
    await prefs.clear();

    if (!mounted) return;
    // Navigasi ke LoginPage dan menghapus semua rute sebelumnya
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const LoginPage()),
          (route) => false,
    );
  }

  void _showEditProfilePopup() {
    final emailCtrl = TextEditingController(text: _emailController.text);
    final usernameCtrl = TextEditingController(text: _usernameController.text);
    final addressCtrl = TextEditingController(text: _addressController.text);
    final phoneCtrl = TextEditingController(text: _phoneController.text);

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Akun Saya",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),

                  _buildInputLabel("Email"),
                  _buildInputField(emailCtrl, "Masukkan Email"),
                  const SizedBox(height: 12),

                  _buildInputLabel("Username"),
                  _buildInputField(usernameCtrl, "Masukkan Username"),
                  const SizedBox(height: 12),

                  _buildInputLabel("Alamat"),
                  _buildInputField(addressCtrl, "Masukkan Alamat", maxLines: 2),
                  const SizedBox(height: 12),

                  _buildInputLabel("Nomor Telepon"),
                  _buildInputField(phoneCtrl, "Masukkan Nomor Telepon"),
                  const SizedBox(height: 20),

                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          child: const Text(
                            "Batal",
                            style: TextStyle(
                                color: Colors.white, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(context);
                            _emailController.text = emailCtrl.text;
                            _usernameController.text = usernameCtrl.text;
                            _addressController.text = addressCtrl.text;
                            _phoneController.text = phoneCtrl.text;

                            _updateProfile(
                              _usernameController.text,
                              _emailController.text,
                              _phoneController.text,
                              _addressController.text,
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          child: const Text(
                            "Update Profil",
                            style: TextStyle(
                                color: Colors.white, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showChangePasswordPopup() {
    final currentPassCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    final confirmPassCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Ganti Password",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),

                  _buildInputLabel("Password Saat Ini"),
                  _buildInputField(currentPassCtrl, "Masukkan Password Lama", obscureText: true),
                  const SizedBox(height: 12),

                  _buildInputLabel("Password Baru"),
                  _buildInputField(newPassCtrl, "Masukkan Password Baru", obscureText: true),
                  const SizedBox(height: 12),

                  _buildInputLabel("Konfirmasi Password Baru"),
                  _buildInputField(confirmPassCtrl, "Ulangi Password Baru", obscureText: true),
                  const SizedBox(height: 20),

                  Row(
                    children: [
                      Expanded(
                        flex: 1,
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          child: const Text(
                            "Batal",
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: () async {
                            final currentPassword = currentPassCtrl.text.trim();
                            final newPassword = newPassCtrl.text.trim();
                            final confirmPassword = confirmPassCtrl.text.trim();

                            if (currentPassword.isEmpty ||
                                newPassword.isEmpty ||
                                confirmPassword.isEmpty) {
                              // 🟢 Ganti SnackBar
                              _showAppNotification(
                                AppNotificationType.warning,
                                "Perhatian",
                                "Semua kolom wajib diisi",
                              );
                              return;
                            }

                            if (newPassword != confirmPassword) {
                              // 🟢 Ganti SnackBar
                              _showAppNotification(
                                AppNotificationType.warning,
                                "Gagal",
                                "Konfirmasi password tidak cocok",
                              );
                              return;
                            }

                            try {
                              final response = await ApiClient.dio.patch(
                                "/users/change-password",
                                data: {
                                  "currentPassword": currentPassword,
                                  "newPassword": newPassword,
                                  "confirmNewPassword": confirmPassword,
                                },
                              );

                              if (response.statusCode == 200) {
                                Navigator.pop(context);
                                // 🟢 Ganti SnackBar
                                _showAppNotification(
                                  AppNotificationType.success,
                                  "Berhasil",
                                  "Password berhasil diubah",
                                );
                              }
                            } on DioException catch (e) {
                              // 🟢 Ganti SnackBar
                              _showAppNotification(
                                AppNotificationType.error,
                                "Gagal",
                                "Gagal ubah password: ${e.response?.data ?? 'Terjadi kesalahan'}",
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          child: const Text(
                            "Ganti Password",
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildInputLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.bold,
        color: Colors.black,
        fontSize: 14,
      ),
    );
  }

  Widget _buildInputField(TextEditingController controller, String hint,
      {int maxLines = 1, bool obscureText = false,}) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      obscureText: obscureText,
      decoration: InputDecoration(
        hintText: hint,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: Colors.black),
        ),
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFF301D02),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text("Profile", style: TextStyle(color: Colors.white, fontSize: 16)),
        centerTitle: true,
      ),
      body: _isLoading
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
          : Stack(
        children: [
          // Header coklat melengkung
          Container(
            height: 140,
            decoration: const BoxDecoration(
              color: Color(0xFF301D02),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(25)),
            ),
          ),

          // Konten utama
          SingleChildScrollView(
            padding: const EdgeInsets.only(top: 15),
            child: Column(
              children: [
                // Avatar & info
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 60, left: 24, right: 24),
                      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.black,
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 4)
                        ],
                      ),
                      child: Column(
                        children: [
                          const SizedBox(height: 40),
                          Text(
                            (username.isNotEmpty) ? username : "Username",
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            (phone.isNotEmpty) ? phone : "Nomor Telepon",
                            style: const TextStyle(color: Colors.black54, fontSize: 12),
                          ),
                          Text(
                            (email.isNotEmpty) ? email : "Email",
                            style: const TextStyle(color: Colors.black54, fontSize: 12),
                          ),
                          const SizedBox(height: 20),
                          // Tombol My Account dan Change Password
                          _buildButton("Akun Saya", _showEditProfilePopup),
                          const SizedBox(height: 10),
                          _buildButton("Ganti Password", _showChangePasswordPopup),
                          const SizedBox(height: 20),

                          // Statistik
                          const Align(
                            alignment: Alignment.centerLeft,
                            child: Text("Statistik Pengguna", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          ),
                          const SizedBox(height: 12),
                          _buildStatGrid(),
                          const SizedBox(height: 24),

                          // Logout
                          SizedBox(
                            width: double.infinity,
                            height: 45,
                            child: ElevatedButton.icon(
                              onPressed: _logout,
                              icon: const Icon(Icons.logout, color: Colors.white, size: 18),
                              label: const Text("Logout", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Positioned(
                      top: 0,
                      child: CircleAvatar(
                        radius: 60,
                        backgroundColor: Color(0xFF301D02),
                        child: CircleAvatar(
                          radius: 55,
                          backgroundColor: Colors.white,
                          child: Icon(Icons.person, size: 60, color: Colors.black),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildButton(String text, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      height: 45,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Colors.black),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(text, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w600)),
              const Icon(Icons.chevron_right, color: Colors.black),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatGrid() {
    return GridView.count(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      crossAxisCount: 2,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.38,
      children: [
        _buildStatCard("Total Order", totalOrders.toString()),
        _buildStatCard(
          "Total Membayar",
          totalSpent / 1000000 >= 1
              ? "Rp ${(totalSpent / 1000000).toStringAsFixed(1)}juta"
              : "Rp ${totalSpent.toStringAsFixed(0)}",
        ),
        _buildStatCard("Produk di Keranjang", cartItems.toString()),
        _buildStatCard("Jumlah Konsultasi", consultations.toString()),
      ],
    );
  }

  Widget _buildStatCard(String title, String value) {
    bool isCurrency = value.startsWith('Rp');

    // Pisahkan "Rp" dan nominal
    String currencySymbol = isCurrency ? 'Rp' : '';
    String amount = isCurrency ? value.replaceFirst('Rp ', '') : value;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF7C684C),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w400,
            ),
          ),
          const Spacer(),
          if (isCurrency) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    currencySymbol,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                if (amount.contains("juta")) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        amount.replaceAll("juta", "").trim(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 22,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Text(
                        "juta",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ],
                  )
                ] else
                  Text(
                    amount,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 22,
                    ),
                  ),
              ],
            ),
          ] else
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 22,
              ),
            ),
        ],
      ),
    );
  }
}