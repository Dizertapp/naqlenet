import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';
import 'theme/app_theme.dart';

class ReferralProgramWidget extends StatefulWidget {
  const ReferralProgramWidget({super.key});

  static String routeName = 'ReferralProgram';
  static String routePath = '/referralProgram';

  @override
  State<ReferralProgramWidget> createState() => _ReferralProgramWidgetState();
}

class _ReferralProgramWidgetState extends State<ReferralProgramWidget> {
  final user = FirebaseAuth.instance.currentUser;
  String _referralCode = '';
  bool _isLoading = true;
  int _totalReferrals = 0;
  int _successfulReferrals = 0;

  @override
  void initState() {
    super.initState();
    _loadReferralData();
  }

  Future<void> _loadReferralData() async {
    if (user == null) return;
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(user!.uid).get();
      if (doc.exists) {
        String code = doc.data()?['referralCode'] ?? user!.uid.substring(0, 8).toUpperCase();
        
        // جلب إحصائيات الإحالة
        final referralsQuery = await FirebaseFirestore.instance
            .collection('users')
            .where('referredBy', isEqualTo: code)
            .get();
        
        int successful = 0;
        for (var doc in referralsQuery.docs) {
          if (doc.data()['hasCompletedFirstOrder'] == true) {
            successful++;
          }
        }

        if (mounted) {
          setState(() {
            _referralCode = code;
            _totalReferrals = referralsQuery.docs.length;
            _successfulReferrals = successful;
            _isLoading = false;
          });
        }

        if (doc.data()?['referralCode'] == null) {
          await FirebaseFirestore.instance.collection('users').doc(user!.uid).update({
            'referralCode': _referralCode,
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading referral data: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _copyToClipboard() {
    Clipboard.setData(ClipboardData(text: _referralCode));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ كود الإحالة بنجاح'), backgroundColor: Colors.green),
    );
  }

  void _shareReferral() {
    final String message = 
        'استخدم كود الإحالة الخاص بي ($_referralCode) في تطبيق ناقلي واحصل على مكافأة رصيد في محفظتك فور إتمام أول طلب نقل لك! \nحمّل التطبيق الآن وابدأ النقل بكل سهولة.';
    Share.share(message);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7F9),
        appBar: AppBar(
          backgroundColor: AppTheme.primaryColor,
          title: Text('نظام الإحالة والربح', style: GoogleFonts.almarai(fontWeight: FontWeight.bold, color: Colors.white)),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: _isLoading 
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  _buildHeaderCard(),
                  const SizedBox(height: 20),
                  _buildStatsRow(),
                  const SizedBox(height: 30),
                  _buildHowItWorks(),
                  const SizedBox(height: 30),
                  _buildReferralCodeSection(),
                  const SizedBox(height: 40),
                  _buildActionButtons(),
                ],
              ),
            ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primaryColor, const Color(0xFF3949AB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [BoxShadow(color: AppTheme.primaryColor.withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 8))],
      ),
      child: Column(
        children: [
          const Icon(Icons.card_giftcard, size: 60, color: Colors.orange),
          const SizedBox(height: 16),
          Text(
            'اربح 50 ريال رصيد مجاني!',
            style: GoogleFonts.almarai(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'شارك التطبيق مع أصدقائك واحصل على مكافآت رصيد في المحفظة',
            textAlign: TextAlign.center,
            style: GoogleFonts.almarai(color: Colors.white.withOpacity(0.8), fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow() {
    return Row(
      children: [
        _buildStatCard('إجمالي الإحالات', '$_totalReferrals', Icons.people_outline, Colors.blue),
        const SizedBox(width: 16),
        _buildStatCard('إحالات ناجحة', '$_successfulReferrals', Icons.check_circle_outline, Colors.green),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 8),
            Text(value, style: GoogleFonts.almarai(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.primaryText)),
            Text(label, style: GoogleFonts.almarai(fontSize: 11, color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  Widget _buildHowItWorks() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('شروط وخطوات الحصول على المكافأة:', style: GoogleFonts.almarai(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
        const SizedBox(height: 16),
        _buildStepItem(1, 'شارك كود الإحالة الخاص بك مع صديق لم يسبق له التسجيل في ناقلي.'),
        _buildStepItem(2, 'يجب على صديقك إدخال الكود في حقل "رمز الإحالة" أثناء صفحة التسجيل.'),
        _buildStepItem(3, 'بمجرد أن يكمل صديقك أول طلب نقل بنجاح، سيتم إيداع 50 ريال تلقائياً في محفظتك أنت أيضاً مكافأة لك!'),
      ],
    );
  }

  Widget _buildStepItem(int step, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 10,
            backgroundColor: Colors.orange,
            child: Text(step.toString(), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: GoogleFonts.almarai(fontSize: 13, color: Colors.black87, height: 1.4))),
        ],
      ),
    );
  }

  Widget _buildReferralCodeSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.orange.withOpacity(0.3), width: 1.5),
      ),
      child: Column(
        children: [
          Text('كود الإحالة الخاص بك', style: GoogleFonts.almarai(fontSize: 14, color: Colors.grey)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Text(
              _referralCode,
              style: GoogleFonts.almarai(fontSize: 28, fontWeight: FontWeight.bold, color: AppTheme.primaryColor, letterSpacing: 2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return Column(
      children: [
        ElevatedButton.icon(
          onPressed: _copyToClipboard,
          icon: const Icon(Icons.copy_rounded, color: Colors.white),
          label: Text('نسخ الكود', style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white)),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orange,
            minimumSize: const Size(double.infinity, 56),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _shareReferral,
          icon: const Icon(Icons.share_rounded, color: Color(0xFF1A237E)),
          label: Text('مشاركة مع الأصدقاء', style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 16, color: const Color(0xFF1A237E))),
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: Color(0xFF1A237E), width: 1.5),
            minimumSize: const Size(double.infinity, 56),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          ),
        ),
      ],
    );
  }
}
