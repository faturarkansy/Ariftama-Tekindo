import 'package:flutter/material.dart';
import '../pages/profile_page.dart';
import '../pages/notification_page.dart';

class CustomHeader extends StatelessWidget implements PreferredSizeWidget {
  final double height; // 🔹 tinggi bisa dikustomisasi

  const CustomHeader({super.key, this.height = kToolbarHeight}); // default = 56

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: height, // 🔹 atur tinggi AppBar
      elevation: 0,
      surfaceTintColor: Colors.white,
      backgroundColor: Colors.white,
      automaticallyImplyLeading: false,
      title: Row(
        children: [
          const SizedBox(width: 8),
          Image.asset(
            "assets/images/logo.png",
            width: 40,
            height: 40,
          ),
          const SizedBox(width: 8),
          const Text(
            "ARIFTAMA TEKINDO",
            style: TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.normal,
              fontSize: 14,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
      actions:  [
        IconButton(
          icon: const Icon(Icons.notifications_none, color: Colors.black, size: 33),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const NotificationPage(),
              ),
            ).then((_) {
              // Opsional: Jika Anda nanti menerapkan badge counter di sini,
              // Anda bisa memanggil fungsi refresh badge saat kembali dari halaman notifikasi.
            });
          },
        ),
        SizedBox(width: 12),
        IconButton(
          icon: const Icon(Icons.account_circle_outlined, color: Colors.black, size: 33),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const ProfilePage()),
            );
          },
        ),
        SizedBox(width: 12),
      ],
    );
  }

  @override
  Size get preferredSize => Size.fromHeight(height); // 🔹 sesuaikan dengan parameter
}
