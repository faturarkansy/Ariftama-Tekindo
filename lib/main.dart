import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'pages/splash_screen.dart'; // 🟢 Import Splash Screen

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Ariftama Tekindo',
      // 🟢 Set Home langsung ke SplashScreen
      // Alur: SplashScreen -> OnBoardingScreen -> (Cek Token) -> CatalogPage / LoginPage
      home: const SplashScreen(),
    );
  }
}