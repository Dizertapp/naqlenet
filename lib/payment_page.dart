import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'home_page.dart';
import 'services/app_localizations.dart';

class PaymentPage extends StatefulWidget {
  final String orderId;

  const PaymentPage({super.key, required this.orderId});

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  int _secondsRemaining = 300;
  Timer? _timer;
  bool _isProcessing = false;
  bool _isNavigated = false;
  StreamSubscription? _orderSubscription;

  @override
  void initState() {
    super.initState();
    _listenToOrder();
    _startTimer();
  }

  void _listenToOrder() {
    _orderSubscription = FirebaseFirestore.instance
        .collection('orders')
        .doc(widget.orderId)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists) {
        final data = snapshot.data() as Map<String, dynamic>;
        final status = data['status'];
        final paymentStatus = data['paymentStatus'];
        
        if ((status == 'on_way' || paymentStatus == 'paid') && !_isNavigated) {
          _isNavigated = true;
          _timer?.cancel();
          
          if (mounted) {
            Future.delayed(const Duration(milliseconds: 500), () {
              if (mounted) {
                context.go('/orderTracking/${widget.orderId}');
              }
            });
          }
        }
      }
    });
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted && _secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else if (_secondsRemaining == 0) {
        _timer?.cancel();
        _handleTimeout();
      }
    });
  }

  Future<void> _handleTimeout() async {
    try {
      await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).update({'status': 'cancelled'});
      if (mounted) context.go(HomePageWidget.routePath);
    } catch (e) {
      if (mounted) context.go(HomePageWidget.routePath);
    }
  }

  Future<void> _startPaymentProcess(Map<String, dynamic> orderData) async {
    setState(() => _isProcessing = true);
    final tr = AppLocalizations.of(context)!.translate;
    try {
      // بما أنك تريد التخلص من Paymob، سنقوم بتحديث حالة الطلب ليكون "نقداً" 
      // أو "تم الدفع" (حسب رغبتك) لتجاوز هذه الصفحة حالياً وتشغيل التطبيق.
      
      await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).update({
        'status': 'on_way',
        'paymentStatus': 'paid', // يمكنك تغييرها لـ pending إذا كنت ستدفع نقداً
        'paidAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'paymentMethod': 'cash_on_delivery' 
      });

      setState(() => _isProcessing = false);
      // سيقوم الـ Listener في initState بنقلك لصفحة التتبع تلقائياً

    } catch (e) {
      setState(() => _isProcessing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${tr('connection_error')}: ${e.toString()}')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = AppLocalizations.of(context)!.translate;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: const Color(0xFF1A237E),
          title: Text(tr('complete_payment'), style: GoogleFonts.almarai(color: Colors.white)),
          centerTitle: true,
        ),
        body: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('orders').doc(widget.orderId).snapshots(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final orderData = snapshot.data!.data() as Map<String, dynamic>;
            final total = orderData['totalPrice'] ?? orderData['finalTotal'] ?? 0.0;

            return Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  const SizedBox(height: 30),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.local_shipping, size: 80, color: Colors.green),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.check_circle, color: Colors.green, size: 30),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 25),
                  Text(
                    "تم قبول طلبك من السائق ، يمكنك إتمام الطلب للبدء في تنفيذه !",
                    textAlign: TextAlign.center,
                    style: GoogleFonts.almarai(fontSize: 18, fontWeight: FontWeight.bold, color: const Color(0xFF1A237E)),
                  ),
                  const SizedBox(height: 30),
                  Text(tr('amount_to_pay'), style: GoogleFonts.almarai(fontSize: 14)),
                  Text('${total.toStringAsFixed(2)} ${tr('currency')}', style: GoogleFonts.almarai(fontSize: 32, fontWeight: FontWeight.bold, color: const Color(0xFF1A237E))),
                  const SizedBox(height: 10),
                  Text('${tr('remaining_time')}: ${_formatDuration(_secondsRemaining)}', style: GoogleFonts.almarai(color: Colors.red)),
                  
                  const SizedBox(height: 30),
                  _buildPaymentMethodsCard(),
                  
                  const Spacer(),
                  ElevatedButton(
                    onPressed: _isProcessing ? null : () => _startPaymentProcess(orderData),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1A237E),
                      minimumSize: const Size(double.infinity, 55),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _isProcessing 
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text("تأكيد الطلب وبدء الرحلة", style: GoogleFonts.almarai(fontSize: 18, color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _isProcessing ? null : () => _handleTimeout(),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                    ),
                    child: Text(
                      "إلغاء الطلب",
                      style: GoogleFonts.almarai(fontSize: 16, color: Colors.red, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPaymentMethodsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.info_outline, color: Colors.blue, size: 18),
              const SizedBox(width: 8),
              Text(
                "طريقة الدفع: نقداً للسائق",
                style: GoogleFonts.almarai(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            "سيقوم السائق بتحصيل المبلغ عند الوصول. يرجى التأكد من توفر المبلغ.",
            style: GoogleFonts.almarai(fontSize: 11, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  String _formatDuration(int totalSeconds) {
    return '${(totalSeconds ~/ 60).toString().padLeft(2, '0')}:${(totalSeconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _orderSubscription?.cancel();
    super.dispose();
  }
}
