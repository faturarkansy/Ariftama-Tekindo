import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import 'services_page.dart';
import '../api_client.dart';
import '../widgets/custom_navbar.dart';
import '../widgets/custom_header.dart';
import '../widgets/custom_app_notification.dart';
import '../widgets/process_screen.dart';

class DetailServicePage extends StatefulWidget {
  final int serviceId;

  const DetailServicePage({super.key, required this.serviceId});

  @override
  State<DetailServicePage> createState() => _DetailServicePageState();
}

class _DetailServicePageState extends State<DetailServicePage> {
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _timeController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  XFile? _referenceImageOne;
  XFile? _referenceImageTwo;
  String selectedConsultation = "Konsultasi Online";
  String? selectedCategory;
  String? selectedStyle;
  bool isProcessing = false;

  final List<String> consultationOptions = [
    "Konsultasi Online",
    "Kunjungan Langsung ke Rumah Anda",
    "Konsultasi Langsung di CV. Ariftama Tekindo",
  ];

  Map<String, dynamic>? serviceData;
  bool isLoading = true;
  List<dynamic> designCategories = [];
  List<dynamic> designStyles = [];
  bool isLoadingDesigns = true;

  @override
  void initState() {
    super.initState();
    _dateController.text = DateFormat('dd/MM/yyyy').format(DateTime.now());
    final now = TimeOfDay.now();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _timeController.text = now.format(context);
    });
    fetchServiceDetail();
    fetchDesignData();
  }

  Future<void> fetchServiceDetail() async {
    try {
      final response = await ApiClient.dio.get("/services/${widget.serviceId}");
      setState(() {
        serviceData = response.data;
        isLoading = false;
      });
    } on DioException catch (e) {
      debugPrint("Error fetch service detail: ${e.response?.data ?? e.message}");
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> fetchDesignData() async {
    try {
      final categoryRes = await ApiClient.dio.get("/consultations/design-categories");
      final styleRes = await ApiClient.dio.get("/consultations/design-styles");

      setState(() {
        designCategories = categoryRes.data;
        designStyles = styleRes.data;
        isLoadingDesigns = false;
      });
    } on DioException catch (e) {
      debugPrint("Error fetch design data: ${e.response?.data ?? e.message}");
      setState(() {
        isLoadingDesigns = false;
      });
    }
  }

  Future<void> _submitConsultation() async {
    if (isProcessing) return;

    setState(() => isProcessing = true);

    try {
      final formData = FormData.fromMap({
        "serviceId": widget.serviceId,
        "consultationTypeId": consultationOptions.indexOf(selectedConsultation) + 1,
        "consultationDate": DateFormat("yyyy-MM-dd").format(
            DateFormat("dd/MM/yyyy").parse(_dateController.text)),
        "consultationTime": _timeController.text,
        "address": _addressController.text.isNotEmpty ? _addressController.text : null,
        "notes": _notesController.text.isNotEmpty ? _notesController.text : null,
        "designCategoryId": selectedCategory,
        "designStyleId": selectedStyle,
        if (_referenceImageOne != null)
          "referenceImageOne":
          await MultipartFile.fromFile(_referenceImageOne!.path),
        if (_referenceImageTwo != null)
          "referenceImageTwo":
          await MultipartFile.fromFile(_referenceImageTwo!.path),
      });

      final response = await ApiClient.dio.post("/consultations", data: formData);

      if (response.statusCode == 201) {
        _showNotification(
          AppNotificationType.success,
          "Jadwal dibuat",
          "Konsultasi berhasil dijadwalkan.",
        );
        // 🧹 RESET SEMUA FIELD
        _dateController.text = DateFormat('dd/MM/yyyy').format(DateTime.now());
        final now = TimeOfDay.now();
        _timeController.text = now.format(context);
        _addressController.clear();
        _notesController.clear();
        selectedCategory = null;
        selectedStyle = null;
        selectedConsultation = "Konsultasi Online";
        _referenceImageOne = null;
        _referenceImageTwo = null;

        // 🔄 REFRESH UI
        setState(() {});

        // 🔁 TUNGGU NOTIF 1 DETIK LALU PINDAH HALAMAN
        Future.delayed(const Duration(milliseconds: 1200), () {
          if (mounted) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const ServicesPage(),
              ),
            );
          }
        });
      } else {
        _showNotification(
          AppNotificationType.error,
          "Gagal",
          "Server mengembalikan status: ${response.statusCode}.",
        );
      }
    } catch (e) {
      debugPrint("❌ Error: $e");

      _showNotification(
        AppNotificationType.error,
        "Terjadi Kesalahan",
        "Gagal membuat jadwal konsultasi.",
      );
    } finally {
      // ⛔ WAJIB ADA ⛔
      if (mounted) {
        setState(() => isProcessing = false);
      }
    }
  }


  void _showNotification(AppNotificationType type, String title, String message) {
    late OverlayEntry overlay;

    overlay = OverlayEntry(
      builder: (context) => Positioned(
        top: 104,
        left: 0,
        right: 0,
        child: CustomAppNotification(
          type: type,
          title: title,
          message: message,
          onClose: () => overlay.remove(),
        ),
      ),
    );

    Overlay.of(context).insert(overlay);

    // Auto remove after 3 seconds
    Future.delayed(const Duration(seconds: 3)).then((_) {
      if (overlay.mounted) overlay.remove();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(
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
      );
    }

    if (serviceData == null) {
      return const Scaffold(
        body: Center(child: Text("Data jasa tidak ditemukan")),
      );
    }

    final service = serviceData!;
    final name = service['NAME'] ?? 'Detail Jasa';
    final description = service['description'] ?? 'Tidak ada deskripsi';
    final price = double.tryParse(service['price'].toString()) ?? 0;

    // 🧠 Tentukan gambar banner berdasarkan nama jasa
    String bannerImage = 'assets/images/default.png'; // fallback default
    final lowerName = name.toLowerCase();

    if (lowerName.contains('elektrik')) {
      bannerImage = 'assets/images/elektrikal_lg.png';
    } else if (lowerName.contains('interior')) {
      bannerImage = 'assets/images/interior_lg.png';
    } else if (lowerName.contains('konstruksi')) {
      bannerImage = 'assets/images/konstruksi_lg.png';
    }

    return Stack(
      children: [
        Scaffold(
          backgroundColor: const Color(0xFFFFFFFF),
          appBar: const CustomHeader(height: 70),
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 🖼️ Gambar banner dengan teks di dalamnya + border
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.black, // Warna border (bisa diganti sesuai tema)
                      width: 1.5, // Ketebalan border
                    ),
                  ),
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  child: Stack(
                    children: [
                      // Gambar latar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          bannerImage,
                          width: double.infinity,
                          height: 200,
                          fit: BoxFit.cover,
                        ),
                      ),

                      // Overlay gradasi gelap di bawah agar teks terlihat
                      Container(
                        height: 200,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withOpacity(0.7),
                            ],
                          ),
                        ),
                      ),

                      // Teks di dalam gambar
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 16,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(
                                    color: Colors.black54,
                                    offset: Offset(1, 1),
                                    blurRadius: 2,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              description,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                if (lowerName.contains('interior'))
                  const Center(
                    child: Text(
                      "6 Langkah Menuju Interior Impianmu",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),

                // Placeholder langkah (Sekarang dikondisikan)
                if (lowerName.contains('interior'))
                  SizedBox(
                    height: 265,
                    child: _StepSlider(),
                  ),
                if (lowerName.contains('interior'))
                  const SizedBox(height: 24),

                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(right: 24),
                  padding: const EdgeInsets.only(left: 20, top: 12, bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF301D02),
                    borderRadius: const BorderRadius.only(
                      bottomRight: Radius.circular(20),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: const Text(
                    "Buat Rencana Konsultasi Desain",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),

                // 🟢 List kebutuhan & gaya desain
                if (isLoadingDesigns)
                  const Center(child: CircularProgressIndicator())
                else if (lowerName.contains('interior')) ...[
                  const SizedBox(height: 14),
                  // 🔹 Section: Kebutuhan Desain
                  Padding(
                    padding: const EdgeInsets.only(left: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Pilih Kebutuhan Desainmu",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 12),
                        _buildHorizontalList(designCategories, isCategory: true),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 🔹 Section: Gaya Desain
                  Padding(
                    padding: const EdgeInsets.only(left: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Pilih Gaya Desain Interiormu",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 12),
                        _buildHorizontalList(designStyles, isCategory: false),
                      ],
                    ),
                  ),
                ],

                Padding(
                  padding: const EdgeInsets.only(left: 24, right: 24, bottom: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 18),
                      // 🗓️ Tanggal & Jam Konsultasi
                      const Text(
                        "Tanggal dan Jam Konsultasi",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),

                      Row(
                        children: [
                          // 📅 Tanggal
                          Expanded(
                            child: TextField(
                              controller: _dateController,
                              readOnly: true,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 14,
                              ),
                              decoration: InputDecoration(
                                suffixIcon: IconButton(
                                  icon: const Icon(Icons.calendar_today),
                                  onPressed: _pickDate,
                                ),
                                border: const OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(8)),
                                  borderSide: BorderSide(color: Colors.black, width: 1),
                                ),
                                enabledBorder: const OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(8)),
                                  borderSide: BorderSide(color: Colors.black, width: 1),
                                ),
                                focusedBorder: const OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(8)),
                                  borderSide: BorderSide(color: Colors.black, width: 1),
                                ),
                                disabledBorder: const OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(8)),
                                  borderSide: BorderSide(color: Colors.black, width: 1),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),

                          // ⏰ Jam
                          Expanded(
                            child: TextField(
                              controller: _timeController,
                              readOnly: true,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 14,
                              ),
                              decoration: InputDecoration(
                                suffixIcon: IconButton(
                                  icon: const Icon(Icons.access_time),
                                  onPressed: _pickTime,
                                ),
                                border: const OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(8)),
                                  borderSide: BorderSide(color: Colors.black, width: 1),
                                ),
                                enabledBorder: const OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(8)),
                                  borderSide: BorderSide(color: Colors.black, width: 1),
                                ),
                                focusedBorder: const OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(8)),
                                  borderSide: BorderSide(color: Colors.black, width: 1),
                                ),
                                disabledBorder: const OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(8)),
                                  borderSide: BorderSide(color: Colors.black, width: 1),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 14),

                      // 🔽 Jenis Konsultasi
                      const Text(
                        "Jenis Konsultasi",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),

                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.black),
                          borderRadius: BorderRadius.circular(8),
                          color: Colors.white,
                        ),
                        child: ExpansionTile(
                          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          title: Text(
                            selectedConsultation,
                            style: const TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 14,
                              color: Colors.black,
                            ),
                          ),
                          trailing: const Icon(Icons.keyboard_arrow_down, color: Colors.black),
                          children: consultationOptions.map((option) {
                            return InkWell(
                              onTap: () {
                                setState(() {
                                  selectedConsultation = option;
                                });
                              },
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                                decoration: const BoxDecoration(
                                  border: Border(top: BorderSide(color: Colors.black12)),
                                ),
                                child: Text(
                                  option,
                                  style: TextStyle(
                                    color: option == selectedConsultation
                                        ? const Color(0xFF7B5A35)
                                        : Colors.black87,
                                    fontWeight: option == selectedConsultation
                                        ? FontWeight.w500
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),

                      const SizedBox(height: 14),

                      // 🏠 Alamat (hanya jika kunjungan ke rumah)
                      if (selectedConsultation == "Kunjungan Langsung ke Rumah Anda") ...[
                        const Text(
                          "Alamat",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _addressController,
                          decoration: const InputDecoration(
                            hintText: "Masukkan alamat lengkap...",
                            hintStyle: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 14,
                              color: Colors.black54,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.all(Radius.circular(8)),
                              borderSide: BorderSide(color: Colors.black, width: 1),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.all(Radius.circular(8)),
                              borderSide: BorderSide(color: Colors.black, width: 1),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.all(Radius.circular(8)),
                              borderSide: BorderSide(color: Colors.black, width: 1),
                            ),
                            disabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.all(Radius.circular(8)),
                              borderSide: BorderSide(color: Colors.black, width: 1),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // 📝 Catatan Tambahan
                      const Text(
                        "Catatan Tambahan",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _notesController,
                        decoration: const InputDecoration(
                          hintText: "Masukkan catatan tambahan... (Opsional)",
                          hintStyle: TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 14,
                            color: Colors.black54,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(8)),
                            borderSide: BorderSide(color: Colors.black, width: 1),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(8)),
                            borderSide: BorderSide(color: Colors.black, width: 1),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(8)),
                            borderSide: BorderSide(color: Colors.black, width: 1),
                          ),
                          disabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(8)),
                            borderSide: BorderSide(color: Colors.black, width: 1),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // 🖼️ Upload Gambar Referensi
                      const Text(
                        "Gambar Referensi",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),

                      _buildImagePicker("Pilih Gambar", 1),
                      const SizedBox(height: 8),
                      _buildImagePicker("Pilih Gambar", 2),

                      const SizedBox(height: 18),

                      // 🔘 Tombol Submit
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _submitConsultation,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.black,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text("Buat Jadwal Konsultasi"),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: const CustomNavBar(currentIndex: 0),
        ),
        if (isProcessing)
          Positioned.fill(
            child: Container(
              color: Colors.black.withOpacity(0.50), // semi transparan
              child: const Center(
                child: ProcessScreen(), // pastikan widget ini ada
              ),
            ),
          ),
      ],

    );
  }

  Widget _buildHorizontalList(List<dynamic> items, {required bool isCategory}) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: items.map((item) {
          final id = item['id'];              // 🔹 ambil id numerik
          final name = item['name'] ?? '';    // 🔹 ambil nama untuk ditampilkan
          final imageName = name.toString().toLowerCase().replaceAll(' ', '_') + '.png';
          final imagePath = 'assets/images/$imageName';

          // 🔹 ubah logika pengecekan selected
          final isSelected = isCategory
              ? selectedCategory == id.toString()
              : selectedStyle == id.toString();

          return GestureDetector(
            onTap: () {
              setState(() {
                if (isCategory) {
                  selectedCategory = id.toString(); // 🔹 simpan ID
                } else {
                  selectedStyle = id.toString();    // 🔹 simpan ID
                }
              });
            },
            child: Container(
              margin: const EdgeInsets.only(right: 14),
              width: 140,
              height: 150,
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFF301D02) : Colors.white,
                border: Border.all(color: Colors.black, width: 1.5),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 4,
                    offset: const Offset(2, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(14),
                      topRight: Radius.circular(14),
                    ),
                    child: Image.asset(
                      imagePath,
                      height: 100,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          name,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: isSelected ? Colors.white : Colors.black,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildImagePicker(String label, int index) {
    XFile? selectedFile = index == 1 ? _referenceImageOne : _referenceImageTwo;

    return Container(
      height: 54,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.black, width: 1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          // Tombol pilih gambar di sisi kiri
          GestureDetector(
            onTap: () async {
              final ImagePicker picker = ImagePicker();
              final XFile? image =
              await picker.pickImage(source: ImageSource.gallery);
              if (image != null) {
                setState(() {
                  if (index == 1) {
                    _referenceImageOne = image;
                  } else {
                    _referenceImageTwo = image;
                  }
                });
              }
            },
            child: Container(
              height: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: const BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.all(Radius.circular(7)),
              ),
              alignment: Alignment.center,
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),

          // Nama file atau teks default
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                selectedFile != null ? selectedFile.name : "Belum ada gambar (Opsional)",
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: selectedFile != null
                      ? const Color(0xFF4B2E06) // coklat tua seperti contoh
                      : Colors.black54,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked =
    await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (picked != null) {
      setState(() {
        _timeController.text = picked.format(context);
      });
    }
  }


  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _dateController.text = DateFormat('dd/MM/yyyy').format(picked);
      });
    }
  }
}

