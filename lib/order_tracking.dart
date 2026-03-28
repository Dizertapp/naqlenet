import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:math' show cos, sqrt, asin, atan2, pi, sin;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart' as intl;

class OrderTrackingWidget extends StatefulWidget {
  final String orderId;

  const OrderTrackingWidget({super.key, required this.orderId});

  static String routeName = 'OrderTracking';
  static String routePath = '/orderTracking/:orderId';

  @override
  State<OrderTrackingWidget> createState() => _OrderTrackingWidgetState();
}

class _OrderTrackingWidgetState extends State<OrderTrackingWidget> {
  GoogleMapController? _mapController;
  
  bool _notifiedNearArrival = false;
  bool _notifiedArrived = false;
  bool _notifiedDropoffArrived = false;
  bool _notifiedCompleted = false;
  
  bool _isDialogShowing = false; 
  String? _lastShownPhotoUrl; // لتتبع آخر صورة تم عرضها ومنع التكرار

  BitmapDescriptor? _carIcon;
  bool _mapInitialCentered = false;

  List<LatLng> _routePoints = [];
  LatLng? _lastFetchedDriverPos;
  LatLng? _lastTargetPos;
  bool _isFetchingRoute = false;

  final String googleApiKey = "AIzaSyC0Hc2xyUnr7J3_hh3RSCiz2ib2TTRfpFI";

  @override
  void initState() {
    super.initState();
    _loadCustomIcons();
  }

  void _loadCustomIcons() async {
    try {
      _carIcon = await BitmapDescriptor.fromAssetImage(
        const ImageConfiguration(size: Size(48, 48)),
        'assets/images/truck_icon.png',
      );
    } catch (e) {
      debugPrint("Could not load custom truck icon: $e");
    }
    if (mounted) setState(() {});
  }

