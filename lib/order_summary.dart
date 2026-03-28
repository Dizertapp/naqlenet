import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'map_selection.dart';
import 'theme/app_theme.dart';
import 'searching_driver.dart';
import 'services/app_localizations.dart';

class OrderSummaryWidget extends StatefulWidget {
  final List<File> cargoImages;
  final String vehicleName;
  final String vehicleNameEn;
  final num vehicleBasePrice;
  final List<LocationInfo> pickupLocations;
  final List<LocationInfo> dropoffLocations;
  final double distanceKm;
  final String durationText;
  final List<Map<String, dynamic>> selectedServices;
  final int totalPrice;
  final String transportType;
  final String cargoDescription;
  final List<String> pickupDescs;
  final List<String> dropoffDescs;
  final List<File?> pickupImages;
  final List<File?> dropoffImages;
  final int commissionRate;

  const OrderSummaryWidget({
    super.key,
    required this.cargoImages,
    required this.vehicleName,
    required this.vehicleNameEn,
    required this.vehicleBasePrice,
    required this.pickupLocations,
    required this.dropoffLocations,
    required this.distanceKm,
    required this.durationText,
    required this.selectedServices,
    required this.totalPrice,
    required this.transportType,
    required this.cargoDescription,
    required this.pickupDescs,
    required this.dropoffDescs,
    required this.pickupImages,
    required this.dropoffImages,
    required this.commissionRate,
  });

  static String routeName = 'OrderSummary';
  static String routePath = '/orderSummary';

  @override
  State<OrderSummaryWidget> createState() => _OrderSummaryWidgetState();
}

class _OrderSummaryWidgetState extends State<OrderSummaryWidget> {
  String _selectedPaymentMethod = 'cash';
  final TextEditingController _couponController = TextEditingController();
  bool _isSubmitting = false;

  double _kmRate = 0.0;
  double _outCityBaseFee = 0.0;
  double _additionalPickupFee = 0.0;
  double _additionalDropoffFee = 0.0;
  bool _isLoadingSettings = true;

  // Coupon related state
  double _discountAmount = 0.0;
  String? _appliedCouponCode;
  bool _isCouponApplied = false;
  bool _isValidatingCoupon = false;

  @override
  void initState() {
    super.initState();
    _fetchAdminSettings();
  }

  Future<void> _fetchAdminSettings() async {
    try {
      final doc = await FirebaseFirestore.instance.collection('pricing_logic').doc('delivery_fees').get();
      if (doc.exists) {
        final data = doc.data()!;
        setState(() {
          if (widget.transportType == 'external') {
            _kmRate = (data['out_city_km_price'] ?? 0.0).toDouble();
            _outCityBaseFee = (data['out_city_base_fee'] ?? 0.0).toDouble();
          } else {
            _kmRate = (data['in_city_km_price'] ?? 0.0).toDouble();
            _outCityBaseFee = 0.0;
          }
          _additionalPickupFee = (data['additional_pickup_fee'] ?? 0.0).toDouble();
          _additionalDropoffFee = (data['additional_dropoff_fee'] ?? 0.0).toDouble();
          _isLoadingSettings = false;
        });
      } else {
        setState(() => _isLoadingSettings = false);
      }
    } catch (e) {
      debugPrint("Error fetching admin settings: $e");
      setState(() => _isLoadingSettings = false);
    }
  }

  double get _kmCost => widget.distanceKm * _kmRate;

  double get _servicesTotal {
    double total = 0;
    for (var service in widget.selectedServices) {
      total += (service['price'] as num).toDouble() * (service['count'] as int);
    }
    return total;
  }

  double get _floorTotal {
    double total = 0;
    for (var loc in widget.pickupLocations) {
      if (loc.floor > 1) total += 50.0;
    }
    for (var loc in widget.dropoffLocations) {
      if (loc.floor > 1) total += 50.0;
    }
    return total;
  }

  double get _extraPointsTotal {
    double total = 0;
    int extraPickups = widget.pickupLocations.length - 1;
    if (extraPickups > 0) total += extraPickups * _additionalPickupFee;
    int extraDropoffs = widget.dropoffLocations.length - 1;
    if (extraDropoffs > 0) total += extraDropoffs * _additionalDropoffFee;
    return total;
  }

  double get _subtotal => widget.vehicleBasePrice.toDouble() + _kmCost + _servicesTotal + _floorTotal + _outCityBaseFee + _extraPointsTotal;
  double get _vatAmount => _subtotal * 0.15;
  double get _totalWithVat => _subtotal + _vatAmount;
  // ضمان أن الخصم لا يتجاوز المبلغ الإجمالي
  double get _finalTotal => max(0.0, _totalWithVat - _discountAmount);

