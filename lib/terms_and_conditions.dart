import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'theme/app_theme.dart';
import 'services/app_localizations.dart';

class TermsAndConditionsWidget extends StatelessWidget {
  const TermsAndConditionsWidget({super.key});

  static String routeName = 'TermsAndConditions';
  static String routePath = '/termsAndConditions';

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
          tr('terms'),
          style: GoogleFonts.almarai(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${tr('last_update')}: 1 August 2024',
              style: GoogleFonts.almarai(fontSize: 12, color: AppTheme.secondaryText),
            ),
            const SizedBox(height: 24),
            _buildSection(
              tr('terms_1_title'),
              tr('terms_1_content'),
            ),
            _buildSection(
              tr('terms_2_title'),
              tr('terms_2_content'),
            ),
            _buildSection(
              tr('terms_3_title'),
              tr('terms_3_content'),
            ),
            _buildSection(
              tr('terms_4_title'),
              tr('terms_4_content'),
            ),
            _buildSection(
              tr('terms_5_title'),
              tr('terms_5_content'),
            ),
             _buildSection(
              tr('terms_6_title'),
              tr('terms_6_content'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, String content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0),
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
              height: 1.7,
            ),
          ),
        ],
      ),
    );
  }
}