  void _showFullScreenImage(String imageUrl) {
    if (imageUrl.isEmpty) return;
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: Center(
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.contain,
                  placeholder: (context, url) => const CircularProgressIndicator(color: Colors.white),
                  errorWidget: (context, url, error) => const Icon(Icons.broken_image, size: 50, color: Colors.white),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _fetchRoute(LatLng origin, LatLng destination) async {
    if (_isFetchingRoute) return;
    if (_lastFetchedDriverPos != null && _lastTargetPos != null) {
      double distMove = _calculateDistance(origin.latitude, origin.longitude, _lastFetchedDriverPos!.latitude, _lastFetchedDriverPos!.longitude);
      bool targetChanged = (destination.latitude != _lastTargetPos!.latitude || destination.longitude != _lastTargetPos!.longitude);
      if (distMove < 0.2 && !targetChanged && _routePoints.isNotEmpty) return;
    }

    _isFetchingRoute = true;
    _lastFetchedDriverPos = origin;
    _lastTargetPos = destination;

    final url = "https://maps.googleapis.com/maps/api/directions/json?origin=${origin.latitude},${origin.longitude}&destination=${destination.latitude},${destination.longitude}&key=$googleApiKey";

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['routes'] != null && data['routes'].isNotEmpty) {
          final points = data['routes'][0]['overview_polyline']['points'];
          final newPoints = _decodePolyline(points);
          
          bool routeChanged = _routePoints.length != newPoints.length || 
                              (_routePoints.isNotEmpty && newPoints.isNotEmpty && _routePoints.first != newPoints.first);

          if (routeChanged && mounted) {
            setState(() {
              _routePoints = newPoints;
            });
          }
        }
      }
    } catch (e) {
      debugPrint("Error fetching directions: $e");
    } finally {
      _isFetchingRoute = false;
    }
  }

  List<LatLng> _decodePolyline(String encoded) {
    List<LatLng> poly = [];
    int index = 0, len = encoded.length;
    int lat = 0, lng = 0;

    while (index < len) {
      int b, shift = 0, result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lng += dlng;

      poly.add(LatLng(lat / 1E5, lng / 1E5));
    }
    return poly;
  }

  double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    var p = 0.017453292519943295;
    var c = cos;
    var a = 0.5 - c((lat2 - lat1) * p) / 2 +
        c(lat1 * p) * c(lat2 * p) *
            (1 - c((lon2 - lon1) * p)) / 2;
    return 12742 * asin(sqrt(a));
  }

  double _calculateBearing(LatLng start, LatLng end) {
    double lat1 = start.latitude * pi / 180;
    double lon1 = start.longitude * pi / 180;
    double lat2 = end.latitude * pi / 180;
    double lon2 = end.longitude * pi / 180;

    double dLon = lon2 - lon1;
    double y = atan2(dLon * cos(lat2), cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon));
    double bearing = y * 180 / pi;
    return (bearing + 360) % 360;
  }

  void _makePhoneCall(String phoneNumber) async {
    if (phoneNumber.isEmpty) return;
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    }
  }

  void _openWhatsApp(String phoneNumber) async {
    if (phoneNumber.isEmpty) return;
    final Uri whatsappUri = Uri.parse("whatsapp://send?phone=$phoneNumber");
    if (await canLaunchUrl(whatsappUri)) {
      await launchUrl(whatsappUri);
    } else {
      final Uri webUri = Uri.parse("https://wa.me/$phoneNumber");
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  String _formatDateTime(dynamic timestamp) {
    if (timestamp == null) return "--:--";
    DateTime dt;
    if (timestamp is Timestamp) {
      dt = timestamp.toDate();
    } else {
      return "--:--";
    }
    return intl.DateFormat('yyyy/MM/dd | hh:mm a', 'en_US').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: PopScope(
        canPop: false,
        onPopInvoked: (didPop) async {
          if (didPop) return;
          context.go('/');
        },
        child: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('orders').doc(widget.orderId).snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Scaffold(body: Center(child: Text('خطأ في تحميل البيانات')));
            if (snapshot.connectionState == ConnectionState.waiting) return const Scaffold(body: Center(child: CircularProgressIndicator()));
            
            final orderData = snapshot.data?.data() as Map<String, dynamic>?;
            if (orderData == null || !snapshot.data!.exists) return const Scaffold(body: Center(child: Text('الطلب غير موجود')));

            final status = orderData['status'] ?? 'new';
            if (status == 'cancelled') return Scaffold(body: _buildCancelledView(orderData));

            final orderIdDisplay = orderData['orderId'] ?? widget.orderId;
            final creationTimeStr = _formatDateTime(orderData['createdAt']);
            final currentPhotoUrl = orderData['loadPhotoUrl'];

            // تحصين البيانات مع قيم افتراضية
            final driverLat = (orderData['driverLat'] as num?)?.toDouble();
            final driverLng = (orderData['driverLng'] as num?)?.toDouble();
            final List pickupList = (orderData['pickupLocations'] as List?) ?? [];
            final List dropoffList = (orderData['dropoffLocations'] as List?) ?? [];
            
            int currentIndex = (orderData['currentPointIndex'] as num?)?.toInt() ?? 0;
            LatLng? targetPos;
            
            try {
              if (currentIndex < pickupList.length) {
                final loc = pickupList[currentIndex] as Map<String, dynamic>?;
                if (loc != null && loc['lat'] != null && loc['lng'] != null) {
                  targetPos = LatLng((loc['lat'] as num).toDouble(), (loc['lng'] as num).toDouble());
                }
              } else {
                int dropIndex = currentIndex - pickupList.length;
                if (dropIndex >= 0 && dropIndex < dropoffList.length) {
                  final loc = dropoffList[dropIndex] as Map<String, dynamic>?;
                  if (loc != null && loc['lat'] != null && loc['lng'] != null) {
                    targetPos = LatLng((loc['lat'] as num).toDouble(), (loc['lng'] as num).toDouble());
                  }
                }
              }
            } catch (e) {
              debugPrint("Error getting current target position: $e");
            }

            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;

              if (driverLat != null && driverLng != null && targetPos != null) {
                double distToTarget = _calculateDistance(driverLat, driverLng, targetPos.latitude, targetPos.longitude);
                if (distToTarget <= 0.5 && !_notifiedNearArrival && (status == 'on_way' || status == 'accepted')) {
                  _notifiedNearArrival = true;
                  _showStatusModal('السائق اقترب', 'السائق على وشك الوصول لموقعك', Icons.local_shipping, Colors.blue);
                }
                _fetchRoute(LatLng(driverLat, driverLng), targetPos);
                
                if (!_mapInitialCentered && _mapController != null) {
                  _mapInitialCentered = true;
                  _updateCameraBounds(LatLng(driverLat, driverLng), targetPos);
                }
              }

              if (status == 'driver_arrived' && !_notifiedArrived) {
                _notifiedArrived = true;
                _showStatusModal('وصل السائق', 'وصل السائق إلى الموقع، يرجى الاستعداد', Icons.location_on, Colors.green);
              }

              if (status == 'at_dropoff' && !_notifiedDropoffArrived) {
                _notifiedDropoffArrived = true;
                _showStatusModal('نقطة التنزيل', 'وصل السائق إلى وجهة التنزيل بنجاح', Icons.location_city, Colors.indigo);
              }

              // منطق عرض إثبات التوصيل: يظهر إذا رفعت صورة جديدة (سواء في نقطة بينية أو نهائية)
              if (currentPhotoUrl != null && currentPhotoUrl != "" && currentPhotoUrl != _lastShownPhotoUrl && !_isDialogShowing) {
                _lastShownPhotoUrl = currentPhotoUrl;
                _showCompletionConfirmationDialog(orderData);
              }
            });

            return Scaffold(
              appBar: AppBar(
                backgroundColor: const Color(0xFF1A237E),
                title: Column(
                  children: [
                    Text('متابعة الطلب', style: GoogleFonts.almarai(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 16)),
                    Text('رقم الطلب: #$orderIdDisplay | $creationTimeStr', style: GoogleFonts.almarai(color: Colors.white70, fontSize: 10)),
                  ],
                ),
                centerTitle: true,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => context.go('/'),
                ),
              ),
              body: Stack(
                children: [
                  _buildMap(orderData),
                  _buildStatusOverlay(orderData),
                  _buildBottomPanel(orderData),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _showStatusModal(String title, String message, IconData icon, Color iconColor) {
    if (_isDialogShowing) return;
    _isDialogShowing = true;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(color: iconColor.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(icon, color: iconColor, size: 40),
            ),
            const SizedBox(height: 20),
            Text(title, style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 18, color: const Color(0xFF1A237E))),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center, style: GoogleFonts.almarai(fontSize: 14)),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _isDialogShowing = false;
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1A237E),
                minimumSize: const Size(120, 45),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text('حسناً', style: GoogleFonts.almarai(color: Colors.white)),
            ),
          ],
        ),
      ),
    ).then((_) => _isDialogShowing = false);
  }

  void _showCompletionConfirmationDialog(Map<String, dynamic> initialOrder) {
    if (_isDialogShowing) return;
    _isDialogShowing = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          title: Text('إثبات التوصيل', textAlign: TextAlign.center, style: GoogleFonts.almarai(fontWeight: FontWeight.bold, color: const Color(0xFF1A237E))),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StreamBuilder<DocumentSnapshot>(
                    stream: FirebaseFirestore.instance.collection('orders').doc(widget.orderId).snapshots(),
                    builder: (context, snapshot) {
                      final data = (snapshot.data?.data() as Map<String, dynamic>?) ?? initialOrder;
                      final String? loadPhotoUrl = data['loadPhotoUrl'];

                      if (loadPhotoUrl != null && loadPhotoUrl.isNotEmpty) {
                        return Column(
                          children: [
                            Text('صورة الإثبات الحالية:', style: GoogleFonts.almarai(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey[700])),
                            const SizedBox(height: 15),
                            GestureDetector(
                              onTap: () => _showFullScreenImage(loadPhotoUrl),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(15),
                                child: CachedNetworkImage(
                                  imageUrl: loadPhotoUrl,
                                  width: double.infinity,
                                  height: 250,
                                  fit: BoxFit.cover,
                                  memCacheWidth: 600,
                                  fadeInDuration: Duration.zero,
                                  placeholder: (context, url) => Container(
                                    height: 250,
                                    color: Colors.grey[100],
                                    child: const Center(child: CircularProgressIndicator()),
                                  ),
                                  errorWidget: (context, url, error) => Container(
                                    height: 250,
                                    color: Colors.grey[100],
                                    child: const Icon(Icons.broken_image, size: 50, color: Colors.grey),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      } else {
                        return const SizedBox(
                          height: 150,
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                CircularProgressIndicator(),
                                SizedBox(height: 15),
                                Text('جاري تحميل إثبات التوصيل...', style: TextStyle(fontSize: 12, color: Colors.grey)),
                              ],
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'لقد قام السائق برفع إثبات التوصيل لهذه النقطة. هل تؤكد استلامك للشحنة بنجاح؟',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.almarai(fontSize: 14, height: 1.5),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
              child: Column(
                children: [
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      _confirmPointOrFinalize(initialOrder);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text('تأكيد الاستلام', style: GoogleFonts.almarai(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      _handlePhotoRejection();
                    },
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                      side: const BorderSide(color: Colors.grey),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text('ليس بعد (رفض)', style: GoogleFonts.almarai(color: Colors.grey[700])),
                  ),
                ],
              ),
            )
          ],
        );
      },
    ).then((_) => _isDialogShowing = false);
  }

  Future<void> _confirmPointOrFinalize(Map<String, dynamic> order) async {
    final status = order['status'];
    
    if (status == 'driver_completed') {
      // إذا كان هذا هو الإكمال النهائي للطلب بالكامل
      await _finalizeOrder(order);
    } else {
      // إذا كانت نقطة بينية، نقوم فقط بتحديث السجل ليعرف السائق أن العميل وافق
      try {
        await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).update({
          'photoApproved': true,
          'photoRejected': false,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        _showStatusModal('تم التأكيد', 'شكراً لك، تم تأكيد استلام هذه النقطة بنجاح.', Icons.check_circle, Colors.green);
      } catch (e) {
        debugPrint("Error approving point: $e");
      }
    }
  }

  Future<void> _handlePhotoRejection() async {
    final TextEditingController reasonController = TextEditingController();
    
    final String? reason = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Text('سبب رفض الإثبات', style: GoogleFonts.almarai(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('يرجى توضيح سبب رفض إثبات التوصيل ليتمكن السائق من تصحيحه:', style: GoogleFonts.almarai(fontSize: 13)),
            const SizedBox(height: 15),
            TextField(
              controller: reasonController,
              decoration: InputDecoration(
                hintText: 'اكتب السبب هنا (مثلاً: الصورة غير واضحة)',
                hintStyle: GoogleFonts.almarai(fontSize: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('إلغاء', style: GoogleFonts.almarai(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, reasonController.text),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1A237E)),
            child: Text('إرسال الرفض', style: GoogleFonts.almarai(color: Colors.white)),
          ),
        ],
      ),
    );

    if (reason == null) {
      _showCompletionConfirmationDialog({});
      return;
    }

    try {
      await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).update({
        'photoRejected': true,
        'photoApproved': false,
        'photoRejectionReason': reason,
        'status': 'unloading',
        'loadPhotoUrl': "", // تصفير الرابط ليتمكن السائق من الرفع مجدداً
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
      if (mounted) {
        _showStatusModal(
          'تم إرسال الرفض', 
          'تم إبلاغ السائق بطلب إعادة تصوير إثبات التوصيل بناءً على ملاحظاتك.', 
          Icons.info_outline, 
          Colors.orange
        );
      }
    } catch (e) {
      debugPrint("Error rejecting photo: $e");
    }
  }

  Future<void> _finalizeOrder(Map<String, dynamic> order) async {
    final startTime = (order['paidAt'] ?? order['createdAt'] as Timestamp? ?? Timestamp.now()).toDate();
    final endTime = DateTime.now();
    final duration = endTime.difference(startTime);

    String durationString = "";
    if (duration.inHours > 0) durationString += "${duration.inHours} ساعة و ";
    durationString += "${duration.inMinutes % 60} دقيقة";
    if (durationString.isEmpty) durationString = "أقل من دقيقة";

    final userId = order['userId'];
    if (userId == null) return;
    final docRef = FirebaseFirestore.instance.collection('orders').doc(widget.orderId);

    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final userDoc = await transaction.get(FirebaseFirestore.instance.collection('users').doc(userId));
        if (!userDoc.exists) return;
        final userData = userDoc.data()!;
        
        bool isFirstOrder = userData['hasCompletedFirstOrder'] == false;
        String? referredBy = userData['referredBy'];

        transaction.update(docRef, {
          'status': 'completed',
          'completedAt': FieldValue.serverTimestamp(),
          'totalTimeSpent': durationString,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        if (isFirstOrder) {
          transaction.update(FirebaseFirestore.instance.collection('users').doc(userId), {
            'hasCompletedFirstOrder': true,
          });

          if (referredBy != null) {
            final referrerQuery = await FirebaseFirestore.instance
                .collection('users')
                .where('referralCode', isEqualTo: referredBy)
                .limit(1)
                .get();

            if (referrerQuery.docs.isNotEmpty) {
              final referrerId = referrerQuery.docs.first.id;
              
              transaction.update(FirebaseFirestore.instance.collection('users').doc(referrerId), {
                'walletBalance': FieldValue.increment(50.0),
              });

              final txRef = FirebaseFirestore.instance.collection('wallet_transactions').doc();
              transaction.set(txRef, {
                'userId': referrerId,
                'amount': 50.0,
                'type': 'credit',
                'title': 'مكافأة إحالة ناجحة (دعوة صديق)',
                'timestamp': FieldValue.serverTimestamp(),
                'fromUserId': userId,
              });
            }
          }
        }
      });

      if (mounted) {
        context.pushReplacement('/completedOrderDetails/${widget.orderId}');
      }
    } catch (e) {
      debugPrint("Error finalizing order: $e");
    }
  }

  Widget _buildMap(Map<String, dynamic> order) {
    try {
      final List pickupLocations = (order['pickupLocations'] as List?) ?? [];
      final List dropoffLocations = (order['dropoffLocations'] as List?) ?? [];
      final driverLat = (order['driverLat'] as num?)?.toDouble();
      final driverLng = (order['driverLng'] as num?)?.toDouble();
      final currentPointIndex = (order['currentPointIndex'] as num?)?.toInt() ?? 0;
      
      Set<Marker> localMarkers = {};
      Set<Polyline> localPolylines = {};

      LatLng? currentTargetPos;

      for (int i = 0; i < pickupLocations.length; i++) {
        final loc = pickupLocations[i] as Map<String, dynamic>?;
        if (loc != null && loc['lat'] != null && loc['lng'] != null) {
          LatLng pos = LatLng((loc['lat'] as num).toDouble(), (loc['lng'] as num).toDouble());
          localMarkers.add(Marker(
            markerId: MarkerId('pickup_$i'),
            position: pos,
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
            infoWindow: InfoWindow(title: 'نقطة تحميل ${i + 1}'),
          ));
          if (currentPointIndex == i) currentTargetPos = pos;
        }
      }

      for (int i = 0; i < dropoffLocations.length; i++) {
        final loc = dropoffLocations[i] as Map<String, dynamic>?;
        if (loc != null && loc['lat'] != null && loc['lng'] != null) {
          LatLng pos = LatLng((loc['lat'] as num).toDouble(), (loc['lng'] as num).toDouble());
          localMarkers.add(Marker(
            markerId: MarkerId('dropoff_$i'),
            position: pos,
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
            infoWindow: InfoWindow(title: 'نقطة تنزيل ${i + 1}'),
          ));
          if (currentPointIndex == (pickupLocations.length + i)) currentTargetPos = pos;
        }
      }

      if (driverLat != null && driverLng != null) {
        LatLng driverPos = LatLng(driverLat, driverLng);
        double rotation = 0;
        
        if (currentTargetPos != null) {
          rotation = _calculateBearing(driverPos, currentTargetPos);
          List<LatLng> polyPoints = _routePoints.isNotEmpty ? _routePoints : [driverPos, currentTargetPos];

          localPolylines.add(Polyline(
            polylineId: const PolylineId('real_path'),
            points: polyPoints,
            color: const Color(0xFF1A237E),
            width: 5,
            geodesic: true,
            jointType: JointType.round,
          ));
        }

        localMarkers.add(Marker(
          markerId: const MarkerId('driver'),
          position: driverPos,
          icon: _carIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
          rotation: rotation,
          anchor: const Offset(0.5, 0.5),
          flat: true,
        ));
      }

      LatLng initialTarget = const LatLng(24.7136, 46.6753);
      if (pickupLocations.isNotEmpty) {
        final loc = pickupLocations[0] as Map<String, dynamic>?;
        if (loc != null && loc['lat'] != null && loc['lng'] != null) {
          initialTarget = LatLng((loc['lat'] as num).toDouble(), (loc['lng'] as num).toDouble());
        }
      } else if (driverLat != null && driverLng != null) {
        initialTarget = LatLng(driverLat, driverLng);
      }

      return GoogleMap(
        initialCameraPosition: CameraPosition(
          target: initialTarget,
          zoom: 12,
        ),
        markers: localMarkers,
        polylines: localPolylines,
        onMapCreated: (controller) {
          _mapController = controller;
        },
        myLocationButtonEnabled: false,
        zoomControlsEnabled: false,
      );
    } catch (e) {
      debugPrint("Error in _buildMap: $e");
      return Container(
        color: Colors.grey[100],
        child: const Center(child: Icon(Icons.map_outlined, size: 50, color: Colors.grey)),
      );
    }
  }

  void _updateCameraBounds(LatLng p1, LatLng p2) {
    if (_mapController == null) return;
    try {
      LatLngBounds bounds;
      if (p1.latitude > p2.latitude) {
        bounds = LatLngBounds(
          southwest: LatLng(p2.latitude, p1.longitude < p2.longitude ? p1.longitude : p2.longitude),
          northeast: LatLng(p1.latitude, p1.longitude > p2.longitude ? p1.longitude : p2.longitude),
        );
      } else {
        bounds = LatLngBounds(
          southwest: LatLng(p1.latitude, p1.longitude < p2.longitude ? p1.longitude : p2.longitude),
          northeast: LatLng(p2.latitude, p1.longitude > p2.longitude ? p1.longitude : p2.longitude),
        );
      }
      _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 80));
    } catch (e) {
      debugPrint("Error updating camera bounds: $e");
    }
  }

  Widget _buildStatusOverlay(Map<String, dynamic> order) {
    final status = order['status'] ?? 'new';
    final List pickupLocations = (order['pickupLocations'] as List?) ?? [];
    final currentIdx = (order['currentPointIndex'] as num?)?.toInt() ?? 0;
    
    String title = _getStatusText(status, currentIdx, pickupLocations.length);
    String desc = _getStatusDesc(status, currentIdx, pickupLocations.length);

    return Positioned(
      top: 20,
      left: 20,
      right: 20,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
        ),
        child: Row(
          children: [
            _getStatusIcon(status),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 15, color: const Color(0xFF1A237E))),
                  Text(desc, style: GoogleFonts.almarai(fontSize: 11, color: Colors.grey[600])),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomPanel(Map<String, dynamic> order) {
    final status = order['status'];
    if (status == 'driver_arrived' || status == 'at_dropoff') return _buildArrivalActions(order);
    if (status == 'driver_completed') return _buildFinalConfirmationButton(order);
    return _buildDriverInfoCard(order);
  }

  Widget _buildArrivalActions(Map<String, dynamic> order) {
    final status = order['status'];
    final bool isPickup = status == 'driver_arrived';

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 20)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(isPickup ? 'وصل السائق لموقع التحميل!' : 'وصل السائق لموقع التنزيل!', style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => isPickup ? _confirmStartLoading() : _confirmStartUnloading(),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green, padding: const EdgeInsets.symmetric(vertical: 15)),
                    child: Text(isPickup ? 'بدء التحميل' : 'بدء التنزيل', style: GoogleFonts.almarai(color: Colors.white)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _showDriverNotArrivedModal(order, isPickup),
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 15), side: const BorderSide(color: Colors.red)),
                    child: Text('السائق لم يصل بعد !', style: GoogleFonts.almarai(color: Colors.red, fontSize: 13)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFinalConfirmationButton(Map<String, dynamic> order) {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 20)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('أنهى السائق العمل', style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 15),
            ElevatedButton(
              onPressed: () => _showCompletionConfirmationDialog(order),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text('تأكيد استلام الطلب النهائي', style: GoogleFonts.almarai(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmStartLoading() async {
    await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).update({
      'status': 'loading',
      'loadingStartTime': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _confirmStartUnloading() async {
    await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).update({
      'status': 'unloading',
      'unloadingStartTime': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  void _showDriverNotArrivedModal(Map<String, dynamic> order, bool isPickup) {
    final String driverPhone = order['driverPhone']?.toString() ?? '';
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('تواصل مع السائق', style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildContactCircle(Icons.phone, 'اتصال', Colors.green, () => _makePhoneCall(driverPhone)),
                _buildContactCircle(Icons.message, 'واتساب', Colors.blue, () => _openWhatsApp(driverPhone)),
              ],
            ),
            const SizedBox(height: 30),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                isPickup ? _confirmStartLoading() : _confirmStartUnloading();
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1A237E), minimumSize: const Size(double.infinity, 50)),
              child: Text(isPickup ? 'تأكيد الوصول وبدء التحميل' : 'تأكيد الوصول وبدء التنزيل', style: GoogleFonts.almarai(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContactCircle(IconData icon, String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 30),
          ),
          const SizedBox(height: 8),
          Text(label, style: GoogleFonts.almarai(fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildDriverInfoCard(Map<String, dynamic> order) {
    final driverId = order['driverId'];
    if (driverId == null) return const SizedBox.shrink();

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('drivers').doc(driverId).snapshots(),
        builder: (context, driverSnapshot) {
          final driverData = driverSnapshot.data?.data() as Map<String, dynamic>?;
          final driverName = driverData?['fullName'] ?? order['driverName'] ?? 'جاري التحميل...';
          final driverPhoto = driverData?['photoUrl'] ?? order['driverPhoto'];
          final tier = driverData?['tier']?.toString() ?? 'bronze'; 
          final String driverPhone = order['driverPhone']?.toString() ?? '';
          
          final plateDetails = driverData?['carPlateDetails'] as Map<String, dynamic>?;
          String plateDisplay = '---';
          if (plateDetails != null) {
            final arabic = plateDetails['arabic'] ?? '';
            final numbers = plateDetails['numbers'] ?? '';
            final english = plateDetails['english'] ?? '';
            plateDisplay = "$arabic | $numbers | $english";
          } else {
            plateDisplay = order['vehiclePlate']?.toString() ?? '---';
          }

          final status = order['status'];

          return Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 20)],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Stack(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: Colors.grey.shade200,
                          backgroundImage: driverPhoto != null ? NetworkImage(driverPhoto) : null,
                          child: driverPhoto == null ? const Icon(Icons.person, size: 30) : null,
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: _buildTierShield(tier),
                        ),
                      ],
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(driverName, style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 16)),
                          Text('رقم اللوحة: $plateDisplay', style: GoogleFonts.almarai(fontSize: 12, color: Colors.grey)),
                        ],
                      ),
                    ),
                    IconButton(onPressed: () => _makePhoneCall(driverPhone), icon: const Icon(Icons.phone, color: Colors.green)),
                    IconButton(onPressed: () => _openWhatsApp(driverPhone), icon: const Icon(Icons.message, color: Colors.blue)),
                  ],
                ),
                const Divider(height: 30),
                if (status == 'loading' || status == 'unloading') ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    width: double.infinity,
                    decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                    child: Center(
                      child: Text(
                        status == 'loading' ? 'الحالة: قيد التحميل...' : 'الحالة: قيد التنزيل...',
                        style: GoogleFonts.almarai(color: Colors.orange, fontWeight: FontWeight.bold),
                      ),
                    ),
                  )
                ] else ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildInfoItem('المسافة المتبقية', '${(order['remainingDistanceKm'] as num?)?.toDouble().toStringAsFixed(1) ?? '--'} كم'),
                      _buildInfoItem('وقت الوصول المتوقع', '${order['etaMinutes'] ?? '--'} دقيقة'),
                    ],
                  ),
                ]
              ],
            ),
          );
        }
      ),
    );
  }

  Widget _buildTierShield(String tier) {
    Color color;
    switch (tier.toLowerCase()) {
      case 'gold': color = Colors.amber; break;
      case 'silver': color = Colors.grey[400]!; break;
      default: color = Colors.brown[300]!;
    }
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: color, width: 2)),
      child: Icon(Icons.shield, color: color, size: 14),
    );
  }

  Widget _buildInfoItem(String label, String value) {
    return Column(
      children: [
        Text(label, style: GoogleFonts.almarai(fontSize: 12, color: Colors.grey)),
        Text(value, style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 16, color: const Color(0xFF1A237E))),
      ],
    );
  }

  Widget _getStatusIcon(String status) {
    switch (status) {
      case 'on_way': return const Icon(Icons.local_shipping, color: Colors.blue, size: 40);
      case 'driver_arrived': return const Icon(Icons.location_on, color: Colors.green, size: 40);
      case 'loading': return const Icon(Icons.hourglass_bottom, color: Colors.orange, size: 40);
      case 'at_dropoff': return const Icon(Icons.location_city, color: Colors.indigo, size: 40);
      case 'unloading': return const Icon(Icons.hourglass_top, color: Colors.deepOrange, size: 40);
      default: return const Icon(Icons.info, color: Colors.grey, size: 40);
    }
  }

  String _getStatusText(String status, int currentPointIndex, int pickupCount) {
    int safeIdx = currentPointIndex < 0 ? 0 : currentPointIndex;
    int safePickupCount = pickupCount < 0 ? 0 : pickupCount;

    if (status == 'on_way' || status == 'accepted') {
      if (safePickupCount > 0 && safeIdx < safePickupCount) {
        return 'السائق في طريقه لموقع التحميل (${safeIdx + 1})';
      } else {
        int displayIdx = (safeIdx >= safePickupCount) ? (safeIdx - safePickupCount + 1) : 1;
        return 'السائق في طريقه لموقع التنزيل ($displayIdx)';
      }
    }
    switch (status) {
      case 'driver_arrived':
        return 'وصل السائق لموقع التحميل (${safeIdx + 1})';
      case 'loading':
        return 'جاري التحميل في الموقع (${safeIdx + 1})';
      case 'at_dropoff':
        int displayIdx = (safeIdx >= safePickupCount) ? (safeIdx - safePickupCount + 1) : 1;
        return 'وصل السائق لموقع التنزيل ($displayIdx)';
      case 'unloading':
        int displayIdx = (safeIdx >= safePickupCount) ? (safeIdx - safePickupCount + 1) : 1;
        return 'جاري الآن تنزيل الحمولة ($displayIdx)';
      case 'driver_completed':
        return 'بانتظار تأكيدك النهائي';
      default:
        return 'جاري المتابعة';
    }
  }

  String _getStatusDesc(String status, int currentPointIndex, int pickupCount) {
    int safeIdx = currentPointIndex < 0 ? 0 : currentPointIndex;
    int safePickupCount = pickupCount < 0 ? 0 : pickupCount;

    if (status == 'on_way' || status == 'accepted') {
      if (safePickupCount > 0 && safeIdx < safePickupCount) {
        return 'السائق يتوجه الآن لموقع التحميل رقم ${safeIdx + 1}';
      } else {
        int displayIdx = (safeIdx >= safePickupCount) ? (safeIdx - safePickupCount + 1) : 1;
        return 'تم تحميل كافة النقاط، السائق يتوجه لموقع التنزيل رقم $displayIdx';
      }
    }
    switch (status) {
      case 'driver_arrived':
        return 'السائق متواجد الآن عند موقع التحميل المحدد.';
      case 'loading':
        return 'يتم الآن وضع الأغراض في المركبة بنجاح.';
      case 'at_dropoff':
        return 'وصل السائق لوجهة التنزيل، يرجى الاستلام.';
      case 'unloading':
        return 'بدأ السائق في عملية إفراغ الشحنة الآن.';
      case 'driver_completed':
        return 'يرجى مراجعة الطلب وتأكيد الاستلام.';
      default:
        return 'تتم متابعة مسار الرحلة لحظياً.';
    }
  }

  Widget _buildCancelledView(Map<String, dynamic> order) {
    final cancelledBy = order['cancelledBy'];
    final photoUrl = order['cancellationPhotoUrl'];
    final reason = order['cancellationReason'];
    String title = 'تم إلغاء الطلب';
    String message = 'عذراً، تم إلغاء طلبك.';
    if (cancelledBy == 'driver') {
      title = 'تم الإلغاء من قبل السائق';
      message = reason ?? 'قام السائق بإلغاء الطلب. يرجى مراجعة السبب أو التواصل مع الدعم الفني.';
    } else if (cancelledBy == 'admin' || cancelledBy == 'management') {
      title = 'تم الإلغاء من قبل الإدارة';
      message = reason ?? 'تم إلغاء طلبك من قبل إدارة التطبيق. لمزيد من التفاصيل يرجى التواصل مع الدعم.';
    }
    return SingleChildScrollView(
      child: Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 40),
            const Icon(Icons.cancel_outlined, color: Colors.red, size: 80),
            const SizedBox(height: 24),
            Text(title, style: GoogleFonts.almarai(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.red)),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center, style: GoogleFonts.almarai(fontSize: 16, height: 1.6)),
            if (photoUrl != null && photoUrl.toString().isNotEmpty) ...[
              const SizedBox(height: 30),
              Text('صورة توضيحية من السائق:', style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () => _showFullScreenImage(photoUrl.toString()),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: CachedNetworkImage(
                    imageUrl: photoUrl,
                    height: 300,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => const Center(child: CircularProgressIndicator()),
                    errorWidget: (context, url, error) => Container(
                      height: 100,
                      color: Colors.grey[200],
                      child: const Icon(Icons.broken_image, size: 50, color: Colors.grey),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 40),
            ElevatedButton(
              onPressed: () => context.go('/'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1A237E),
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text('العودة للرئيسية', style: GoogleFonts.almarai(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 12),
            if (cancelledBy == 'driver')
              TextButton(
                onPressed: () => context.push('/newOrder'),
                child: Text('طلب مركبة أخرى الآن', style: GoogleFonts.almarai(fontWeight: FontWeight.bold, color: Colors.orange, fontSize: 16)),
              ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
