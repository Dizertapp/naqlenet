import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart' as intl;
import 'package:go_router/go_router.dart';
import 'home_page.dart';

class CompletedOrderDetails extends StatefulWidget {
  final String orderId;

  const CompletedOrderDetails({super.key, required this.orderId});

  static String routeName = 'CompletedOrderDetails';
  static String routePath = '/completedOrderDetails/:orderId';

  @override
  State<CompletedOrderDetails> createState() => _CompletedOrderDetailsState();
}

class _CompletedOrderDetailsState extends State<CompletedOrderDetails> {
  final List<String> _driverTraits = [
    'تعامل محترم',
    'سرعة في الأداء',
    'دقة في العمل',
    'مظهر خارجي نظيف',
  ];

  final List<String> _selectedTraits = [];
  double _driverRating = 0;
  double _appRating = 0;
  final TextEditingController _otherFeedbackController = TextEditingController();
  final TextEditingController _appSuggestionsController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkIfRated();
    });
  }

  Future<void> _checkIfRated() async {
    final doc = await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).get();
    if (doc.exists && (doc.data()?['isRated'] == false || doc.data()?['isRated'] == null)) {
      _showRatingModal();
    }
  }

  void _showRatingModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          height: MediaQuery.of(context).size.height * 0.85,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          ),
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: Container(width: 50, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10)))),
                const SizedBox(height: 20),
                Center(child: Text('تقييم الخدمة والسائق', style: GoogleFonts.almarai(fontSize: 20, fontWeight: FontWeight.bold))),
                const SizedBox(height: 30),
                
                // تقييم السائق
                Text('كيف كان تعامل السائق؟', style: GoogleFonts.almarai(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(5, (index) => IconButton(
                      icon: Icon(index < _driverRating ? Icons.star : Icons.star_border, color: Colors.amber, size: 40),
                      onPressed: () => setModalState(() => _driverRating = index + 1.0),
                    )),
                  ),
                ),
                
                const SizedBox(height: 20),
                Text('بماذا يتميز السائق؟ (خيارات متعددة)', style: GoogleFonts.almarai(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: _driverTraits.map((trait) => FilterChip(
                    label: Text(trait, style: GoogleFonts.almarai(fontSize: 12)),
                    selected: _selectedTraits.contains(trait),
                    onSelected: (selected) {
                      setModalState(() {
                        if (selected) _selectedTraits.add(trait);
                        else _selectedTraits.remove(trait);
                      });
                    },
                    selectedColor: const Color(0xFF1A237E).withOpacity(0.2),
                    checkmarkColor: const Color(0xFF1A237E),
                  )).toList(),
                ),
                
                const SizedBox(height: 20),
                TextField(
                  controller: _otherFeedbackController,
                  decoration: InputDecoration(
                    hintText: 'أخرى / تعليق إضافي عن السائق',
                    hintStyle: GoogleFonts.almarai(fontSize: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  maxLines: 2,
                ),
                
                const Divider(height: 40),
                
                // تقييم التطبيق
                Text('تقييمك لتطبيق ناقلي', style: GoogleFonts.almarai(fontWeight: FontWeight.bold)),
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(5, (index) => IconButton(
                      icon: Icon(index < _appRating ? Icons.star : Icons.star_border, color: Colors.green, size: 35),
                      onPressed: () => setModalState(() => _appRating = index + 1.0),
                    )),
                  ),
                ),
                
                const SizedBox(height: 10),
                TextField(
                  controller: _appSuggestionsController,
                  decoration: InputDecoration(
                    hintText: 'اقتراحات لتحسين التطبيق',
                    hintStyle: GoogleFonts.almarai(fontSize: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  maxLines: 2,
                ),
                
                const SizedBox(height: 30),
                ElevatedButton(
                  onPressed: _isSubmitting ? null : () => _submitRating(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1A237E),
                    minimumSize: const Size(double.infinity, 56),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  child: _isSubmitting 
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text('إرسال التقييم', style: GoogleFonts.almarai(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submitRating() async {
    setState(() => _isSubmitting = true);
    try {
      final orderDoc = await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).get();
      final orderData = orderDoc.data()!;
      final driverId = orderData['driverId']; 

      // 1. إضافة التقييم في سجل السائق
      if (driverId != null) {
        await FirebaseFirestore.instance.collection('drivers').doc(driverId).collection('ratings').add({
          'orderId': widget.orderId,
          'rating': _driverRating,
          'traits': _selectedTraits,
          'feedback': _otherFeedbackController.text,
          'userName': 'عميل ناقلي',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      // 2. تسجيل تعليقات التطبيق
      await FirebaseFirestore.instance.collection('app_feedback').add({
        'orderId': widget.orderId,
        'rating': _appRating,
        'suggestions': _appSuggestionsController.text,
        'userId': orderData['userId'],
        'createdAt': FieldValue.serverTimestamp(),
      });

      // 3. تحديث الطلب بأنه تم تقييمه
      await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).update({
        'isRated': true,
      });

      if (mounted) {
        Navigator.pop(context); // إغلاق المودل
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('شكراً لتقييمك!')));
      }
    } catch (e) {
      debugPrint("Error submitting rating: $e");
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: PopScope(
        canPop: false,
        onPopInvoked: (didPop) async {
          if (didPop) return;
          context.go(HomePageWidget.routePath);
        },
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: const Color(0xFF1A237E),
            title: Text('تفاصيل الطلب المكتمل', style: GoogleFonts.almarai(color: Colors.white)),
            centerTitle: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () {
                context.go(HomePageWidget.routePath);
              },
            ),
          ),
          body: StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance.collection('orders').doc(widget.orderId).snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData || !snapshot.data!.exists) return const Center(child: CircularProgressIndicator());
              final data = snapshot.data!.data() as Map<String, dynamic>;
              
              return SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSummaryHeader(data),
                    const SizedBox(height: 20),
                    _buildTripInfo(data),
                    const SizedBox(height: 20),
                    _buildPriceSummary(data),
                    const SizedBox(height: 30),
                    if (data['isRated'] == false || data['isRated'] == null)
                      ElevatedButton(
                        onPressed: () => _showRatingModal(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          minimumSize: const Size(double.infinity, 50),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text('تقييم السائق الآن', style: GoogleFonts.almarai(color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryHeader(Map<String, dynamic> data) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 60),
            const SizedBox(height: 10),
            Text('تم اكتمال الطلب بنجاح', style: GoogleFonts.almarai(fontSize: 18, fontWeight: FontWeight.bold)),
            Text('رقم الطلب: #${data['orderId'] ?? widget.orderId}', style: GoogleFonts.almarai(color: Colors.grey)),
            const Divider(height: 30),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildSmallInfo('الوقت الإجمالي', data['totalTimeSpent'] ?? '--'),
                _buildSmallInfo('المسافة', '${(data['distanceKm'] ?? 0.0).toStringAsFixed(1)} كم'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSmallInfo(String label, String value) {
    return Column(
      children: [
        Text(label, style: GoogleFonts.almarai(fontSize: 12, color: Colors.grey)),
        Text(value, style: GoogleFonts.almarai(fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildTripInfo(Map<String, dynamic> data) {
    final pickupList = data['pickupLocations'] as List? ?? [];
    final dropoffList = data['dropoffLocations'] as List? ?? [];
    final pickup = pickupList.isNotEmpty ? pickupList[0]['address'] : 'غير محدد';
    final dropoff = dropoffList.isNotEmpty ? dropoffList[0]['address'] : 'غير محدد';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('تفاصيل المسار', style: GoogleFonts.almarai(fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        _buildLocationLine(Icons.location_on, Colors.blue, 'من: $pickup'),
        const SizedBox(height: 10),
        _buildLocationLine(Icons.flag, Colors.red, 'إلى: $dropoff'),
      ],
    );
  }

  Widget _buildLocationLine(IconData icon, Color color, String text) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: GoogleFonts.almarai(fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis)),
      ],
    );
  }

  Widget _buildPriceSummary(Map<String, dynamic> data) {
    final numberFormat = intl.NumberFormat("#,##0.00", "en_US");
    
    // القيم الأساسية المحفوظة في الطلب
    final double vehicleBasePrice = (data['vehicleBasePrice'] ?? 0).toDouble();
    final double distanceKm = (data['distanceKm'] ?? 0).toDouble();
    final double kmRate = (data['kmRate'] ?? 5.0).toDouble();
    final double kmCost = distanceKm * kmRate;
    final double outCityBaseFee = (data['outCityBaseFee'] ?? 0.0).toDouble();
    final double extraPointsTotal = (data['extraPointsTotal'] ?? 0.0).toDouble();
    
    // حساب الخدمات الإضافية ورسوم الطوابق
    double servicesTotal = 0;
    final selectedServices = data['selectedServices'] as List? ?? [];
    for (var service in selectedServices) {
      servicesTotal += (service['price'] ?? 0) * (service['count'] ?? 0);
    }
    
    double floorTotal = 0;
    final pickupLocations = data['pickupLocations'] as List? ?? [];
    final dropoffLocations = data['dropoffLocations'] as List? ?? [];
    for (var loc in pickupLocations) {
      if ((loc['floor'] ?? 0) > 1) floorTotal += 50;
    }
    for (var loc in dropoffLocations) {
      if ((loc['floor'] ?? 0) > 1) floorTotal += 50;
    }
    
    // المجموع قبل الضريبة
    final double subtotal = (data['subtotal'] ?? (vehicleBasePrice + kmCost + servicesTotal + floorTotal + outCityBaseFee + extraPointsTotal)).toDouble();
    final double vatAmount = (data['vatAmount'] ?? (subtotal * 0.15)).toDouble();
    final double finalTotal = (data['finalTotal'] ?? (subtotal + vatAmount)).toDouble();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(15)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('تفاصيل الفاتورة', style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 14)),
          const Divider(),
          _buildPriceRow('سعر نوع السيارة (${data['vehicleName'] ?? ""})', '${numberFormat.format(vehicleBasePrice)} ريال'),
          _buildPriceRow('سعر المسافة (${distanceKm.toStringAsFixed(1)} كم)', '${numberFormat.format(kmCost)} ريال'),
          
          if (outCityBaseFee > 0)
            _buildPriceRow('رسوم إضافية (خارج المدينة)', '${numberFormat.format(outCityBaseFee)} ريال'),
          
          if (extraPointsTotal > 0)
            _buildPriceRow('رسوم نقاط تحميل/تنزيل إضافية', '${numberFormat.format(extraPointsTotal)} ريال'),
            
          if (servicesTotal > 0)
            _buildPriceRow('سعر الخدمات الإضافية', '${numberFormat.format(servicesTotal)} ريال'),
            
          if (floorTotal > 0)
            _buildPriceRow('رسوم الطوابق العلوية', '${numberFormat.format(floorTotal)} ريال'),
          
          const Divider(),
          _buildPriceRow('الإجمالي قبل الضريبة', '${numberFormat.format(subtotal)} ريال'),
          _buildPriceRow('ضريبة القيمة المضافة (15%)', '${numberFormat.format(vatAmount)} ريال'),
          
          const Divider(),
          _buildPriceRow('الإجمالي شامل الضريبة', '${numberFormat.format(finalTotal)} ريال', isBold: true, color: const Color(0xFF1A237E)),
          
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('طريقة الدفع', style: GoogleFonts.almarai(fontSize: 13, color: Colors.grey[600])),
              Text(_getPaymentText(data['paymentMethod'] ?? 'cash'), style: GoogleFonts.almarai(fontSize: 13, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }

  String _getPaymentText(String method) {
    switch (method) {
      case 'cash': return 'نقدي';
      case 'wallet': return 'المحفظة';
      case 'card': return 'بطاقة بنكية';
      default: return 'إلكتروني';
    }
  }

  Widget _buildPriceRow(String label, String value, {bool isBold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(label, style: GoogleFonts.almarai(
              fontSize: isBold ? 14 : 13,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: isBold ? (color ?? Colors.black) : Colors.grey[700]
            )),
          ),
          Text(value, style: GoogleFonts.almarai(
            fontSize: isBold ? 15 : 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: color ?? (isBold ? const Color(0xFFEE8B60) : Colors.black)
          )),
        ],
      ),
    );
  }
}
