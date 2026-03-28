import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart' as intl;
import 'package:provider/provider.dart';
import 'services/app_localizations.dart';
import 'services/language_provider.dart';
import 'theme/app_theme.dart';

class WalletWidget extends StatefulWidget {
  const WalletWidget({super.key});

  static String routeName = 'Wallet';
  static String routePath = '/wallet';

  @override
  State<WalletWidget> createState() => _WalletWidgetState();
}

class _WalletWidgetState extends State<WalletWidget> {
  final user = FirebaseAuth.instance.currentUser;

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);
    final isArabic = lp.appLocale.languageCode == 'ar';
    final tr = AppLocalizations.of(context)!.translate;

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7F9),
        appBar: AppBar(
          backgroundColor: AppTheme.primaryColor,
          elevation: 0,
          title: Text(
            tr('wallet'),
            style: GoogleFonts.almarai(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
          ),
          centerTitle: true,
          leading: IconButton(
            icon: Icon(isArabic ? Icons.arrow_back : Icons.arrow_back_ios, color: Colors.white),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('users').doc(user?.uid).snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final userData = snapshot.data?.data() as Map<String, dynamic>?;
            final double balance = (userData?['walletBalance'] ?? 0).toDouble();

            return Column(
              children: [
                _buildBalanceCard(balance, tr),
                Expanded(
                  child: _buildTransactionsList(tr, isArabic),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildBalanceCard(double balance, Function(String) tr) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primaryColor, AppTheme.tertiaryColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            tr('current_balance'),
            style: GoogleFonts.almarai(color: Colors.white.withOpacity(0.8), fontSize: 14),
          ),
          const SizedBox(height: 8),
          Text(
            '${balance.toStringAsFixed(2)} ${tr('currency')}',
            style: GoogleFonts.almarai(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => _showTopUpDialog(tr),
            icon: Icon(Icons.add_circle_outline, color: AppTheme.primaryColor),
            label: Text(
              tr('top_up'),
              style: GoogleFonts.almarai(color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionsList(Function(String) tr, bool isArabic) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Text(
            tr('last_transactions'),
            style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 16, color: AppTheme.primaryColor),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('wallet_transactions')
                .where('userId', isEqualTo: user?.uid)
                .orderBy('timestamp', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(child: Text('Error: ${snapshot.error}'));
              }

              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.history, size: 64, color: Colors.grey.shade300),
                      const SizedBox(height: 16),
                      Text(
                        tr('no_transactions'),
                        style: GoogleFonts.almarai(color: Colors.grey),
                      ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: snapshot.data!.docs.length,
                itemBuilder: (context, index) {
                  final tx = snapshot.data!.docs[index].data() as Map<String, dynamic>;
                  final bool isCredit = tx['type'] == 'credit'; 
                  final double amount = (tx['amount'] ?? 0).toDouble();
                  final DateTime date = tx['timestamp'] != null 
                      ? (tx['timestamp'] as Timestamp).toDate() 
                      : DateTime.now();
                  
                  String title = tx['title'] ?? (isCredit ? tr('deposit') : tr('payment'));
                  if (tx['description'] != null && tx['title'] == null) {
                    title = tx['description'];
                  }

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: isCredit ? Colors.green.shade50 : Colors.red.shade50,
                        child: Icon(
                          isCredit ? Icons.add : Icons.remove,
                          color: isCredit ? Colors.green : Colors.red,
                        ),
                      ),
                      title: Text(
                        title,
                        style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      subtitle: Text(
                        intl.DateFormat('yyyy/MM/dd - hh:mm a').format(date),
                        style: GoogleFonts.almarai(fontSize: 12, color: Colors.grey),
                      ),
                      trailing: Text(
                        '${isCredit ? '+' : '-'}${amount.toStringAsFixed(2)} ${tr('currency')}',
                        style: GoogleFonts.almarai(
                          fontWeight: FontWeight.bold,
                          color: isCredit ? Colors.green : Colors.red,
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  void _showTopUpDialog(Function(String) tr) {
    final TextEditingController amountController = TextEditingController();
    bool isLoading = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          title: Text(tr('top_up_dialog_title'), style: GoogleFonts.almarai(fontWeight: FontWeight.bold), textAlign: TextAlign.center),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr('top_up_dialog_msg'), style: GoogleFonts.almarai(fontSize: 14)),
              const SizedBox(height: 16),
              TextField(
                controller: amountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textAlign: TextAlign.center,
                style: GoogleFonts.almarai(fontSize: 20, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  suffixText: tr('currency'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              if (isLoading)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: CircularProgressIndicator(),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isLoading ? null : () => Navigator.pop(context),
              child: Text(tr('cancel'), style: GoogleFonts.almarai(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: isLoading ? null : () async {
                final double amount = double.tryParse(amountController.text) ?? 0;
                if (amount > 0) {
                  setDialogState(() => isLoading = true);
                  await _topUpWallet(amount, tr);
                  if (mounted) Navigator.pop(context);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(tr('top_up_now'), style: GoogleFonts.almarai(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _topUpWallet(double amount, Function(String) tr) async {
    try {
      final batch = FirebaseFirestore.instance.batch();
      final userRef = FirebaseFirestore.instance.collection('users').doc(user?.uid);
      final txRef = FirebaseFirestore.instance.collection('wallet_transactions').doc();

      batch.set(userRef, {
        'walletBalance': FieldValue.increment(amount),
      }, SetOptions(merge: true));

      batch.set(txRef, {
        'userId': user?.uid,
        'amount': amount,
        'type': 'credit',
        'title': tr('deposit'),
        'timestamp': FieldValue.serverTimestamp(),
      });

      await batch.commit();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('top_up_success')), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }
}
