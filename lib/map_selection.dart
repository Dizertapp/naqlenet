import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:provider/provider.dart';
import 'theme/app_theme.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'services/app_localizations.dart';
import 'services/language_provider.dart';

class LocationInfo {
  final LatLng coordinates;
  final String address;
  int floor;

  LocationInfo({
    required this.coordinates,
    required this.address,
    this.floor = 0,
  });
}

class MapSelectionWidget extends StatefulWidget {
  const MapSelectionWidget({super.key});

  static String routeName = 'MapSelection';
  static String routePath = '/mapSelection';

  @override
  State<MapSelectionWidget> createState() => _MapSelectionWidgetState();
}

class _MapSelectionWidgetState extends State<MapSelectionWidget> {
  LatLng _selectedLocation = const LatLng(24.7136, 46.6753); // Default: Riyadh
  String _addressName = "";
  GoogleMapController? _mapController;
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();
  
  List<dynamic> _placePredictions = [];
  final String _googleApiKey = "AIzaSyC0Hc2xyUnr7J3_hh3RSCiz2ib2TTRfpFI";
  
  final double _mapBottomPadding = 120.0;

  @override
  void initState() {
    super.initState();
    _determinePosition();
  }

  Future<void> _determinePosition() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }
    }

    Position? lastKnown = await Geolocator.getLastKnownPosition();
    if (lastKnown != null && mounted) {
      _updateLocation(LatLng(lastKnown.latitude, lastKnown.longitude), isInitial: true);
    }

    Position position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.best,
    );
    _updateLocation(LatLng(position.latitude, position.longitude), isInitial: true);
  }

  Future<void> _updateLocation(LatLng target, {bool isInitial = false}) async {
    final tr = AppLocalizations.of(context)!.translate;
    setState(() {
      _selectedLocation = target;
      if (isInitial) _isLoading = false;
      if (_addressName.isEmpty) _addressName = tr('fetching_address');
    });

    if (isInitial) {
      _mapController?.animateCamera(CameraUpdate.newCameraPosition(CameraPosition(target: target, zoom: 16)));
    }

    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(target.latitude, target.longitude);
      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        setState(() {
          _addressName = "${place.street ?? ""}, ${place.subLocality ?? ""}, ${place.locality ?? ""}".replaceAll(", ,", ",").trim();
          if (_addressName.isEmpty || _addressName == ",") _addressName = tr('unspecified_location');
        });
      }
    } catch (e) {
      if (mounted) setState(() => _addressName = tr('error_fetching_address'));
    }
  }

  Future<void> _searchPlace(String query) async {
    if (query.isEmpty) return;
    FocusScope.of(context).unfocus();
    if (_placePredictions.isNotEmpty) {
      _getPlaceDetails(_placePredictions[0]['place_id']);
      return;
    }
    try {
      List<Location> locations = await locationFromAddress(query);
      if (locations.isNotEmpty) {
        LatLng target = LatLng(locations[0].latitude, locations[0].longitude);
        _mapController?.animateCamera(CameraUpdate.newLatLng(target));
        _updateLocation(target);
        setState(() => _placePredictions = []);
      }
    } catch (e) {
      final tr = AppLocalizations.of(context)!.translate;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('location_not_found'))));
    }
  }

  Future<void> _getAutocomplete(String input) async {
    if (input.isEmpty) {
      setState(() => _placePredictions = []);
      return;
    }
    final lp = Provider.of<LanguageProvider>(context, listen: false);
    final lang = lp.appLocale.languageCode;
    final url = "https://maps.googleapis.com/maps/api/place/autocomplete/json?input=$input&key=$_googleApiKey&language=$lang&components=country:sa";
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        setState(() {
          _placePredictions = json.decode(response.body)['predictions'];
        });
      }
    } catch (e) {
      debugPrint("Autocomplete error: $e");
    }
  }

  Future<void> _getPlaceDetails(String placeId) async {
    final url = "https://maps.googleapis.com/maps/api/place/details/json?place_id=$placeId&key=$_googleApiKey";
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final details = json.decode(response.body)['result'];
        final lat = details['geometry']['location']['lat'];
        final lng = details['geometry']['location']['lng'];
        LatLng target = LatLng(lat, lng);
        _mapController?.animateCamera(CameraUpdate.newLatLng(target));
        _updateLocation(target);
        setState(() {
          _placePredictions = [];
          _searchController.text = details['formatted_address'];
        });
        FocusScope.of(context).unfocus();
      }
    } catch (e) {
      debugPrint("Place details error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final lp = Provider.of<LanguageProvider>(context);
    final isArabic = lp.appLocale.languageCode == 'ar';
    final tr = AppLocalizations.of(context)!.translate;

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            _isLoading 
              ? const Center(child: CircularProgressIndicator())
              : GoogleMap(
                  initialCameraPosition: CameraPosition(target: _selectedLocation, zoom: 16),
                  onMapCreated: (controller) => _mapController = controller,
                  onCameraMove: (position) => _selectedLocation = position.target,
                  onCameraIdle: () => _updateLocation(_selectedLocation),
                  myLocationEnabled: true,
                  myLocationButtonEnabled: false,
                  padding: EdgeInsets.only(bottom: _mapBottomPadding),
                ),
            
            Positioned(
              top: 50,
              left: 20,
              right: 15,
              child: Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10)],
                    ),
                    child: IconButton(
                      icon: Icon(isArabic ? Icons.arrow_back : Icons.arrow_back_ios, color: AppTheme.primaryColor),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10)]),
                          child: TextField(
                            controller: _searchController,
                            onChanged: _getAutocomplete,
                            onSubmitted: _searchPlace,
                            decoration: InputDecoration(
                              hintText: tr('search_location'), 
                              border: InputBorder.none, 
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.search),
                                onPressed: () => _searchPlace(_searchController.text),
                              ),
                            ),
                          ),
                        ),
                        if (_placePredictions.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            constraints: const BoxConstraints(maxHeight: 250),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 5)]),
                            child: ListView.builder(
                              padding: EdgeInsets.zero,
                              shrinkWrap: true,
                              itemCount: _placePredictions.length,
                              itemBuilder: (context, index) {
                                return ListTile(
                                  leading: const Icon(Icons.location_on, color: Colors.grey),
                                  title: Text(_placePredictions[index]['description'], style: GoogleFonts.almarai(fontSize: 13)),
                                  onTap: () => _getPlaceDetails(_placePredictions[index]['place_id']),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Positioned(
              bottom: 180,
              right: 20,
              child: FloatingActionButton(
                backgroundColor: Colors.white,
                onPressed: _determinePosition,
                child: const Icon(Icons.my_location, color: AppTheme.primaryColor),
              ),
            ),

            if (!_isLoading)
              Align(
                alignment: Alignment.center,
                child: Transform.translate(
                  offset: Offset(0, -(_mapBottomPadding / 2) - 25),
                  child: const Icon(Icons.location_on, color: AppTheme.accentColor, size: 50),
                ),
              ),
              
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.map, color: AppTheme.primaryColor),
                        const SizedBox(width: 8),
                        Expanded(child: Text(_addressName, style: GoogleFonts.almarai(fontSize: 14, fontWeight: FontWeight.w600), maxLines: 2)),
                      ],
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () => context.pop(LocationInfo(coordinates: _selectedLocation, address: _addressName)),
                      style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, minimumSize: const Size(double.infinity, 56), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                      child: Text(tr('confirm_location'), style: GoogleFonts.almarai(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