class _StepSlider extends StatefulWidget {
  const _StepSlider({super.key});

  @override
  State<_StepSlider> createState() => _StepSliderState();
}

class _StepSliderState extends State<_StepSlider> {
  final PageController _controller = PageController();
  int _currentPage = 0;

  final List<Map<String, String>> steps = [
    {
      'image': 'assets/images/step1.png',
    },
    {
      'image': 'assets/images/step2.png',
    },
    {
      'image': 'assets/images/step3.png',
    },
  ];


  void _nextPage() {
    if (_currentPage < steps.length - 1) {
      _controller.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }
  }

  void _prevPage() {
    if (_currentPage > 0) {
      _controller.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        PageView.builder(
          controller: _controller,
          itemCount: steps.length,
          onPageChanged: (index) {
            setState(() => _currentPage = index);
          },
          itemBuilder: (context, index) {
            final step = steps[index];
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  step['image']!,
                  height: 230,
                  fit: BoxFit.contain,
                ),
              ],
            );
          },
        ),

        // Tombol panah kiri
        Positioned(
          left: 30,
          child: IconButton(
            icon: const Icon(Icons.arrow_back_ios, color: Colors.brown),
            onPressed: _prevPage,
          ),
        ),

        // Tombol panah kanan
        Positioned(
          right: 30,
          child: IconButton(
            icon: const Icon(Icons.arrow_forward_ios, color: Colors.brown),
            onPressed: _nextPage,
          ),
        ),

        // Indikator bulat di bawah
        Positioned(
          bottom: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(steps.length, (index) {
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: _currentPage == index ? 10 : 8,
                height: _currentPage == index ? 10 : 8,
                decoration: BoxDecoration(
                  color: _currentPage == index ? Colors.brown : Colors.grey[300],
                  shape: BoxShape.circle,
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}

