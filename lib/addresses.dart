import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'theme/app_theme.dart';

class AddressesWidget extends StatelessWidget {
  const AddressesWidget({super.key});

  static String routeName = 'Addresses';
  static String routePath = '/Addresses';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('عناويني', style: GoogleFonts.almarai(color: Colors.white)),
        backgroundColor: AppTheme.primaryColor,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: Center(
        child: Text('صفحة عناويني قيد التطوير', style: GoogleFonts.almarai(fontSize: 18)),
      ),
    );
  }
}
