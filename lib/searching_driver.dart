import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'map_selection.dart';
import 'home_page.dart';
import 'services/app_localizations.dart';
import 'services/language_provider.dart';

class SearchingDriverWidget extends StatefulWidget {
  final List<LocationInfo> pickupLocations;
  final String orderId;

  const SearchingDriverWidget({
    super.key,
    required this.pickupLocations,
    required this.orderId,
  });

  static String routeName = 'SearchingDriver';
  static String routePath = '/searchingDriver/:orderId';

  @override
  State<SearchingDriverWidget> createState() => _SearchingDriverWidgetState();
}

class _SearchingDriverWidgetState extends State<SearchingDriverWidget> with TickerProviderStateMixin {
  late AnimationController _rotationController;
  GoogleMapController? _mapController;
  Timer? _searchTimer;
  int _secondsRemaining = 600;
  StreamSubscription? _orderSubscription;
  bool _initialized = false;
  double _currentSearchRadius = 5.0;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();

    _listenToOrder();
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
        final Timestamp? createdAt = data['createdAt'] as Timestamp?;

        if (status == 'cancelled') {
           _searchTimer?.cancel();
           if (mounted) {
             if (context.canPop()) {
               context.pop();
             } else {
               context.go(HomePageWidget.routePath);
             }
           }
           return;
        }

        if (createdAt != null && !_initialized) {
          final now = DateTime.now();
          final difference = now.difference(createdAt.toDate()).inSeconds;
          setState(() {
            _secondsRemaining = 600 - difference;
            if (_secondsRemaining < 0) _secondsRemaining = 0;
            _initialized = true;
          });
          _startTimer();
          _updateSearchRadius();
        }

        // تشخيص دقيق: الانتقال عند حالة 'accepted_by_driver' المؤكدة
        if (status == 'accepted_by_driver' || status == 'accepted') {
          _searchTimer?.cancel();
          if (mounted) {
            // استخدام context.go مع المسار الكامل لضمان إعادة بناء الصفحة
            context.go('/payment/${widget.orderId}');
          }
        }
      }
    });
  }

  void _startTimer() {
    _searchTimer?.cancel();
    _searchTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          if (_secondsRemaining > 0) {
            _secondsRemaining--;
            _updateSearchRadius();
          } else {
            _searchTimer?.cancel();
            _autoCancelOnTimeout();
          }
        });
      }
    });
  }

  Future<void> _autoCancelOnTimeout() async {
    try {
      await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).update({
        'status': 'cancelled',
        'cancelledBy': 'system_timeout',
        'cancellationReason': 'no_driver_found_timeout',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _showNoDriversModal();
    } catch (e) {
      debugPrint("Error auto-cancelling: $e");
    }
  }

  void _updateSearchRadius() {
    int elapsedSeconds = 600 - _secondsRemaining;
    double newRadius;

    if (elapsedSeconds <= 150) {
      newRadius = 5.0;
    } else if (elapsedSeconds <= 300) {
      newRadius = 10.0;
    } else if (elapsedSeconds <= 450) {
      newRadius = 15.0;
    } else {
      newRadius = 20.0;
    }

    if (newRadius != _currentSearchRadius) {
      setState(() {
        _currentSearchRadius = newRadius;
      });
      _updateOrderRadius(newRadius);
    }
  }

  Future<void> _updateOrderRadius(double radius) async {
    try {
      await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).update({
        'searchRadiusKm': radius,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint("Error updating search radius: $e");
    }
  }

  void _showNoDriversModal() {
    if (!mounted) return;
    final tr = AppLocalizations.of(context)!.translate;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.timer_off_outlined, color: Colors.red, size: 60),
            const SizedBox(height: 20),
            Text(
              tr('timeout_title'),
              textAlign: TextAlign.center,
              style: GoogleFonts.almarai(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _retrySearchExtended();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1A237E),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(tr('expand_search'), style: GoogleFonts.almarai(color: Colors.white, fontSize: 12)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go(HomePageWidget.routePath);
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    side: const BorderSide(color: Colors.red),
                  ),
                  child: Text(tr('close'), style: GoogleFonts.almarai(color: Colors.red, fontSize: 12)),
                ),
              ),
            ],
          )
        ],
      ),
    );
  }

  Future<void> _retrySearchExtended() async {
    setState(() {
      _secondsRemaining = 600;
      _currentSearchRadius = 45.0;
      _initialized = false;
    });
    await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).update({
      'status': 'new',
      'searchRadiusKm': 45.0,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _cancelOrder() async {
    try {
      await FirebaseFirestore.instance.collection('orders').doc(widget.orderId).update({
        'status': 'cancelled',
        'cancelledBy': 'user_manual',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(HomePageWidget.routePath);
        }
      }
    } catch (e) {
      debugPrint("Error cancelling order: $e");
      if (mounted) {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(HomePageWidget.routePath);
        }
      }
    }
  }

  @override
  void dispose() {
    _rotationController.dispose();
    _searchTimer?.cancel();
    _orderSubscription?.cancel();
    super.dispose();
  }

  String _formatDuration(int totalSeconds) {
    if (totalSeconds < 0) totalSeconds = 0;
    int minutes = totalSeconds ~/ 60;
    int seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);
    final isArabic = lp.appLocale.languageCode == 'ar';
    final tr = AppLocalizations.of(context)!.translate;

    LatLng center = widget.pickupLocations.isNotEmpty
        ? widget.pickupLocations.first.coordinates
        : const LatLng(24.7136, 46.6753);

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Stack(
          children: [
            GoogleMap(
              initialCameraPosition: CameraPosition(target: center, zoom: 15),
              onMapCreated: (controller) => _mapController = controller,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              circles: {
                Circle(
                  circleId: const CircleId('search_radius'),
                  center: center,
                  radius: _currentSearchRadius * 1000,
                  fillColor: const Color(0xFF1A237E).withOpacity(0.1),
                  strokeColor: const Color(0xFF1A237E),
                  strokeWidth: 2,
                ),
              },
            ),
            Container(color: Colors.black.withOpacity(0.1)),
            Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  RotationTransition(
                    turns: _rotationController,
                    child: Container(
                      width: 250,
                      height: 250,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: SweepGradient(
                          colors: [
                            const Color(0xFF1A237E).withOpacity(0.0),
                            const Color(0xFF1A237E).withOpacity(0.5),
                          ],
                          stops: const [0.75, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(color: Color(0xFF1A237E), shape: BoxShape.circle),
                    child: const Icon(Icons.location_on, color: Colors.white, size: 30),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 60,
              left: 20,
              right: 20,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A237E),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _formatDuration(_secondsRemaining),
                      style: GoogleFonts.almarai(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 20, offset: const Offset(0, 10))],
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF1A237E))),
                            const SizedBox(width: 15),
                            Expanded(
                              child: Text(
                                tr('searching_in_radius').replaceFirst('{radius}', _currentSearchRadius.toInt().toString()),
                                textAlign: TextAlign.center,
                                style: GoogleFonts.almarai(fontSize: 14, fontWeight: FontWeight.bold, color: const Color(0xFF1A237E)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          tr('expanding_search_radius'),
                          style: GoogleFonts.almarai(fontSize: 10, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              bottom: 40,
              left: 40,
              right: 40,
              child: ElevatedButton(
                onPressed: _cancelOrder,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade400,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                child: Text(tr('cancel_search_and_back'), style: GoogleFonts.almarai(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
