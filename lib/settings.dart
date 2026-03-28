import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'theme/app_theme.dart';
import 'profile.dart';
import 'about_us.dart';
import 'terms_and_conditions.dart';
import 'privacy_policy.dart';
import 'services/language_provider.dart';
import 'services/app_localizations.dart';

class SettingsWidget extends StatefulWidget {
  const SettingsWidget({super.key});

  static String routeName = 'Settings';
  static String routePath = '/settings';

  @override
  State<SettingsWidget> createState() => _SettingsWidgetState();
}

class _SettingsWidgetState extends State<SettingsWidget> {
  final User? user = FirebaseAuth.instance.currentUser;

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);
    final locale = lp.appLocale;
    final localization = AppLocalizations.of(context);

    String translate(String key) => localization?.translate(key) ?? key;

    return Scaffold(
      backgroundColor: AppTheme.primaryBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryColor,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
          onPressed: () => context.pop(),
        ),
        title: Text(
          translate('settings'),
          style: GoogleFonts.almarai(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),
            _buildSectionTitle(translate('profile')),
            _buildSettingsItem(
              icon: Icons.person_outline,
              title: translate('profile'),
              onTap: () => context.push(ProfileWidget.routePath),
            ),
            
            const SizedBox(height: 20),
            _buildSectionTitle(translate('app_name')),
            _buildSettingsItem(
              icon: Icons.language_outlined,
              title: translate('language'),
              subtitle: locale.languageCode == 'ar' ? 'العربية' : 'English',
              onTap: () => _showLanguageBottomSheet(context, lp),
            ),

            const SizedBox(height: 20),
            _buildSectionTitle(translate('legal_info')),
            _buildSettingsItem(
              icon: Icons.info_outline,
              title: translate('about_us'),
              onTap: () => context.push(AboutUsWidget.routePath),
            ),
            _buildSettingsItem(
              icon: Icons.description_outlined,
              title: translate('terms'),
              onTap: () => context.push(TermsAndConditionsWidget.routePath),
            ),
            _buildSettingsItem(
              icon: Icons.privacy_tip_outlined,
              title: translate('privacy'),
              onTap: () => context.push(PrivacyPolicyWidget.routePath),
            ),

            const SizedBox(height: 20),
            _buildSectionTitle(translate('actions')),
            _buildSettingsItem(
              icon: Icons.delete_outline,
              title: translate('delete_account'),
              textColor: Colors.red,
              onTap: () => _showDeleteAccountDialog(),
            ),
            _buildSettingsItem(
              icon: Icons.logout,
              title: translate('logout'),
              textColor: Colors.red,
              onTap: () async {
                await FirebaseAuth.instance.signOut();
                if (mounted) context.go('/');
              },
            ),
            const SizedBox(height: 40),
            Center(
              child: Text(
                '${translate('version')} 1.0.0',
                style: GoogleFonts.almarai(fontSize: 12, color: AppTheme.secondaryText),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  void _showLanguageBottomSheet(BuildContext context, LanguageProvider lp) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'اختر اللغة / Choose Language',
                style: GoogleFonts.almarai(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              ListTile(
                leading: const Icon(Icons.language, color: AppTheme.primaryColor),
                title: Text('العربية', style: GoogleFonts.almarai()),
                onTap: () {
                  lp.changeLanguage(const Locale('ar'));
                  Navigator.pop(context);
                },
                trailing: lp.appLocale.languageCode == 'ar' 
                  ? const Icon(Icons.check_circle, color: Colors.green) 
                  : null,
              ),
              ListTile(
                leading: const Icon(Icons.language, color: AppTheme.primaryColor),
                title: Text('English', style: GoogleFonts.almarai()),
                onTap: () {
                  lp.changeLanguage(const Locale('en'));
                  Navigator.pop(context);
                },
                trailing: lp.appLocale.languageCode == 'en' 
                  ? const Icon(Icons.check_circle, color: Colors.green) 
                  : null,
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      child: Text(
        title,
        style: GoogleFonts.almarai(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: AppTheme.primaryColor,
        ),
      ),
    );
  }

  Widget _buildSettingsItem({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
    Color? textColor,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 5, offset: const Offset(0, 2)),
        ],
      ),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withOpacity(0.05),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: textColor ?? AppTheme.primaryColor, size: 22),
        ),
        title: Text(
          title,
          style: GoogleFonts.almarai(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: textColor ?? AppTheme.primaryText,
          ),
        ),
        subtitle: subtitle != null ? Text(subtitle, style: GoogleFonts.almarai(fontSize: 12)) : null,
        trailing: trailing ?? const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
      ),
    );
  }

  void _showDeleteAccountDialog() {
    final tr = AppLocalizations.of(context)!.translate;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('delete_account'), style: GoogleFonts.almarai(fontWeight: FontWeight.bold)),
        content: Text(
          tr('delete_confirm_msg'),
          style: GoogleFonts.almarai(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('cancel'), style: GoogleFonts.almarai(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(tr('delete_request_sent'))),
              );
            },
            child: Text(tr('confirm_delete'), style: GoogleFonts.almarai(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
