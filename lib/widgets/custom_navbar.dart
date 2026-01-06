import 'package:flutter/material.dart';
import '../pages/katalog_page.dart';
import '../pages/cart_page.dart';
import '../pages/order_page.dart';
import '../pages/services_page.dart';
import '../pages/chat_guarantee_page.dart';

class CustomNavBar extends StatelessWidget {
  final int currentIndex;
  const CustomNavBar({super.key, required this.currentIndex});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF2F2F2), // background abu-abu muda
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(16),   // sudut kiri atas rounded
          topRight: Radius.circular(16),  // sudut kanan atas rounded
        ),
        border: const Border(
          top: BorderSide(
            color: Colors.black26, // warna border
            width: 1.5,            // ketebalan border
          ),
          left: BorderSide(
            color: Colors.black26, // warna border
            width: 1.5,            // ketebalan border
          ),
          right: BorderSide(
            color: Colors.black26, // warna border
            width: 1.5,            // ketebalan border
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(5, (index) {
          // daftar icon
          final icons = [
            Icons.home,
            Icons.shopping_cart,
            Icons.receipt_long,
            Icons.assignment_ind,
            Icons.chat_bubble_outline,
          ];

          final bool isActive = index == currentIndex;

          return GestureDetector(
            onTap: () {
              // 🔹 Jika tombol yang diklik adalah index aktif
              if (index == currentIndex) {
                // Tapi tetap arahkan ke halaman induk utama masing-masing menu
                Widget page;
                switch (index) {
                  case 0:
                    page = const CatalogPage();
                    break;
                  case 1:
                    page = const CartPage();
                    break;
                  case 2:
                    page = const OrderPage();
                    break;
                  case 3:
                    page = const ServicesPage();
                    break;
                  case 4:
                    page = const ChatGuaranteePage();
                    break;
                  default:
                    page = const CatalogPage();
                }

                // Gunakan pushAndRemoveUntil agar semua halaman turunan dibersihkan
                Navigator.pushAndRemoveUntil(
                  context,
                  PageRouteBuilder(
                    pageBuilder: (_, __, ___) => page,
                    transitionDuration: Duration.zero,
                    reverseTransitionDuration: Duration.zero,
                  ),
                      (route) => false,
                );

                return;
              }

              // 🔹 Jika tombol berbeda (bukan index aktif)
              Widget page;
              switch (index) {
                case 0:
                  page = const CatalogPage();
                  break;
                case 1:
                  page = const CartPage();
                  break;
                case 2:
                  page = const OrderPage();
                  break;
                case 3:
                  page = const ServicesPage();
                  break;
                case 4:
                  page = const ChatGuaranteePage();
                  break;
                default:
                  page = const CatalogPage();
              }

              // 🔹 Ganti halaman dengan pushReplacement
              Navigator.pushReplacement(
                context,
                PageRouteBuilder(
                  pageBuilder: (_, __, ___) => page,
                  transitionDuration: Duration.zero, // tanpa animasi
                  reverseTransitionDuration: Duration.zero, // tanpa animasi saat kembali
                ),
              );

            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: EdgeInsets.only(bottom: isActive ? 4 : 0), // naik sedikit kalau aktif
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: isActive ? Colors.brown[900] : Colors.grey,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    icons[index],
                    color: Colors.white,
                  ),
                ),
                if (isActive)
                  Container(
                    width: 28,
                    height: 6,
                    decoration: BoxDecoration(
                      color: Colors.brown[900],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
