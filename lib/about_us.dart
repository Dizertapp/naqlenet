import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'theme/app_theme.dart';
import 'services/app_localizations.dart';

class AboutUsWidget extends StatelessWidget {
  const AboutUsWidget({super.key});

  static String routeName = 'AboutUs';
  static String routePath = '/aboutUs';

  @override
  Widget build(BuildContext context) {
    final tr = AppLocalizations.of(context)!.translate;
    
    return Scaffold(
      backgroundColor: AppTheme.primaryBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryColor,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
          onPressed: () => context.pop(),
        ),
        title: Text(
          tr('about_us'),
          style: GoogleFonts.almarai(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/images/__1.png',
                  width: 120,
                  height: 120,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => const Icon(Icons.local_shipping_rounded, size: 80, color: AppTheme.primaryColor),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              tr('app_name'),
              style: GoogleFonts.almarai(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 40),
            _buildSection(
              tr('company_info'),
              tr('company_info_content'),
            ),
            const SizedBox(height: 24),
            _buildSection(
              tr('vision'),
              tr('vision_content'),
            ),
            const SizedBox(height: 24),
            _buildSection(
              tr('mission'),
              tr('mission_content'),
            ),
            const SizedBox(height: 24),
            _buildSection(
              tr('why_naqle'),
              tr('why_naqle_content'),
            ),
            const SizedBox(height: 40),
            Text(
              tr('thanks'),
              style: GoogleFonts.almarai(
                fontSize: 14,
                color: AppTheme.secondaryText,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, String content) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.almarai(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.primaryColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            content,
            style: GoogleFonts.almarai(
              fontSize: 14,
              color: AppTheme.primaryText,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}
