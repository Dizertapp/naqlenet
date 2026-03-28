import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'theme/app_theme.dart';
import 'services/app_localizations.dart';

class PaymentRefundPolicyWidget extends StatelessWidget {
  const PaymentRefundPolicyWidget({super.key});

  static String routeName = 'PaymentRefundPolicy';
  static String routePath = '/paymentRefundPolicy';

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
          tr('payment_policy'),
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
              tr('payment_1_title'),
              tr('payment_1_content'),
            ),
            _buildSection(
              tr('payment_2_title'),
              tr('payment_2_content'),
            ),
            _buildSection(
              tr('payment_3_title'),
              tr('payment_3_content'),
            ),
            _buildSection(
              tr('payment_4_title'),
              tr('payment_4_content'),
            ),
            _buildSection(
              tr('payment_5_title'),
              tr('payment_5_content'),
            ),
            const SizedBox(height: 40),
            Center(
              child: Text(
                tr('payment_footer'),
                textAlign: TextAlign.center,
                style: GoogleFonts.almarai(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, String content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24.0),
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