  Future<void> _applyCoupon() async {
    final code = _couponController.text.trim().toUpperCase();
    if (code.isEmpty) return;

    setState(() => _isValidatingCoupon = true);

    try {
      final querySnapshot = await FirebaseFirestore.instance
          .collection('coupons')
          .where('code', isEqualTo: code)
          .limit(1)
          .get();

      if (querySnapshot.docs.isEmpty) {
        _showError(context.translate('invalid_coupon'));
        _resetCoupon();
        return;
      }

      final couponDoc = querySnapshot.docs.first;
      final data = couponDoc.data();

      // Validation
      final bool isActive = data['isActive'] ?? false;
      final Timestamp? expiryDate = data['expiryDate'];
      final int usageLimit = data['usageLimit'] ?? 0;
      final int usageCount = data['usageCount'] ?? 0;
      final double minOrderAmount = (data['minOrderAmount'] ?? 0.0).toDouble();

      if (!isActive) {
        _showError(context.translate('coupon_inactive'));
        _resetCoupon();
        return;
      }

      if (expiryDate != null && expiryDate.toDate().isBefore(DateTime.now())) {
        _showError(context.translate('coupon_expired'));
        _resetCoupon();
        return;
      }

      if (usageLimit > 0 && usageCount >= usageLimit) {
        _showError(context.translate('coupon_limit_reached'));
        _resetCoupon();
        return;
      }

      if (_subtotal < minOrderAmount) {
        _showError('${context.translate('min_order_error')} $minOrderAmount');
        _resetCoupon();
        return;
      }

      // Calculation (Coupon applied on Total With VAT)
      final String type = data['type'] ?? 'fixed';
      final double value = (data['value'] ?? 0.0).toDouble();
      double discount = 0.0;

      if (type == 'percentage') {
        discount = _totalWithVat * (value / 100);
      } else if (type == 'fixed') {
        discount = value;
      } else if (type == 'tax') {
        discount = _vatAmount;
      }

      setState(() {
        _discountAmount = discount;
        _appliedCouponCode = code;
        _isCouponApplied = true;
        _isValidatingCoupon = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.translate('coupon_applied_success')), backgroundColor: Colors.green),
      );

    } catch (e) {
      debugPrint("Error validating coupon: $e");
      _showError(context.translate('error_validating_coupon'));
      _resetCoupon();
    }
  }

  void _resetCoupon() {
    setState(() {
      _discountAmount = 0.0;
      _appliedCouponCode = null;
      _isCouponApplied = false;
      _isValidatingCoupon = false;
      _couponController.clear();
    });
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: Directionality.of(context),
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7F9),
        appBar: AppBar(
          backgroundColor: const Color(0xFF1A237E),
          elevation: 0,
          title: Text(
            context.translate('order_summary'),
            style: GoogleFonts.almarai(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
          ),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
        ),
        body: _isLoadingSettings 
            ? const Center(child: CircularProgressIndicator())
            : Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
              children: [
                _buildCargoInfoSection(),
                const SizedBox(height: 16),
                _buildTripDetailsCard(),
                const SizedBox(height: 16),
                _buildLocationsSection(),
                const SizedBox(height: 16),
                _buildDetailedInvoice(),
                const SizedBox(height: 16),
                _buildCouponSection(),
              ],
            ),
            if (_isSubmitting)
              Container(
                color: Colors.black.withOpacity(0.6),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 25),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryColor),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          context.translate('creating_order'),
                          style: GoogleFonts.almarai(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          context.translate('please_wait_upload'),
                          style: GoogleFonts.almarai(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            _buildStickyBottomButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildCargoInfoSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.translate('cargo_info'), style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 10),
            if (widget.cargoDescription.isNotEmpty) ...[
              Text(widget.cargoDescription, style: GoogleFonts.almarai(fontSize: 14, color: Colors.grey[800])),
              const SizedBox(height: 15),
            ],
            if (widget.cargoImages.isNotEmpty)
              SizedBox(
                height: 100,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: widget.cargoImages.length,
                  itemBuilder: (context, index) {
                    return Container(
                      width: 100,
                      margin: const EdgeInsets.only(left: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        image: DecorationImage(
                          image: FileImage(widget.cargoImages[index]),
                          fit: BoxFit.cover,
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTripDetailsCard() {
    final bool isEn = Localizations.localeOf(context).languageCode == 'en';
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.local_shipping, color: Color(0xFF1A237E), size: 28),
                    const SizedBox(width: 12),
                    Text(isEn ? widget.vehicleNameEn : widget.vehicleName, style: GoogleFonts.almarai(fontSize: 18, fontWeight: FontWeight.bold)),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: widget.transportType == 'internal' ? Colors.blue.withOpacity(0.1) : Colors.purple.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: widget.transportType == 'internal' ? Colors.blue : Colors.purple, width: 1),
                  ),
                  child: Text(
                    widget.transportType == 'internal' ? context.translate('intra_city') : context.translate('inter_city'),
                    style: GoogleFonts.almarai(
                      fontSize: 12, 
                      fontWeight: FontWeight.bold, 
                      color: widget.transportType == 'internal' ? Colors.blue : Colors.purple
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildMetricItem(Icons.straighten, context.translate('distance'), '${widget.distanceKm.toStringAsFixed(1)} ${context.translate('currency_km')}'),
                _buildMetricItem(Icons.access_time, context.translate('estimated_time'), widget.durationText),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricItem(IconData icon, String label, String value) {
    return Column(
      children: [
        Icon(icon, color: Colors.grey, size: 20),
        const SizedBox(height: 4),
        Text(label, style: GoogleFonts.almarai(color: Colors.grey, fontSize: 12)),
        Text(value, style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 14)),
      ],
    );
  }

  Widget _buildLocationsSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.translate('route_details'), style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 16),
            ...widget.pickupLocations.asMap().entries.map((e) => _buildLocationRow(
              e.value, 
              '${context.translate('pickup')} ${e.key + 1}', 
              Colors.blue,
              widget.pickupDescs[e.key],
              widget.pickupImages[e.key],
            )),
            ...widget.dropoffLocations.asMap().entries.map((e) => _buildLocationRow(
              e.value, 
              '${context.translate('dropoff')} ${e.key + 1}', 
              Colors.orange,
              widget.dropoffDescs[e.key],
              widget.dropoffImages[e.key],
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationRow(LocationInfo location, String label, Color color, String desc, File? image) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.location_on, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(label, style: GoogleFonts.almarai(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
                    InkWell(
                      onTap: () => _viewLocationOnMap(location, label),
                      child: Row(
                        children: [
                          Icon(Icons.map_outlined, color: color, size: 14),
                          const SizedBox(width: 4),
                          Text(context.translate('view_on_map'), style: GoogleFonts.almarai(color: color, fontSize: 10, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ),
                Text(location.address, style: GoogleFonts.almarai(fontSize: 14), maxLines: 2, overflow: TextOverflow.ellipsis),
                if (desc.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('${context.translate('description_label')}: $desc', style: GoogleFonts.almarai(fontSize: 12, color: Colors.blueGrey)),
                  ),
                if (image != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(image, height: 60, width: 100, fit: BoxFit.cover),
                    ),
                  ),
                if (location.floor > 0)
                  Text(
                    '${context.translate('floor_label')}: ${location.floor == 0 ? context.translate('ground_floor') : location.floor} ${location.floor > 1 ? "(+50 ${context.translate('currency')})" : ""}',
                    style: GoogleFonts.almarai(fontSize: 12, color: location.floor > 1 ? Colors.red : Colors.grey, fontWeight: FontWeight.bold),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _viewLocationOnMap(LocationInfo location, String title) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title, style: GoogleFonts.almarai(fontSize: 16, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
        content: SizedBox(
          width: double.maxFinite,
          height: 300,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: GoogleMap(
              initialCameraPosition: CameraPosition(target: location.coordinates, zoom: 15),
              markers: {
                Marker(markerId: MarkerId('loc'), position: location.coordinates)
              },
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.translate('close'), style: GoogleFonts.almarai()))
        ],
      ),
    );
  }

  Widget _buildDetailedInvoice() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.translate('detailed_invoice'), style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 16),
            _buildInvoiceRow(context.translate('initial_vehicle_price'), '${widget.vehicleBasePrice.toStringAsFixed(2)} ${context.translate('currency')}'),
            _buildInvoiceRow('${context.translate('km_cost')} (${widget.distanceKm.toStringAsFixed(1)} ${context.translate('currency_km')})', '${_kmCost.toStringAsFixed(2)} ${context.translate('currency')}'),
            if (widget.transportType == 'external' && _outCityBaseFee > 0)
               _buildInvoiceRow(context.translate('out_city_fee'), '${_outCityBaseFee.toStringAsFixed(2)} ${context.translate('currency')}'),
            if (_extraPointsTotal > 0)
               _buildInvoiceRow(context.translate('extra_points_fee'), '${_extraPointsTotal.toStringAsFixed(2)} ${context.translate('currency')}'),
            if (_servicesTotal > 0)
              ...widget.selectedServices.map((s) => _buildInvoiceRow('${s['name']} (x${s['count']})', '${(s['price'] * s['count']).toStringAsFixed(2)} ${context.translate('currency')}')),
            if (_floorTotal > 0) 
              _buildInvoiceRow(context.translate('floor_fees'), '${_floorTotal.toStringAsFixed(2)} ${context.translate('currency')}'),
            const Divider(height: 24),
            _buildInvoiceRow(context.translate('subtotal_vat_excl'), '${_subtotal.toStringAsFixed(2)} ${context.translate('currency')}'),
            _buildInvoiceRow(context.translate('vat_amount'), '${_vatAmount.toStringAsFixed(2)} ${context.translate('currency')}'),
            
            if (_discountAmount > 0)
              _buildInvoiceRow(
                '${context.translate('discount')} (${_appliedCouponCode})', 
                '-${_discountAmount.toStringAsFixed(2)} ${context.translate('currency')}',
                valueColor: Colors.green
              ),
              
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(context.translate('final_total'), style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 18, color: const Color(0xFF1A237E))),
                Text('${_finalTotal.toStringAsFixed(2)} ${context.translate('currency')}', style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 20, color: const Color(0xFF1A237E))),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInvoiceRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: GoogleFonts.almarai(color: Colors.grey.shade700, fontSize: 14)),
          Text(value, style: GoogleFonts.almarai(fontWeight: FontWeight.w600, fontSize: 14, color: valueColor)),
        ],
      ),
    );
  }

  Widget _buildCouponSection() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Container(
            height: 50,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _isCouponApplied ? Colors.green : Colors.grey.shade300,
                width: _isCouponApplied ? 1.5 : 1,
              ),
            ),
            alignment: Alignment.center,
            child: TextField(
              controller: _couponController,
              readOnly: _isCouponApplied,
              textAlignVertical: TextAlignVertical.center,
              style: GoogleFonts.almarai(fontSize: 14),
              decoration: InputDecoration(
                hintText: context.translate('coupon_hint'),
                hintStyle: GoogleFonts.almarai(color: Colors.grey, fontSize: 13),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                suffixIcon: _isCouponApplied 
                    ? IconButton(
                        icon: const Icon(Icons.cancel, color: Colors.red, size: 20), 
                        onPressed: _resetCoupon,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      )
                    : null,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          height: 50,
          width: 90,
          child: ElevatedButton(
            onPressed: (_isCouponApplied || _isValidatingCoupon) ? null : _applyCoupon,
            style: ElevatedButton.styleFrom(
              backgroundColor: _isCouponApplied ? Colors.green : const Color(0xFFEE8B60),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              disabledBackgroundColor: _isCouponApplied ? Colors.green.withOpacity(0.6) : null,
              padding: EdgeInsets.zero,
              elevation: 0,
            ),
            child: _isValidatingCoupon 
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : Text(
                    _isCouponApplied ? context.translate('applied') : context.translate('apply_coupon'), 
                    style: GoogleFonts.almarai(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildStickyBottomButton() {
    final bool isAr = Localizations.localeOf(context).languageCode == 'ar';
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -5))],
        ),
        child: ElevatedButton(
          onPressed: _isSubmitting ? null : _submitOrder,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF1A237E),
            minimumSize: const Size(double.infinity, 56),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isAr ? 'البحث عن أقرب سائق' : 'Search for nearest driver', 
                style: GoogleFonts.almarai(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)
              ),
              Text('${_finalTotal.toStringAsFixed(2)} ${context.translate('currency')}', style: GoogleFonts.almarai(fontSize: 18, fontWeight: FontWeight.bold, color: const Color(0xFFEE8B60))),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submitOrder() async {
    setState(() => _isSubmitting = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception("User not logged in");

      // 1. Upload images
      List<String> imageUrls = [];
      for (int i = 0; i < widget.cargoImages.length; i++) {
        String fileName = 'orders/${user.uid}_${DateTime.now().millisecondsSinceEpoch}_cargo_$i.jpg';
        final ref = FirebaseStorage.instance.ref().child(fileName);
        await ref.putFile(widget.cargoImages[i]);
        imageUrls.add(await ref.getDownloadURL());
      }

      List<String> pickupImageUrls = [];
      for (int i = 0; i < widget.pickupImages.length; i++) {
        if (widget.pickupImages[i] != null) {
          String fileName = 'orders/${user.uid}_${DateTime.now().millisecondsSinceEpoch}_pickup_$i.jpg';
          final ref = FirebaseStorage.instance.ref().child(fileName);
          await ref.putFile(widget.pickupImages[i]!);
          pickupImageUrls.add(await ref.getDownloadURL());
        } else {
          pickupImageUrls.add('');
        }
      }

      List<String> dropoffImageUrls = [];
      for (int i = 0; i < widget.dropoffImages.length; i++) {
        if (widget.dropoffImages[i] != null) {
          String fileName = 'orders/${user.uid}_${DateTime.now().millisecondsSinceEpoch}_dropoff_$i.jpg';
          final ref = FirebaseStorage.instance.ref().child(fileName);
          await ref.putFile(widget.dropoffImages[i]!);
          dropoffImageUrls.add(await ref.getDownloadURL());
        } else {
          dropoffImageUrls.add('');
        }
      }

      // Generate 6-digit ID
      String orderId = (100000 + Random().nextInt(900000)).toString();

      // حساب عمولة التطبيق وأرباح السائق بناءً على الإجمالي قبل الضريبة (subtotal)
      double commissionAmount = double.parse((_subtotal * widget.commissionRate / 100).toStringAsFixed(2));
      double driverEarnings = double.parse((_subtotal - commissionAmount).toStringAsFixed(2));

      // 2. Prepare Order Data
      final orderData = {
        'orderId': orderId,
        'userId': user.uid,
        'vehicleName': widget.vehicleName,
        'vehicleNameEn': widget.vehicleNameEn,
        'vehicleBasePrice': widget.vehicleBasePrice,
        'distanceKm': widget.distanceKm,
        'durationText': widget.durationText,
        'cargoImages': imageUrls,
        'cargoDescription': widget.cargoDescription,
        'pickupLocations': widget.pickupLocations.asMap().entries.map((e) => {
          'address': e.value.address,
          'lat': e.value.coordinates.latitude,
          'lng': e.value.coordinates.longitude,
          'floor': e.value.floor,
          'description': widget.pickupDescs[e.key],
          'photoUrl': pickupImageUrls[e.key],
        }).toList(),
        'dropoffLocations': widget.dropoffLocations.asMap().entries.map((e) => {
          'address': e.value.address,
          'lat': e.value.coordinates.latitude,
          'lng': e.value.coordinates.longitude,
          'floor': e.value.floor,
          'description': widget.dropoffDescs[e.key],
          'photoUrl': dropoffImageUrls[e.key],
        }).toList(),
        'selectedServices': widget.selectedServices,
        'paymentMethod': _selectedPaymentMethod,
        'paymentStatus': 'pending',
        'subtotal': _subtotal,
        'vatAmount': _vatAmount,
        'discountAmount': _discountAmount,
        'couponCode': _appliedCouponCode,
        'finalTotal': _finalTotal,
        'status': 'new',
        'isRated': false,
        'transportType': widget.transportType,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'currentPointIndex': 0,
        
        'commissionRate': widget.commissionRate,
        'commissionAmount': commissionAmount,
        'driverEarnings': driverEarnings,
        
        'kmRate': _kmRate,
        'outCityBaseFee': _outCityBaseFee,
        'additionalPickupFee': _additionalPickupFee,
        'additionalDropoffFee': _additionalDropoffFee,
        'extraPointsTotal': _extraPointsTotal,
        
        'driverId': null,
        'driverName': null,
        'driverPhone': null,
        'driverWhatsapp': null,
        'driverPhoto': null,
        'driverLat': null,
        'driverLng': null,
        'vehiclePlate': null,
        
        'acceptedAt': null,
        'startedAt': null,
        'loadingStartTime': null,
        'unloadedAt': null,
        'completedAt': null,
        'paidAt': null,
        
        'remainingDistanceKm': widget.distanceKm,
        'etaMinutes': null,
        'totalTimeSpent': null,
        'loadPhotoUrl': null,
      };

      // 3. Update Coupon Usage if applied
      if (_isCouponApplied && _appliedCouponCode != null) {
        final query = await FirebaseFirestore.instance
            .collection('coupons')
            .where('code', isEqualTo: _appliedCouponCode)
            .limit(1)
            .get();
        if (query.docs.isNotEmpty) {
          await query.docs.first.reference.update({
            'usageCount': FieldValue.increment(1)
          });
        }
      }

      // 4. Save to Firestore
      await FirebaseFirestore.instance.collection('orders').doc(orderId).set(orderData);

      setState(() => _isSubmitting = false);

      if (mounted) {
        context.push('/searchingDriver/$orderId', extra: {
          'pickupLocations': widget.pickupLocations,
        });
      }
    } catch (e) {
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${context.translate('order_error')}: $e')));
    }
  }
}
