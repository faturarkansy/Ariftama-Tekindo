import 'package:flutter/material.dart';
import 'package:animated_splash_screen/animated_splash_screen.dart';
// import 'package:lottie/lottie.dart'; // ❌ Hapus ini karena tidak pakai Lottie lagi
import 'package:page_transition/page_transition.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Import halaman tujuan
import 'on_boarding_screen.dart';
import 'katalog_page.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  // 🟢 FUNGSI PENGECEKAN TOKEN
  Future<Widget> _cekStatusLogin() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("ACCESS_TOKEN");

    // Logika Percabangan
    if (token != null && token.isNotEmpty) {
      // User sudah login -> Langsung Katalog
      return const CatalogPage();
    } else {
      // User belum login -> Ke Onboarding dulu
      return const OnBoardingScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSplashScreen.withScreenFunction(
      // 🟢 Ganti Lottie dengan Image.asset
      splash: Image.asset(
        'assets/images/logo.png', // Pastikan path ini sesuai dengan folder Anda
        fit: BoxFit.contain,      // Agar gambar proporsional
      ),

      splashIconSize: 45, // Atur ukuran logo di sini jika perlu

      // 🟢 Fungsi cek status login
      screenFunction: () async {
        return await _cekStatusLogin();
      },

      duration: 3000,
      backgroundColor: Colors.white,
      pageTransitionType: PageTransitionType.fade,
    );
  }
}