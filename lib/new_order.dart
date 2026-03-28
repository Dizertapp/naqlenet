import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'theme/app_theme.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'map_selection.dart';
import 'order_summary.dart';
import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'services/app_localizations.dart';
import 'services/language_provider.dart';

enum TransportType { intraCity, interCity }

class NewOrderWidget extends StatefulWidget {
  const NewOrderWidget({super.key});

  static String routeName = 'NewOrder';
  static String routePath = '/newOrder';

  @override
  State<NewOrderWidget> createState() => _NewOrderWidgetState();
}

class _NewOrderWidgetState extends State<NewOrderWidget> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  TransportType _selectedTransportType = TransportType.intraCity;
  List<LocationInfo?> _pickupLocations = [null];
  List<LocationInfo?> _dropoffLocations = [null];

  final TextEditingController _cargoDescriptionController = TextEditingController();
  final List<TextEditingController> _pickupDescControllers = [TextEditingController()];
  final List<TextEditingController> _dropoffDescControllers = [TextEditingController()];
  final List<File?> _pickupImages = [null];
  final List<File?> _dropoffImages = [null];

  String? _selectedVehicleId;
  num _selectedVehicleBasePrice = 0;
  
  List<File> _cargoImages = [];
  final ImagePicker _picker = ImagePicker();

  Map<String, int> _serviceCounts = {};
  
  double _totalDistance = 0.0;
  String _estimatedDurationText = "";
  int _durationInTrafficSeconds = 0;
  int _normalDurationSeconds = 0;
  bool _isCalculating = false;

  final String _googleApiKey = "AIzaSyC0Hc2xyUnr7J3_hh3RSCiz2ib2TTRfpFI";

  GoogleMapController? _mapController;
  Set<Marker> _markers = {};
  Set<Polyline> _polylines = {};
  Timer? _metricsTimer;

  @override
  void initState() {
    super.initState();
    _startMetricsTimer();
  }

  @override
  void dispose() {
    _metricsTimer?.cancel();
    _cargoDescriptionController.dispose();
    for (var c in _pickupDescControllers) {
      c.dispose();
    }
    for (var c in _dropoffDescControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _startMetricsTimer() {
    _metricsTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (mounted && _pickupLocations.any((l) => l != null) && _dropoffLocations.any((l) => l != null)) {
        _calculateRealMetrics();
      }
    });
  }

  int _calculateTotalPrice({
    required List<QueryDocumentSnapshot> services,
    required double inCityKmPrice,
    required double outCityKmPrice,
    required int outCityBaseFee,
    required int additionalPickupFee,
    required int additionalDropoffFee,
  }) {
    double total = _selectedVehicleBasePrice.toDouble();
    double currentPricePerKm = (_selectedTransportType == TransportType.intraCity) ? inCityKmPrice : outCityKmPrice;
    total += (_totalDistance * currentPricePerKm);
    
    if (_selectedTransportType == TransportType.interCity) {
      total += outCityBaseFee;
    }

    int extraPickups = _pickupLocations.length - 1;
    if (extraPickups > 0) total += extraPickups * additionalPickupFee;

    int extraDropoffs = _dropoffLocations.length - 1;
    if (extraDropoffs > 0) total += extraDropoffs * additionalDropoffFee;

    for (var loc in _pickupLocations) {
      if (loc != null && loc.floor > 1) total += 50;
    }
    for (var loc in _dropoffLocations) {
      if (loc != null && loc.floor > 1) total += 50;
    }

    for (var service in services) {
      String id = service.id;
      final data = service.data() as Map<String, dynamic>;
      num price = data['price'] ?? 0;
      total += (_serviceCounts[id] ?? 0) * price.toDouble();
    }
    return total.round();
  }

  Future<void> _pickCargoImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.camera);
    if (image != null) {
      setState(() {
        _cargoImages.add(File(image.path));
      });
    }
  }

  Future<void> _pickLocationImage(bool isPickup, int index) async {
    final XFile? image = await _picker.pickImage(source: ImageSource.camera);
    if (image != null) {
      setState(() {
        if (isPickup) {
          _pickupImages[index] = File(image.path);
        } else {
          _dropoffImages[index] = File(image.path);
        }
      });
    }
  }

  Future<void> _calculateRealMetrics() async {
    List<LocationInfo> pickups = _pickupLocations.whereType<LocationInfo>().toList();
    List<LocationInfo> dropoffs = _dropoffLocations.whereType<LocationInfo>().toList();
    List<LocationInfo> allPoints = [...pickups, ...dropoffs];
    
    if (allPoints.length < 2) return;
    
    setState(() => _isCalculating = true);
    try {
      final origin = "${allPoints.first.coordinates.latitude},${allPoints.first.coordinates.longitude}";
      final destination = "${allPoints.last.coordinates.latitude},${allPoints.last.coordinates.longitude}";
      String waypoints = "";
      if (allPoints.length > 2) {
        waypoints = "&waypoints=" + allPoints.sublist(1, allPoints.length - 1)
            .map((l) => "${l.coordinates.latitude},${l.coordinates.longitude}")
            .join('|');
      }

      final url = "https://maps.googleapis.com/maps/api/directions/json?origin=$origin&destination=$destination$waypoints&departure_time=now&key=$_googleApiKey";
      final response = await http.get(Uri.parse(url));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'OK') {
          final route = data['routes'][0];
          final legs = route['legs'] as List;
          
          double totalKm = 0;
          int totalTrafficSec = 0;
          int totalNormalSec = 0;

          for (var leg in legs) {
            totalKm += (leg['distance']['value'] / 1000.0);
            totalNormalSec += leg['duration']['value'] as int;
            totalTrafficSec += (leg['duration_in_traffic'] != null) 
                ? leg['duration_in_traffic']['value'] as int 
                : leg['duration']['value'] as int;
          }

          final polylinePoints = _decodePolyline(route['overview_polyline']['points']);
          
          Set<Marker> newMarkers = {};
          final tr = AppLocalizations.of(context)!.translate;
          for (int i = 0; i < pickups.length; i++) {
            newMarkers.add(Marker(
              markerId: MarkerId('pickup_$i'),
              position: LatLng(pickups[i].coordinates.latitude, pickups[i].coordinates.longitude),
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
              infoWindow: InfoWindow(title: '${tr('pickup_point')} ${i+1}'),
            ));
          }
          for (int i = 0; i < dropoffs.length; i++) {
            newMarkers.add(Marker(
              markerId: MarkerId('dropoff_$i'),
              position: LatLng(dropoffs[i].coordinates.latitude, dropoffs[i].coordinates.longitude),
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
              infoWindow: InfoWindow(title: '${tr('dropoff_point')} ${i+1}'),
            ));
          }

          setState(() {
            _totalDistance = totalKm;
            _durationInTrafficSeconds = totalTrafficSec;
            _normalDurationSeconds = totalNormalSec;
            _estimatedDurationText = _formatDuration(totalTrafficSec);
            _polylines = {
              Polyline(
                polylineId: const PolylineId('route'),
                points: polylinePoints,
                color: AppTheme.primaryColor,
                width: 5,
              )
            };
            _markers = newMarkers;
            _isCalculating = false;
          });

          _fitBounds(polylinePoints);
        }
      }
    } catch (e) {
      setState(() => _isCalculating = false);
    }
  }

  String _formatDuration(int seconds) {
    final tr = AppLocalizations.of(context)!.translate;
    int minutes = (seconds / 60).round();
    if (minutes > 59) {
      int hours = minutes ~/ 60;
      int remainingMinutes = minutes % 60;
      return "$hours:${remainingMinutes.toString().padLeft(2, '0')} ${tr('hours')}";
    } else {
      return "$minutes ${tr('minutes')}";
    }
  }

  void _fitBounds(List<LatLng> points) {
    if (_mapController == null || points.isEmpty) return;
    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLng = points.first.longitude;
    double maxLng = points.first.longitude;
    for (var p in points) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
    _mapController!.animateCamera(
      CameraUpdate.newLatLngBounds(LatLngBounds(southwest: LatLng(minLat, minLng), northeast: LatLng(maxLat, maxLng)), 50),
    );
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

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);
    final isArabic = lp.appLocale.languageCode == 'ar';
    final tr = AppLocalizations.of(context)!.translate;

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: StreamBuilder<DocumentSnapshot>(
        stream: _firestore.collection('pricing_logic').doc('delivery_fees').snapshots(),
        builder: (context, configSnapshot) {
          return StreamBuilder<QuerySnapshot>(
            stream: _firestore.collection('additional_services').snapshots(),
            builder: (context, serviceSnapshot) {
              return StreamBuilder<QuerySnapshot>(
                stream: _firestore.collection('vehicle_types').orderBy('base_price', descending: false).snapshots(),
                builder: (context, vehicleSnapshot) {
                  if (!configSnapshot.hasData || !serviceSnapshot.hasData || !vehicleSnapshot.hasData) {
                    return const Scaffold(body: Center(child: CircularProgressIndicator()));
                  }
                  final configData = configSnapshot.data!.data() as Map<String, dynamic>? ?? {};
                  double inCityKmPrice = (configData['in_city_km_price'] ?? 5.0).toDouble();
                  double outCityKmPrice = (configData['out_city_km_price'] ?? 8.0).toDouble();
                  int outCityBaseFee = (configData['out_city_base_fee'] ?? 100).toInt();
                  int additionalPickupFee = (configData['additional_pickup_fee'] ?? 50).toInt();
                  int additionalDropoffFee = (configData['additional_dropoff_fee'] ?? 50).toInt();
                  int commissionRate = (configData['commission_rate'] ?? 10).toInt();

                  final services = serviceSnapshot.data!.docs;
                  final vehicles = vehicleSnapshot.data!.docs;
                  
                  int finalPrice = _calculateTotalPrice(
                    services: services, 
                    inCityKmPrice: inCityKmPrice, 
                    outCityKmPrice: outCityKmPrice, 
                    outCityBaseFee: outCityBaseFee,
                    additionalPickupFee: additionalPickupFee,
                    additionalDropoffFee: additionalDropoffFee,
                  );

                  bool isComplete = _selectedVehicleId != null && 
                                   _pickupLocations.every((l) => l != null) && 
                                   _dropoffLocations.every((l) => l != null) &&
                                   _cargoImages.isNotEmpty;

                  return Scaffold(
                    backgroundColor: Colors.white,
                    appBar: AppBar(
                      backgroundColor: AppTheme.primaryColor,
                      title: Text(tr('new_order'), style: GoogleFonts.almarai(color: Colors.white, fontWeight: FontWeight.bold)),
                      centerTitle: true,
                    ),
                    body: SafeArea(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
                        child: Column(
                          children: [
                            _buildTransportTypeToggle(tr),
                            const SizedBox(height: 20),
                            _buildCargoDescriptionSection(tr),
                            const SizedBox(height: 16),
                            _buildDynamicLocationSection(tr('pickup_point'), _pickupLocations, true, tr),
                            const SizedBox(height: 16),
                            _buildDynamicLocationSection(tr('dropoff_point'), _dropoffLocations, false, tr),
                            const SizedBox(height: 16),
                            _buildMiniMap(),
                            if (_totalDistance > 0) _buildMetricsDisplay(tr),
                            const SizedBox(height: 16),
                            _buildVehicleSelection(vehicles, lp.appLocale.languageCode, tr),
                            const SizedBox(height: 16),
                            _buildPhotoUploadSection(tr),
                            const SizedBox(height: 16),
                            _buildServicesSection(services, lp.appLocale.languageCode, tr),
                          ],
                        ),
                      ),
                    ),
                    bottomSheet: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -5))],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isComplete)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(tr('estimated_total'), style: GoogleFonts.almarai(fontSize: 16, fontWeight: FontWeight.bold)),
                                Text('$finalPrice ${tr('currency')}', style: GoogleFonts.almarai(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
                              ],
                            ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: isComplete ? () {
                              final vehicleDoc = vehicles.firstWhere((v) => v.id == _selectedVehicleId);
                              final vehicleData = vehicleDoc.data() as Map<String, dynamic>;
                              
                              List<Map<String, dynamic>> selectedServicesData = [];
                              _serviceCounts.forEach((id, count) {
                                if (count > 0) {
                                  final sDoc = services.firstWhere((doc) => doc.id == id);
                                  final sData = sDoc.data() as Map<String, dynamic>;
                                  selectedServicesData.add({
                                    'name': lp.appLocale.languageCode == 'en' ? (sData['nameEn'] ?? sData['name']) : sData['name'],
                                    'price': (sData['price'] as num).toDouble(),
                                    'count': count,
                                  });
                                }
                              });

                              context.push(OrderSummaryWidget.routePath, extra: {
                                'cargoImages': _cargoImages,
                                'vehicleName': vehicleData['name'] ?? '',
                                'vehicleNameEn': vehicleData['nameEn'] ?? '',
                                'vehicleBasePrice': _selectedVehicleBasePrice,
                                'pickupLocations': _pickupLocations.whereType<LocationInfo>().toList(),
                                'dropoffLocations': _dropoffLocations.whereType<LocationInfo>().toList(),
                                'distanceKm': _totalDistance,
                                'durationText': _estimatedDurationText,
                                'totalPrice': finalPrice,
                                'selectedServices': selectedServicesData,
                                'transportType': _selectedTransportType == TransportType.intraCity ? 'internal' : 'external',
                                'cargoDescription': _cargoDescriptionController.text,
                                'pickupDescs': _pickupDescControllers.map((c) => c.text).toList(),
                                'dropoffDescs': _dropoffDescControllers.map((c) => c.text).toList(),
                                'pickupImages': _pickupImages,
                                'dropoffImages': _dropoffImages,
                                'commissionRate': commissionRate,
                              });
                            } : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isComplete ? AppTheme.accentColor : Colors.grey.shade400,
                              minimumSize: const Size(double.infinity, 56),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: Text(tr('continue'), style: GoogleFonts.almarai(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildCargoDescriptionSection(Function(String) tr) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppTheme.primaryBackground, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('cargo_description'), style: GoogleFonts.almarai(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextField(
            controller: _cargoDescriptionController,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: tr('cargo_hint'),
              hintStyle: GoogleFonts.almarai(fontSize: 12, color: Colors.grey),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniMap() {
    if (_pickupLocations.every((l) => l == null) && _dropoffLocations.every((l) => l == null)) {
      return const SizedBox.shrink();
    }
    return Container(
      height: 200,
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: GoogleMap(
          initialCameraPosition: const CameraPosition(target: LatLng(24.7136, 46.6753), zoom: 10),
          onMapCreated: (controller) => _mapController = controller,
          markers: _markers,
          polylines: _polylines,
          myLocationButtonEnabled: false,
          zoomControlsEnabled: false,
        ),
      ),
    );
  }

  Widget _buildTransportTypeToggle(Function(String) tr) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(color: AppTheme.primaryBackground, borderRadius: BorderRadius.circular(12)),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          Expanded(child: _buildToggleButton(title: tr('intra_city'), isSelected: _selectedTransportType == TransportType.intraCity, onTap: () => setState(() => _selectedTransportType = TransportType.intraCity))),
          Expanded(child: _buildToggleButton(title: tr('inter_city'), isSelected: _selectedTransportType == TransportType.interCity, onTap: () => setState(() => _selectedTransportType = TransportType.interCity))),
        ],
      ),
    );
  }

  Widget _buildToggleButton({required String title, required bool isSelected, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(color: isSelected ? AppTheme.primaryColor : Colors.transparent, borderRadius: BorderRadius.circular(10)),
        child: Text(title, textAlign: TextAlign.center, style: GoogleFonts.almarai(color: isSelected ? Colors.white : AppTheme.secondaryText, fontWeight: FontWeight.bold, fontSize: 14)),
      ),
    );
  }

  Widget _buildVehicleSelection(List<QueryDocumentSnapshot> vehicles, String lang, Function(String) tr) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppTheme.primaryBackground, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('vehicle_type'), style: GoogleFonts.almarai(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.85,
            ),
            itemCount: vehicles.length,
            itemBuilder: (context, index) {
              final v = vehicles[index];
              final data = v.data() as Map<String, dynamic>;
              final bool isSelected = _selectedVehicleId == v.id;
              final name = lang == 'en' ? (data['nameEn'] ?? data['name']) : data['name'];
              
              return InkWell(
                onTap: () {
                  setState(() {
                    _selectedVehicleId = v.id;
                    _selectedVehicleBasePrice = data['base_price'] ?? 0;
                  });
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? AppTheme.primaryColor : Colors.transparent,
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 5,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Image.network(
                            data['icon'] ?? '',
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) => 
                              const Icon(Icons.local_shipping, size: 40, color: Colors.grey),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          name,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.almarai(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? AppTheme.primaryColor : Colors.black87,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "${data['base_price']} ${tr('currency')}",
                        style: GoogleFonts.almarai(
                          fontSize: 12,
                          color: AppTheme.secondaryText,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoUploadSection(Function(String) tr) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppTheme.primaryBackground, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('cargo_photo_title'), style: GoogleFonts.almarai(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(
            tr('cargo_photo_note'),
            style: GoogleFonts.almarai(fontSize: 12, color: Colors.red, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 100,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _cargoImages.length + 1,
              itemBuilder: (context, index) {
                if (index == _cargoImages.length) {
                  return InkWell(
                    onTap: _pickCargoImage,
                    child: Container(
                      width: 100,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.grey.shade300)),
                      child: const Icon(Icons.add_a_photo, color: AppTheme.primaryColor),
                    ),
                  );
                }
                return Stack(
                  children: [
                    Container(
                      width: 100,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), image: DecorationImage(image: FileImage(_cargoImages[index]), fit: BoxFit.cover)),
                    ),
                    Positioned(
                      top: 0,
                      left: 8,
                      child: InkWell(
                        onTap: () => setState(() => _cargoImages.removeAt(index)),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                          child: const Icon(Icons.close, color: Colors.white, size: 16),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServicesSection(List<QueryDocumentSnapshot> services, String lang, Function(String) tr) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppTheme.primaryBackground, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('additional_services'), style: GoogleFonts.almarai(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          ...services.map((s) {
            final data = s.data() as Map<String, dynamic>;
            final name = lang == 'en' ? (data['nameEn'] ?? data['name']) : data['name'];
            return _buildServiceRow(s.id, name, (data['price'] ?? 0).toInt(), tr);
          }),
        ],
      ),
    );
  }

  Widget _buildServiceRow(String id, String name, int price, Function(String) tr) {
    int count = _serviceCounts[id] ?? 0;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text(name, style: GoogleFonts.almarai())),
            Row(children: [
              Text('$price ${tr('currency')}', style: GoogleFonts.almarai(color: AppTheme.primaryColor, fontWeight: FontWeight.bold)),
              const SizedBox(width: 12),
              IconButton(icon: const Icon(Icons.remove), onPressed: () => setState(() => _serviceCounts[id] = count > 0 ? count - 1 : 0)),
              Text('$count', style: GoogleFonts.almarai(fontWeight: FontWeight.bold)),
              IconButton(icon: const Icon(Icons.add), onPressed: () => setState(() => _serviceCounts[id] = count + 1)),
            ]),
          ],
        ),
        const Divider(),
      ],
    );
  }

  Widget _buildDynamicLocationSection(String title, List<LocationInfo?> locations, bool isPickup, Function(String) tr) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppTheme.primaryBackground, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: GoogleFonts.almarai(fontSize: 18, fontWeight: FontWeight.bold)),
          ...locations.asMap().entries.map((entry) {
            int idx = entry.key;
            LocationInfo? loc = entry.value;
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final result = await context.push(MapSelectionWidget.routePath);
                            if (result != null && result is LocationInfo) {
                              setState(() => isPickup ? _pickupLocations[idx] = result : _dropoffLocations[idx] = result);
                              await _calculateRealMetrics();
                            }
                          },
                          child: Container(
                            height: 60,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                            child: Row(children: [
                              Icon(Icons.location_on, color: loc != null ? (isPickup ? Colors.blue : Colors.orange) : Colors.grey),
                              const SizedBox(width: 8),
                              Expanded(child: Text(loc?.address ?? tr('select_on_map'), style: GoogleFonts.almarai(), overflow: TextOverflow.ellipsis)),
                            ]),
                          ),
                        ),
                      ),
                      if (locations.length > 1) IconButton(icon: const Icon(Icons.remove_circle, color: Colors.red), onPressed: () => setState(() {
                        locations.removeAt(idx);
                        if (isPickup) {
                          _pickupDescControllers.removeAt(idx);
                          _pickupImages.removeAt(idx);
                        } else {
                          _dropoffDescControllers.removeAt(idx);
                          _dropoffImages.removeAt(idx);
                        }
                        _calculateRealMetrics();
                      })),
                    ],
                  ),
                  if (loc != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: isPickup ? _pickupDescControllers[idx] : _dropoffDescControllers[idx],
                            decoration: InputDecoration(
                              hintText: tr('additional_description'),
                              hintStyle: GoogleFonts.almarai(fontSize: 12, color: Colors.grey),
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        InkWell(
                          onTap: () => _pickLocationImage(isPickup, idx),
                          child: Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              image: (isPickup ? _pickupImages[idx] : _dropoffImages[idx]) != null 
                                ? DecorationImage(image: FileImage(isPickup ? _pickupImages[idx]! : _dropoffImages[idx]!), fit: BoxFit.cover)
                                : null
                            ),
                            child: (isPickup ? _pickupImages[idx] : _dropoffImages[idx]) == null 
                              ? const Icon(Icons.camera_alt, color: Colors.grey)
                              : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildFloorCounter(loc, (newFloor) {
                      setState(() {
                        loc.floor = newFloor;
                      });
                    }, tr),
                  ]
                ],
              ),
            );
          }).toList(),
          TextButton.icon(
            onPressed: () => setState(() {
              locations.add(null);
              if (isPickup) {
                _pickupDescControllers.add(TextEditingController());
                _pickupImages.add(null);
              } else {
                _dropoffDescControllers.add(TextEditingController());
                _dropoffImages.add(null);
              }
            }),
            icon: const Icon(Icons.add, color: AppTheme.primaryColor), 
            label: Text(tr('add_extra_point'), style: GoogleFonts.almarai(color: AppTheme.primaryColor, fontWeight: FontWeight.bold))
          ),
        ],
      ),
    );
  }

  Widget _buildFloorCounter(LocationInfo location, Function(int) onFloorChanged, Function(String) tr) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(Icons.layers, size: 20, color: Colors.grey),
              const SizedBox(width: 8),
              Text(tr('floor'), style: GoogleFonts.almarai(fontSize: 14)),
            ],
          ),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
                onPressed: location.floor > 0 ? () => onFloorChanged(location.floor - 1) : null,
              ),
              Container(
                constraints: const BoxConstraints(minWidth: 50),
                alignment: Alignment.center,
                child: Text(
                  location.floor == 0 ? tr('ground_floor') : '${location.floor}',
                  style: GoogleFonts.almarai(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline, color: Colors.green),
                onPressed: () => onFloorChanged(location.floor + 1),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsDisplay(Function(String) tr) {
    Color trafficColor = Colors.blue;
    String trafficStatus = tr('normal_traffic');
    if (_durationInTrafficSeconds > _normalDurationSeconds * 1.5) {
      trafficColor = Colors.red;
      trafficStatus = tr('heavy_traffic');
    } else if (_durationInTrafficSeconds > _normalDurationSeconds * 1.2) {
      trafficColor = Colors.orange;
      trafficStatus = tr('moderate_traffic');
    }
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: trafficColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12), border: Border.all(color: trafficColor.withOpacity(0.3))),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Column(children: [const Icon(Icons.straighten), Text('${_totalDistance.toStringAsFixed(1)} ${tr('currency').contains('SAR') ? 'km' : 'كم'}', style: GoogleFonts.almarai(fontWeight: FontWeight.bold))]),
              Column(children: [const Icon(Icons.access_time), Text(_estimatedDurationText, style: GoogleFonts.almarai(fontWeight: FontWeight.bold))]),
            ],
          ),
          const SizedBox(height: 8),
          Text(trafficStatus, style: GoogleFonts.almarai(color: trafficColor, fontWeight: FontWeight.bold, fontSize: 12)),
        ],
      ),
    );
  }
}
