import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme/app_theme.dart';
import 'home_page.dart';

class OnboardingWidget extends StatefulWidget {
  const OnboardingWidget({super.key});

  static String routeName = 'Onboarding';
  static String routePath = '/onboarding';

  @override
  State<OnboardingWidget> createState() => _OnboardingWidgetState();
}

class _OnboardingWidgetState extends State<OnboardingWidget> {
  final PageController _controller = PageController();
  int _currentPage = 0;
  bool _isNavigating = false;

  Future<void> _completeOnboarding() async {
    if (_isNavigating) return;
    setState(() => _isNavigating = true);
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('seen_onboarding', true);
    if (mounted) {
      context.go(HomePageWidget.routePath);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.white,
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('onboarding').orderBy('order').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          
          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return _buildEmptyState();
          }

          return Stack(
            children: [
              // -- الطبقة 1: صور الخلفية المتحركة --
              Positioned.fill(
                bottom: size.height * 0.4, // ترك مساحة للكارت في الأسفل
                child: PageView.builder(
                  controller: _controller,
                  itemCount: docs.length,
                  onPageChanged: (int page) => setState(() => _currentPage = page),
                  itemBuilder: (context, index) {
                    final data = docs[index].data() as Map<String, dynamic>;
                    return Image.network(
                      data['imageUrl'] ?? '',
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: AppTheme.primaryBackground,
                        child: const Icon(Icons.image, size: 100, color: Colors.grey),
                      ),
                    );
                  },
                ),
              ),

              // -- الطبقة 2: الحاوية البيضاء الثابتة (الكارت السفلي) --
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  height: size.height * 0.45,
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(40),
                      topRight: Radius.circular(40),
                    ),
                    boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10)],
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 30),
                  child: Column(
                    children: [
                      const SizedBox(height: 50),
                      // العنوان (يتحدث بناءً على الصفحة الحالية)
                      Text(
                        docs[_currentPage]['title'] ?? '',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.almarai(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      const SizedBox(height: 15),
                      // الوصف
                      Text(
                        docs[_currentPage]['description'] ?? '',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.almarai(
                          fontSize: 16,
                          color: AppTheme.secondaryText,
                          height: 1.5,
                        ),
                      ),
                      const Spacer(),
                      // شريط التحكم السفلي (المؤشرات والأزرار)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // نقاط التتبع (يدوية بدلاً من مكتبة خارجية لضمان العمل)
                          Row(
                            children: List.generate(docs.length, (index) => Container(
                              width: _currentPage == index ? 24 : 8,
                              height: 8,
                              margin: const EdgeInsets.only(left: 6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                color: _currentPage == index ? AppTheme.accentColor : AppTheme.alternate,
                              ),
                            )),
                          ),
                          
                          // الزر (سهم أو ابدأ الآن)
                          _currentPage == docs.length - 1
                              ? ElevatedButton(
                                  onPressed: _completeOnboarding,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.accentColor,
                                    padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                                  ),
                                  child: Text('إبدأ الآن', style: GoogleFonts.almarai(color: Colors.white, fontWeight: FontWeight.bold)),
                                )
                              : GestureDetector(
                                  onTap: () {
                                    _controller.nextPage(
                                      duration: const Duration(milliseconds: 400),
                                      curve: Curves.easeInOut,
                                    );
                                  },
                                  child: Container(
                                    width: 60,
                                    height: 60,
                                    decoration: BoxDecoration(
                                      color: AppTheme.primaryColor,
                                      shape: BoxShape.circle,
                                      boxShadow: [BoxShadow(color: AppTheme.primaryColor.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))],
                                    ),
                                    child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 30),
                                  ),
                                ),
                        ],
                      ),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.local_shipping_rounded, size: 80, color: AppTheme.primaryColor.withOpacity(0.5)),
          const SizedBox(height: 20),
          Text("أهلاً بك في نقلي", style: GoogleFonts.almarai(fontSize: 22, fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
          const SizedBox(height: 40),
          ElevatedButton(
            onPressed: _completeOnboarding,
            child: const Text("تخطى للرئيسية"),
          )
        ],
      ),
    );
  }
}
