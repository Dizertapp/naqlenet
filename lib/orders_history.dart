import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart' as intl;
import 'package:go_router/go_router.dart';

class OrdersHistoryWidget extends StatelessWidget {
  const OrdersHistoryWidget({super.key});

  static String routeName = 'OrdersHistory';
  static String routePath = '/OrdersHistory';

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7F9),
        appBar: AppBar(
          backgroundColor: const Color(0xFF1A237E),
          elevation: 0,
          title: Text(
            'طلباتي',
            style: GoogleFonts.almarai(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
          ),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('orders')
              .where('userId', isEqualTo: user?.uid)
              .orderBy('createdAt', descending: true)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.local_shipping_outlined, size: 80, color: Colors.grey.shade300),
                    const SizedBox(height: 16),
                    Text(
                      'لا توجد طلبات سابقة',
                      style: GoogleFonts.almarai(color: Colors.grey, fontSize: 16),
                    ),
                  ],
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: snapshot.data!.docs.length,
              itemBuilder: (context, index) {
                final doc = snapshot.data!.docs[index];
                final order = doc.data() as Map<String, dynamic>;
                return _buildOrderCard(context, order, doc.id);
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildOrderCard(BuildContext context, Map<String, dynamic> order, String docId) {
    final createdAt = (order['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
    final status = order['status'] ?? 'new';
    final totalPrice = (order['finalTotal'] ?? 0).toDouble();
    final paymentMethod = order['paymentMethod'] ?? 'cash';
    final bool isRated = order['isRated'] ?? false;

    // تنسيق المبلغ مع الفواصل
    final numberFormat = intl.NumberFormat("#,##0.00", "en_US");
    final String formattedPrice = numberFormat.format(totalPrice);

    String displayOrderId = order['orderId']?.toString() ?? docId;
    if (displayOrderId.length > 6) {
      displayOrderId = displayOrderId.substring(0, 6);
    }

    String durationText = '';
    if (order['completedAt'] != null) {
      final completedAt = (order['completedAt'] as Timestamp).toDate();
      final duration = completedAt.difference(createdAt);
      durationText = _formatDuration(duration);
    } else if (status == 'cancelled' && order['cancelledAt'] != null) {
      final cancelledAt = (order['cancelledAt'] as Timestamp).toDate();
      final duration = cancelledAt.difference(createdAt);
      durationText = _formatDuration(duration);
    } else {
      final duration = DateTime.now().difference(createdAt);
      durationText = 'منذ ${_formatDuration(duration)}';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      elevation: 2,
      child: InkWell(
        onTap: () {
          if (status == 'completed') {
            context.push('/completedOrderDetails/$docId');
          } else if (status != 'cancelled') {
             context.push('/orderTracking/$docId');
          }
        },
        borderRadius: BorderRadius.circular(15),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: _getStatusColor(status).withOpacity(0.1),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.access_time, size: 16, color: _getStatusColor(status)),
                      const SizedBox(width: 8),
                      Text(
                        intl.DateFormat('yyyy/MM/dd - hh:mm a').format(createdAt),
                        style: GoogleFonts.almarai(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  _buildStatusBadge(status),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: Colors.grey.shade100, shape: BoxShape.circle),
                        child: const Icon(Icons.local_shipping, color: Color(0xFF1A237E)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order['vehicleName'] ?? 'طلب نقل',
                              style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 15),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Row(
                                children: [
                                  Text(
                                    'المسافة: ${order['distanceKm']?.toStringAsFixed(1) ?? 0} كم',
                                    style: GoogleFonts.almarai(fontSize: 11, color: Colors.grey),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(_getPaymentIcon(paymentMethod), size: 12, color: Colors.grey),
                                  const SizedBox(width: 4),
                                  Text(
                                    _getPaymentText(paymentMethod),
                                    style: GoogleFonts.almarai(fontSize: 11, color: Colors.grey),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$formattedPrice ريال',
                        style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 17, color: const Color(0xFFEE8B60)),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            const Icon(Icons.timer_outlined, size: 16, color: Colors.grey),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'المدة: $durationText',
                                style: GoogleFonts.almarai(fontSize: 11, color: Colors.grey.shade700),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'رقم الطلب: #$displayOrderId',
                        style: GoogleFonts.almarai(fontSize: 12, color: const Color(0xFF1A237E), fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  if (status == 'completed' && !isRated) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => context.push('/completedOrderDetails/$docId'),
                        icon: const Icon(Icons.star_rate_rounded, size: 18),
                        label: Text('تقييم الطلب', style: GoogleFonts.almarai(fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration d) {
    if (d.inDays > 0) return '${d.inDays} يوم';
    if (d.inHours > 0) return '${d.inHours} ساعة';
    if (d.inMinutes > 0) return '${d.inMinutes} دقيقة';
    return '${d.inSeconds} ثانية';
  }

  Widget _buildStatusBadge(String status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: _getStatusColor(status),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _getStatusText(status),
        style: GoogleFonts.almarai(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'new': return Colors.blue;
      case 'searching': return Colors.orange;
      case 'accepted': return Colors.green;
      case 'on_way': return Colors.teal;
      case 'completed': return Colors.green.shade700;
      case 'cancelled': return Colors.red;
      default: return Colors.grey;
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'new': return 'جديد';
      case 'searching': return 'جاري البحث';
      case 'accepted': return 'تم القبول';
      case 'on_way': return 'قيد التنفيذ';
      case 'completed': return 'مكتمل';
      case 'cancelled': return 'ملغي';
      default: return 'غير معروف';
    }
  }

  IconData _getPaymentIcon(String method) {
    switch (method) {
      case 'cash': return Icons.money;
      case 'wallet': return Icons.account_balance_wallet;
      case 'card': return Icons.credit_card;
      case 'apple_pay': return Icons.apple;
      case 'google_pay': return Icons.payment;
      default: return Icons.payment;
    }
  }

  String _getPaymentText(String method) {
    switch (method) {
      case 'cash': return 'نقدي';
      case 'wallet': return 'المحفظة';
      case 'card': return 'بطاقة بنكية';
      case 'apple_pay': return 'Apple Pay';
      case 'google_pay': return 'Google Pay';
      default: return method;
    }
  }
}
