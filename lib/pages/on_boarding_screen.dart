import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'login_page.dart';
import 'katalog_page.dart';

class OnBoardingScreen extends StatefulWidget {
  const OnBoardingScreen({super.key});

  @override
  State<OnBoardingScreen> createState() => _OnBoardingScreenState();
}

class _OnBoardingScreenState extends State<OnBoardingScreen> {
  final PageController _controller = PageController();
  bool onLastPage = false;

  Future<void> _finishOnBoarding() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("ACCESS_TOKEN");

    if (!mounted) return;

    if (token != null && token.isNotEmpty) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const CatalogPage()),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          PageView(
            controller: _controller,
            onPageChanged: (index) {
              setState(() {
                onLastPage = (index == 2);
              });
            },
            children: [
              // HALAMAN 1 (Ada Garis & Lingkaran)
              _buildPage(
                lottiePath: 'assets/lottie/welcome.json',
                title: 'Selamat Datang\ndi Ariftama Tekindo',
                subtitle: 'Temukan layanan desain interior, konstruksi, dan instalasi elektrik terbaik di sini.',
                lottieHeight: 400,
                bottomPadding: 130,
                showCircle: true,
                showLine: true, // 🟢 Tampilkan Garis
                lineOffset: const Offset(0, 80), // 🟢 Atur posisi garis (Turun 80px)
              ),

              // HALAMAN 2 (Hanya Lingkaran)
              _buildPage(
                lottiePath: 'assets/lottie/consultation.json',
                title: 'Konsultasi\nMudah',
                subtitle: 'Jadwalkan konsultasi dengan ahli kami secara online maupun offline dengan cepat dan efisien.',
                lottieHeight: 350,
                bottomPadding: 150,
                showCircle: true,
                showLine: false, // Tidak ada garis
              ),

              // HALAMAN 3 (Polos)
              _buildPage(
                lottiePath: 'assets/lottie/order_confirmed.json',
                title: 'Produk Untuk Kebutuhan Rumah',
                subtitle: 'Perabot Estetik dan peralatan kebutuhan rumah ',
                lottieHeight: 300,
                bottomPadding: 200,
                showCircle: false,
                showLine: false,
              ),
            ],
          ),

          // Kontrol Navigasi Bawah
          Positioned(
            bottom: 80,
            left: 24,
            right: 24,
            child: Column(
              children: [
                Container(
                  alignment: const Alignment(0, 0.85),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      TextButton(
                        onPressed: () => _finishOnBoarding(),
                        child: const Text("Lewati", style: TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        )),
                      ),

                      SmoothPageIndicator(
                        controller: _controller,
                        count: 3,
                        effect: const WormEffect(
                          activeDotColor: Colors.white,
                          dotColor: Colors.white24,
                        ),
                      ),

                      onLastPage ?
                      ElevatedButton(
                        onPressed: () => _finishOnBoarding(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF301D02),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text("Mulai", style: TextStyle(fontWeight: FontWeight.bold)),
                      ) :
                      TextButton(
                        onPressed: () {
                          _controller.nextPage(
                            duration: const Duration(milliseconds: 500),
                            curve: Curves.easeIn,
                          );
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Text(
                              "Next",
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            SizedBox(width: 8),
                            Icon(Icons.arrow_forward, color: Colors.white),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 🟢 WIDGET HALAMAN DENGAN PARAMETER DYNAMIC (Line & Circle)
  Widget _buildPage({
    required String lottiePath,
    required String title,
    required String subtitle,
    double lottieHeight = 300,
    double bottomPadding = 140,
    bool showCircle = false,
    bool showLine = false, // Parameter baru
    Offset lineOffset = Offset.zero, // Parameter posisi garis
  }) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            Color(0xFF301D02),
            Color(0xFF7C684C),
            Colors.white,
            Colors.white,
          ],
          stops: [0.0, 0.35, 0.35, 1.0],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 80),

              Text(
                title,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF301D02),
                  height: 1.2,
                ),
                textAlign: TextAlign.left,
              ),

              const SizedBox(height: 16),

              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.black.withOpacity(0.6),
                  height: 1.5,
                ),
                textAlign: TextAlign.left,
              ),

              // Area Animasi Lottie & Dekorasi
              Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: SizedBox(
                    height: lottieHeight,
                    width: double.infinity,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // 1. LAYER GARIS (Paling Belakang)
                        if (showLine)
                          Transform.translate(
                            offset: const Offset(0, 103), // Menggunakan posisi custom
                            child: Container(
                              width: 200, // Lebar garis
                              height: 3,  // Tebal garis
                              decoration: BoxDecoration(
                                color: const Color(0xFF301D02), // Warna Garis
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),

                        // 2. LAYER LINGKARAN (Tengah)
                        if (showCircle)
                          Transform.translate(
                            offset: const Offset(0, -50),
                            child: Container(
                              height: 200,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFDF7E6),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),

                        // 3. LAYER LOTTIE (Paling Depan)
                        Lottie.asset(
                          lottiePath,
                          height: lottieHeight,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) {
                            return const Icon(Icons.error, color: Colors.red, size: 50);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Jarak Bawah Dinamis
              SizedBox(height: bottomPadding),
            ],
          ),
        ),
      ),
    );
  }
}