import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'theme/app_theme.dart';
import 'theme/app_dialogs.dart';
import 'home_page.dart';
import 'services/notification_service.dart';
import 'services/language_provider.dart';

class SignUpWidget extends StatefulWidget {
  const SignUpWidget({super.key});

  static String routeName = 'SignUp';
  static String routePath = '/signUp';

  @override
  State<SignUpWidget> createState() => _SignUpWidgetState();
}

class _SignUpWidgetState extends State<SignUpWidget> {
  final _formKey = GlobalKey<FormState>();
  
  // Controllers
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _districtController = TextEditingController();
  final _referralController = TextEditingController(); // حقل رمز الإحالة الذي أدخله المستخدم
  
  String? _selectedCity;
  bool _isTermsAccepted = false;
  bool _isLoading = false;

  final List<String> _cities = [
    'الرياض',
    'الدمام',
    'الخبر',
    'جدة',
    'مكة المكرمة',
    'المدينة المنورة'
  ];

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && user.phoneNumber != null) {
      _phoneController.text = user.phoneNumber!;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _districtController.dispose();
    _referralController.dispose();
    super.dispose();
  }

  Future<void> _completeRegistration() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_isTermsAccepted) {
      AppDialogs.showResult(
        context,
        message: 'يجب الموافقة على الشروط والأحكام للمتابعة',
        isError: true,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        String? referredByCode = _referralController.text.trim().toUpperCase();
        if (referredByCode.isEmpty) referredByCode = null;

        // التحقق من صحة كود الإحالة إذا تم إدخاله
        if (referredByCode != null) {
          final refDoc = await FirebaseFirestore.instance
              .collection('users')
              .where('referralCode', isEqualTo: referredByCode)
              .limit(1)
              .get();
          
          if (refDoc.docs.isEmpty) {
            if (mounted) {
              setState(() => _isLoading = false);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('رمز الإحالة غير صحيح، يمكنك تركه فارغاً'), backgroundColor: Colors.orange),
              );
              return;
            }
          }
        }

        // توليد كود إحالة فريد للمستخدم الجديد
        String myReferralCode = _generateReferralCode(_nameController.text.trim());

        // جلب اللغة الحالية من الـ Provider
        final currentLang = Provider.of<LanguageProvider>(context, listen: false).appLocale.languageCode;

        // حفظ بيانات المستخدم
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'uid': user.uid,
          'fullName': _nameController.text.trim(),
          'phoneNumber': _phoneController.text.trim(),
          'email': _emailController.text.trim(),
          'city': _selectedCity,
          'district': _districtController.text.trim(),
          'referredBy': referredByCode, 
          'referralCode': myReferralCode, // كود الإحالة الخاص بالمستخدم الجديد
          'appLanguage': currentLang,     // لغة التطبيق الحالية
          'hasCompletedFirstOrder': false,
          'createdAt': FieldValue.serverTimestamp(),
          'userType': 'customer',
          'walletBalance': 0.0,
        });

        // تحديث توكن الإشعارات فور التسجيل
        await NotificationService.updateTokenInFirestore();

        if (mounted) {
          setState(() => _isLoading = false);
          AppDialogs.showResult(
            context,
            message: 'تم تسجيل بياناتك بنجاح، مرحباً بك في نقلي',
            isError: false,
            onConfirm: () => context.go(HomePageWidget.routePath),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        AppDialogs.showResult(
          context,
          message: 'حدث خطأ أثناء حفظ البيانات: ${e.toString()}',
          isError: true,
        );
      }
    }
  }

  String _generateReferralCode(String name) {
    String prefix = name.length >= 3 ? name.substring(0, 3).toUpperCase() : name.toUpperCase();
    // إزالة المسافات إذا وجدت في البادئة
    prefix = prefix.replaceAll(' ', 'N');
    String suffix = (DateTime.now().millisecondsSinceEpoch % 10000).toString().padLeft(4, '0');
    return '$prefix$suffix';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryColor,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/loginOTP');
            }
          },
        ),
        title: Text(
          'استكمال التسجيل',
          style: GoogleFonts.almarai(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ادخل بياناتك',
                          style: GoogleFonts.almarai(fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'الرجاء ادخال المعلومات التالية لاستكمال عملية التسجيل',
                          style: GoogleFonts.almarai(fontSize: 13, color: AppTheme.secondaryText),
                        ),
                        const SizedBox(height: 24),
                        
                        _buildTextField(
                          label: 'الاسم كامل',
                          controller: _nameController,
                          hint: 'مثال: عبدالله محمد ',
                          icon: Icons.person_outline,
                        ),
                        const SizedBox(height: 16),
                        
                        _buildTextField(
                          label: 'رقم الجوال',
                          controller: _phoneController,
                          hint: '',
                          enabled: false,
                          icon: Icons.phone_android_outlined,
                        ),
                        const SizedBox(height: 16),
                        
                        _buildTextField(
                          label: 'رمز الإحالة (اختياري)',
                          controller: _referralController,
                          hint: 'أدخل الرمز للحصول على 50 ريال بعد أول طلب',
                          icon: Icons.card_giftcard,
                          required: false,
                        ),
                        const SizedBox(height: 16),

                        _buildTextField(
                          label: 'البريد الالكتروني (اختياري)',
                          controller: _emailController,
                          hint: 'example@mail.com',
                          keyboardType: TextInputType.emailAddress,
                          required: false,
                          icon: Icons.email_outlined,
                        ),
                        const SizedBox(height: 16),

                        Text('المدينة', style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          value: _selectedCity,
                          decoration: _inputDecoration(hint: 'اختر المدينة ..', icon: Icons.location_city),
                          items: _cities.map((city) => DropdownMenuItem(value: city, child: Text(city))).toList(),
                          onChanged: (val) => setState(() => _selectedCity = val),
                          validator: (value) => value == null ? 'يرجى اختيار المدينة' : null,
                        ),
                        const SizedBox(height: 16),

                        _buildTextField(
                          label: 'المنطقة / الحي',
                          controller: _districtController,
                          hint: 'اسم الحي السكني',
                          icon: Icons.map_outlined,
                        ),
                        const SizedBox(height: 16),

                        Row(
                          children: [
                            Checkbox(
                              value: _isTermsAccepted,
                              activeColor: AppTheme.primaryColor,
                              onChanged: (val) => setState(() => _isTermsAccepted = val ?? false),
                            ),
                            Text('الموافقة على ', style: GoogleFonts.almarai(fontSize: 13)),
                            Text(
                              'الشروط والأحكام',
                              style: GoogleFonts.almarai(fontSize: 13, color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),

                        ElevatedButton(
                          onPressed: _isLoading ? null : _completeRegistration,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                            minimumSize: const Size(double.infinity, 56),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: _isLoading 
                            ? const SizedBox(
                                height: 20, width: 20, 
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : Text(
                                'إتمام التسجيل',
                                style: GoogleFonts.almarai(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                        ),
                      ],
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

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required String hint,
    IconData? icon,
    bool obscureText = false,
    TextInputType? keyboardType,
    Widget? suffixIcon,
    bool enabled = true,
    bool required = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 14)),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          enabled: enabled,
          decoration: _inputDecoration(hint: hint, icon: icon, suffixIcon: suffixIcon),
          validator: (value) {
            if (required && (value == null || value.isEmpty)) return 'هذا الحقل مطلوب';
            return null;
          },
        ),
      ],
    );
  }

  InputDecoration _inputDecoration({required String hint, IconData? icon, Widget? suffixIcon}) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: icon != null ? Icon(icon, color: AppTheme.primaryColor, size: 20) : null,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFFF9F9F9),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
      disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppTheme.primaryColor, width: 2)),
    );
  }
}
