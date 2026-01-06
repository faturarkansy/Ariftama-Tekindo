import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'katalog_page.dart';
import 'registration_page.dart';
import '../api_client.dart';
import '../widgets/custom_app_notification.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'dart:developer';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    // Ganti dengan Client ID Web yang baru dari gambar 1
    clientId: '834750039990-ug6fpiohi0uihdm5pg5agmpr3p3okb4l.apps.googleusercontent.com',
  );
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  bool _loading = false;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  // --- Fungsi untuk Menampilkan Notifikasi Kustom Menggunakan Overlay ---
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

  Future<void> _login() async {
    setState(() {
      _loading = true;
    });

    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      if (!mounted) return;
      // Ganti notifikasi error
      _showNotification(
        AppNotificationType.error,
        "Login Gagal",
        "Email dan password wajib diisi",
      );
      setState(() => _loading = false);
      return;
    }

    try {
      final response = await ApiClient.dio.post(
        "/auth/login",
        data: {
          "emailOrUsername": email,
          "password": password,
        },
      );

      final data = response.data;

      if (!mounted) return; // ✅ aman dari async gap
      // Ganti notifikasi sukses
      _showNotification(
        AppNotificationType.success,
        "Sukses",
        data["message"],
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString("ACCESS_TOKEN", data["token"]);

      // Penundaan untuk navigasi (Lebih dari 3 detik durasi notifikasi)
      Future.delayed(const Duration(seconds: 4), () {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const CatalogPage()),
        );
      });
    } on DioException catch (e) {
      final message = e.response?.data["message"] ?? "Login gagal";
      if (!mounted) return;
      // Ganti notifikasi error
      _showNotification(
        AppNotificationType.error,
        "Gagal",
        message,
      );
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  // ---------------- FORGOT PASSWORD ----------------
  void _showForgotPasswordDialog() {
    final TextEditingController forgotEmailController = TextEditingController();
    final List<TextEditingController> pinControllers =
    List.generate(4, (index) => TextEditingController());

    Future<void> sendForgotPassword() async {
      final email = forgotEmailController.text.trim();
      if (email.isEmpty) {
        if (!mounted) return;
        // Ganti QuickAlert error
        _showNotification(
          AppNotificationType.error,
          "Gagal",
          "Email wajib diisi",
        );
        return;
      }

      try {
        final response = await ApiClient.dio.post(
          "/auth/forgot-password",
          data: {"email": email},
        );
        if (!mounted) return;
        // Ganti QuickAlert sukses
        _showNotification(
          AppNotificationType.success,
          "Berhasil",
          response.data["message"] ?? "Kode PIN terkirim ke email",
        );
      } on DioException catch (e) {
        final message = e.response?.data["message"] ?? "Gagal mengirim email";
        // Ganti QuickAlert error
        _showNotification(
          AppNotificationType.error,
          "Error",
          message,
        );
      }
    }

    // ... (sisa kode dialog lupa password)
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Lupa Password",
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF3B2C14),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  "Kami akan mengirimkan pesan ke Email anda untuk mereset password.",
                  style: TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 12),

                // Input Email
                TextField(
                  controller: forgotEmailController,
                  decoration: InputDecoration(
                    hintText: "Masukkan Email anda",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Tombol Kirim Email
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: sendForgotPassword,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    child: const Text("Kirim", style: TextStyle(color: Colors.white)),
                  ),
                ),

                const SizedBox(height: 20),
                const Text(
                  "Masukkan kode PIN yang tertera pada Email",
                  style: TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 20),

                // PIN Input
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(4, (index) {
                    return SizedBox(
                      width: 50,
                      height: 50,
                      child: TextField(
                        controller: pinControllers[index],
                        textAlign: TextAlign.center,
                        maxLength: 1,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          counterText: "",
                          border: OutlineInputBorder(),
                        ),
                        style: const TextStyle(fontSize: 20),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 20),

                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: () {
                      String pin = pinControllers.map((c) => c.text).join();
                      String email = forgotEmailController.text.trim();

                      if (pin.length != 4) {
                        // Ganti QuickAlert error
                        if (!mounted) return;
                        _showNotification(
                          AppNotificationType.error,
                          "Gagal",
                          "PIN harus 4 digit",
                        );
                        return;
                      }

                      Navigator.pop(context);
                      _showResetPasswordDialog(email, pin);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6)),
                    ),
                    child: const Text("OK", style: TextStyle(color: Colors.white)),
                  ),
                )
              ],
            ),
          ),
        );
      },
    );
  }

  // ---------------- RESET PASSWORD ----------------
  void _showResetPasswordDialog(String email, String pin) {
    final TextEditingController newPasswordController = TextEditingController();
    final TextEditingController confirmPasswordController =
    TextEditingController();

    Future<void> resetPassword() async {
      final newPassword = newPasswordController.text.trim();
      final confirmPassword = confirmPasswordController.text.trim();

      if (newPassword.isEmpty || confirmPassword.isEmpty) {
        // Ganti QuickAlert error
        if (!mounted) return;
        _showNotification(
          AppNotificationType.error,
          "Gagal",
          "Semua field wajib diisi",
        );
        return;
      }
      if (newPassword != confirmPassword) {
        // Ganti QuickAlert error
        if (!mounted) return;
        _showNotification(
          AppNotificationType.error,
          "Gagal",
          "Password konfirmasi tidak sama",
        );
        return;
      }

      try {
        final requestData = {
          "email": email,
          "pin": pin,
          "newPassword": newPassword,
          "confirmNewPassword": confirmPassword,
        };

        final response = await ApiClient.dio.post(
          "/auth/reset-password",
          data: requestData,
        );

        if (!mounted) return;
        // Ganti QuickAlert sukses
        _showNotification(
          AppNotificationType.success,
          "Sukses",
          response.data["message"] ?? "Password berhasil direset",
        );

        // Tunggu hingga notifikasi hilang (3 detik) + sedikit penundaan
        Future.delayed(const Duration(seconds: 4), () {
          if (!mounted) return;
          // Tutup dialog reset password
          Navigator.pop(context);
        });

      } on DioException catch (e) {
        final message = e.response?.data["message"] ?? "Gagal mereset password";

        // Ganti QuickAlert error
        if (!mounted) return;
        _showNotification(
          AppNotificationType.error,
          "Error",
          message,
        );
      }
    }

    // ... (sisa kode dialog reset password)
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Reset Password",
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF3B2C14)),
                ),
                const SizedBox(height: 20),

                TextField(
                  controller: newPasswordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    hintText: "Masukkan Password Baru",
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6)),
                    contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                ),
                const SizedBox(height: 12),

                TextField(
                  controller: confirmPasswordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    hintText: "Konfirmasi Password Baru",
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6)),
                    contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                ),
                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: resetPassword,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6)),
                    ),
                    child: const Text("Simpan",
                        style: TextStyle(color: Colors.white)),
                  ),
                )
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleGoogleSignIn() async {
    if (_loading) return;

    setState(() {
      _loading = true;
    });

    try {
      // 1. Sign-in Google
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        if (mounted) {
          _showNotification(
            AppNotificationType.warning,
            "Login Dibatalkan",
            "Login dengan Google dibatalkan.",
          );
        }
        return;
      }

      // 2. Dapatkan Authentication (Termasuk token)
      final GoogleSignInAuthentication googleAuth =
      await googleUser.authentication;

      // 🔥 Tambahkan LOG untuk debugging
      print("Google User Email: ${googleUser.email}");
      print("Google Display Name: ${googleUser.displayName}");
      print("Google ID: ${googleUser.id}");
      print("Access Token: ${googleAuth.accessToken}");
      print("ID Token: ${googleAuth.idToken}");

      final String? idToken = googleAuth.idToken;

      if (idToken == null) {
        if (mounted) {
          _showNotification(
            AppNotificationType.error,
            "Error",
            "Gagal mendapatkan ID Token Google.",
          );
        }
        return;
      }

      // 3. Kirim Token ke Backend
      final response = await ApiClient.dio.post(
        "/auth/google",
        data: {"idToken": idToken},
      );

      final data = response.data;
      if (!mounted) return;

      _showNotification(
        AppNotificationType.success,
        "Sukses",
        data["message"] ?? "Login dengan Google berhasil!",
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString("ACCESS_TOKEN", data["token"]);

      Future.delayed(const Duration(seconds: 4), () {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const CatalogPage()),
        );
      });

    } on DioException catch (e) {
      log("--- DIO EXCEPTION (Google Login) ---");
      log("Error: ${e.toString()}");
      log("Response Data: ${e.response?.data.toString()}");
      log("--- END DIO EXCEPTION ---");

      final message =
          e.response?.data["message"] ?? "Login Google gagal. Coba lagi.";
      if (!mounted) return;
      _showNotification(
        AppNotificationType.error,
        "Gagal",
        message,
      );

    } catch (e, stacktrace) {
      log("--- GENERAL EXCEPTION (Google Login) ---");
      log("Error Type: ${e.runtimeType}");
      log("Error Detail: ${e.toString()}");
      log("Stacktrace: $stacktrace");
      log("--- END GENERAL EXCEPTION ---");

      if (!mounted) return;
      _showNotification(
        AppNotificationType.error,
        "Error",
        "Terjadi kesalahan: ${e.toString()}",
      );
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }


  // ---------------- WIDGET BUILD (TIDAK BERUBAH) ----------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFFFF),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 40),
        child: Center(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Login",
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF3B2C14),
                  ),
                ),
                const SizedBox(height: 32),

                // Email
                const Text(
                  "Email",
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: emailController,
                  decoration: InputDecoration(
                    hintText: "Masukkan Email",
                    hintStyle: const TextStyle(fontSize: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                    contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                ),
                const SizedBox(height: 20),

                // Password
                const Text(
                  "Password",
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: passwordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    hintText: "Masukkan Password",
                    hintStyle: const TextStyle(fontSize: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                    contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                ),

                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _showForgotPasswordDialog,
                    child: const Text(
                      "Lupa Akun?",
                      style: TextStyle(
                        color: Color(0xFF3B2C14),
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),

                // Login Button
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: _login,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    child: _loading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text(
                      "Login",
                      style: TextStyle(fontSize: 16, color: Colors.white),
                    ),
                  ),
                ),

                const SizedBox(height: 16),
                const Center(
                  child: Text(
                    "atau",
                    style: TextStyle(fontSize: 14),
                  ),
                ),
                const SizedBox(height: 16),

                // Google Login
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: _handleGoogleSignIn,
                    icon: Image.asset(
                      "assets/images/google.png",
                      height: 22,
                      width: 22,
                    ),
                    label: const Text(
                      "Login dengan Google",
                      style: TextStyle(fontSize: 15, color: Colors.black),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: Colors.black12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                      elevation: 2,
                      shadowColor: Colors.black.withValues(alpha:0.1),
                    ),
                  ),
                ),

                const SizedBox(height: 28),
                const Divider(thickness: 1),
                const SizedBox(height: 12),

                const Center(
                  child: Text(
                    "Tidak memiliki Akun?",
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                ),
                const SizedBox(height: 12),

                // Register
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const RegistrationPage(),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    child: const Text(
                      "Registrasi",
                      style: TextStyle(fontSize: 16, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}