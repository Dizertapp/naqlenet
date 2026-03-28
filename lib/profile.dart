import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'theme/app_theme.dart';
import 'services/app_localizations.dart';

class ProfileWidget extends StatefulWidget {
  const ProfileWidget({super.key});

  static String routeName = 'Profile';
  static String routePath = '/Profile';

  @override
  State<ProfileWidget> createState() => _ProfileWidgetState();
}

class _ProfileWidgetState extends State<ProfileWidget> {
  final User? user = FirebaseAuth.instance.currentUser;
  
  // These should ideally come from translation files or stay as they are if they represent database values
  final List<String> _cities = [
    'الرياض',
    'الدمام',
    'الخبر',
    'جدة',
    'مكة المكرمة',
    'المدينة المنورة'
  ];

  Future<void> _updateField(String fieldName, String label, String currentValue) async {
    final tr = AppLocalizations.of(context)!.translate;
    final controller = TextEditingController(text: currentValue);
    String? selectedCity = _cities.contains(currentValue) ? currentValue : _cities.first;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Text("${tr('edit')} $label", style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 18)),
        content: fieldName == 'city'
            ? DropdownButtonFormField<String>(
                value: selectedCity,
                items: _cities.map((city) => DropdownMenuItem(value: city, child: Text(city))).toList(),
                onChanged: (val) => selectedCity = val,
                decoration: InputDecoration(
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              )
            : TextField(
                controller: controller,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: tr('enter_new').replaceFirst('{label}', label),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                style: GoogleFonts.almarai(),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('cancel'), style: GoogleFonts.almarai(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () async {
              String newValue = fieldName == 'city' ? selectedCity! : controller.text.trim();
              if (newValue.isNotEmpty) {
                await FirebaseFirestore.instance.collection('users').doc(user?.uid).update({
                  fieldName: newValue,
                });
                if (mounted) Navigator.pop(context);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
            child: Text(tr('save'), style: GoogleFonts.almarai(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tr = AppLocalizations.of(context)!.translate;
    return Scaffold(
      backgroundColor: AppTheme.primaryBackground,
      appBar: AppBar(
        title: Text(tr('profile'), style: GoogleFonts.almarai(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: AppTheme.primaryColor,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        elevation: 0,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('users').doc(user?.uid).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return Center(child: Text(tr('user_data_not_found')));
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          String fullName = data['fullName'] ?? tr('new_user');
          String initial = fullName.isNotEmpty ? fullName[0].toUpperCase() : 'U';

          return SingleChildScrollView(
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: AppTheme.primaryColor,
                    borderRadius: BorderRadius.only(bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30)),
                  ),
                  padding: const EdgeInsets.only(bottom: 40),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 50,
                        backgroundColor: AppTheme.accentColor,
                        child: Text(initial, style: GoogleFonts.almarai(fontSize: 40, color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(height: 16),
                      Text(fullName, style: GoogleFonts.almarai(fontSize: 22, color: Colors.white, fontWeight: FontWeight.bold)),
                      Text(data['phoneNumber'] ?? '', style: GoogleFonts.almarai(fontSize: 14, color: Colors.white70)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    children: [
                      _buildInfoCard(
                        icon: Icons.person_outline,
                        label: tr('full_name'),
                        value: fullName,
                        onEdit: () => _updateField('fullName', tr('full_name'), fullName),
                      ),
                      _buildInfoCard(
                        icon: Icons.email_outlined,
                        label: tr('email'),
                        value: (data['email'] == null || data['email'].toString().isEmpty) ? tr('not_added') : data['email'],
                        onEdit: () => _updateField('email', tr('email'), data['email'] ?? ''),
                      ),
                      _buildInfoCard(
                        icon: Icons.location_city_outlined,
                        label: tr('city'),
                        value: data['city'] ?? tr('not_specified'),
                        onEdit: () => _updateField('city', tr('city'), data['city'] ?? ''),
                      ),
                      _buildInfoCard(
                        icon: Icons.map_outlined,
                        label: tr('district'),
                        value: data['district'] ?? tr('not_specified'),
                        onEdit: () => _updateField('district', tr('district'), data['district'] ?? ''),
                      ),
                      const SizedBox(height: 30),
                      ElevatedButton.icon(
                        onPressed: () async {
                          await FirebaseAuth.instance.signOut();
                          if (mounted) context.go('/');
                        },
                        icon: const Icon(Icons.logout, color: Colors.white),
                        label: Text(tr('logout'), style: GoogleFonts.almarai(fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                          minimumSize: const Size(double.infinity, 56),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildInfoCard({required IconData icon, required String label, required String value, required VoidCallback onEdit}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppTheme.primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: AppTheme.primaryColor),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: GoogleFonts.almarai(fontSize: 12, color: AppTheme.secondaryText)),
                const SizedBox(height: 4),
                Text(value, style: GoogleFonts.almarai(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.primaryText)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined, color: AppTheme.accentColor, size: 20),
            onPressed: onEdit,
          ),
        ],
      ),
    );
  }
}
