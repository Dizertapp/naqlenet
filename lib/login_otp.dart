import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'theme/app_theme.dart';
import 'otp.dart';

class LoginOTPWidget extends StatefulWidget {
  const LoginOTPWidget({super.key});

  static String routeName = 'LoginOTP';
  static String routePath = '/loginOTP';

  @override
  State<LoginOTPWidget> createState() => _LoginOTPWidgetState();
}

class _LoginOTPWidgetState extends State<LoginOTPWidget> {
  final _phoneController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    String phoneNumber = _phoneController.text.trim();
    if (!phoneNumber.startsWith('+')) {
      if (phoneNumber.startsWith('0')) {
        phoneNumber = '+966${phoneNumber.substring(1)}';
      } else {
        phoneNumber = '+966$phoneNumber';
      }
    }
    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        verificationCompleted: (PhoneAuthCredential credential) async {
          await FirebaseAuth.instance.signInWithCredential(credential);
          if (mounted) context.go('/HomePage');
        },
        verificationFailed: (FirebaseAuthException e) {
          if (mounted) {
            setState(() => _isLoading = false);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('فشل التحقق: ${e.message}')));
          }
        },
        codeSent: (String verificationId, int? resendToken) {
          if (mounted) {
            setState(() => _isLoading = false);
            context.push(OtpWidget.routePath, extra: {'verificationId': verificationId, 'phoneNumber': phoneNumber});
          }
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          if (mounted) setState(() => _isLoading = false);
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('حدث خطأ: ${e.toString()}')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: const Color(0xFF1A237E),
        body: SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                children: [
                  const SizedBox(height: 40),
                  Image.asset('assets/images/__3.png', height: 140, fit: BoxFit.contain),
                  const SizedBox(height: 10), // مسافة أقل بين اللوجو والنص
                  Text('مرحباً بك في نقلي', style: GoogleFonts.almarai(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white)),
                  const SizedBox(height: 4),
                  Text('سجل دخولك إلى الحساب لتتمكن من الطلب', style: GoogleFonts.almarai(fontSize: 16, color: Colors.white.withOpacity(0.8))),
                  const SizedBox(height: 35),
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          textAlign: TextAlign.start,
                          style: GoogleFonts.almarai(fontSize: 18, color: Colors.black),
                          decoration: InputDecoration(
                            hintText: '05xxxxxxxx',
                            hintStyle: GoogleFonts.almarai(color: Colors.grey.shade400, fontSize: 18),
                            suffixIcon: const Icon(Icons.phone_android, color: Color(0xFFEE8B60)),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                            contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
                          ),
                          validator: (value) => (value == null || value.isEmpty) ? 'يرجى إدخال رقم الجوال' : null,
                        ),
                        const SizedBox(height: 8),
                        Text('قم بإدخال رقم جوالك', style: GoogleFonts.almarai(fontSize: 13, color: Colors.white.withOpacity(0.7))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _sendCode,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEE8B60),
                      minimumSize: const Size(double.infinity, 56),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      elevation: 0,
                    ),
                    child: _isLoading
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : Text('إرسال رمز التحقق', style: GoogleFonts.almarai(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 30),
                  Text('بالتسجيل فأنت توافق على الشروط والأحكام', textAlign: TextAlign.center, style: GoogleFonts.almarai(fontSize: 13, color: Colors.white.withOpacity(0.6))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
