import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quickalert/quickalert.dart';
import 'katalog_page.dart';
import 'registration_page.dart';
import '../api_client.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  bool _loading = false;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    setState(() {
      _loading = true;
    });

    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      if (!mounted) return;
      QuickAlert.show(
        context: context,
        type: QuickAlertType.error,
        title: "Login Gagal",
        text: "Email dan password wajib diisi",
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
      QuickAlert.show(
        context: context,
        type: QuickAlertType.success,
        title: "Sukses",
        text: data["message"],
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString("ACCESS_TOKEN", data["token"]);

      Future.delayed(const Duration(seconds: 2), () {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const CatalogPage()),
        );
      });
    } on DioException catch (e) {
      final message = e.response?.data["message"] ?? "Login gagal";
      if (!mounted) return;
      QuickAlert.show(
        context: context,
        type: QuickAlertType.error,
        title: "Gagal",
        text: message,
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
        QuickAlert.show(
          context: context,
          type: QuickAlertType.error,
          title: "Gagal",
          text: "Email wajib diisi",
        );
        return;
      }

      try {
        final response = await ApiClient.dio.post(
          "/auth/forgot-password",
          data: {"email": email},
        );
        if (!mounted) return;
        QuickAlert.show(
          context: context,
          type: QuickAlertType.success,
          title: "Berhasil",
          text: response.data["message"] ?? "Kode PIN terkirim ke email",
        );
      } on DioException catch (e) {
        final message = e.response?.data["message"] ?? "Gagal mengirim email";
        QuickAlert.show(
          context: context,
          type: QuickAlertType.error,
          title: "Error",
          text: message,
        );
      }
    }

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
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
                        QuickAlert.show(
                          context: context,
                          type: QuickAlertType.error,
                          title: "Gagal",
                          text: "PIN harus 4 digit",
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
        QuickAlert.show(
          context: context,
          type: QuickAlertType.error,
          title: "Gagal",
          text: "Semua field wajib diisi",
        );
        return;
      }
      if (newPassword != confirmPassword) {
        QuickAlert.show(
          context: context,
          type: QuickAlertType.error,
          title: "Gagal",
          text: "Password konfirmasi tidak sama",
        );
        return;
      }

      try {
        final response = await ApiClient.dio.post(
          "/auth/reset-password",
          data: {
            "email": email,
            "pin": pin,
            "newPassword": newPassword,
            "confirmNewPassword": confirmPassword,
          },
        );

        if (!mounted) return;
        QuickAlert.show(
          context: context,
          type: QuickAlertType.success,
          title: "Sukses",
          text: response.data["message"] ?? "Password berhasil direset",
        );

        Navigator.pop(context);
      } on DioException catch (e) {
        final message = e.response?.data["message"] ?? "Gagal mereset password";
        QuickAlert.show(
          context: context,
          type: QuickAlertType.error,
          title: "Error",
          text: message,
        );
      }
    }

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
                    onPressed: () {},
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
