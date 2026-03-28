import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'theme/app_theme.dart';
import 'new_order.dart';
import 'help_center.dart';
import 'login_otp.dart';
import 'about_us.dart';
import 'terms_and_conditions.dart';
import 'privacy_policy.dart';
import 'cancellation_policy.dart';
import 'payment_refund_policy.dart';
import 'settings.dart';
import 'orders_history.dart';
import 'profile.dart';
import 'order_tracking.dart';
import 'referral_program.dart';
import 'notifications_list.dart';
import 'dart:async';
import 'package:url_launcher/url_launcher.dart';
import 'services/language_provider.dart';
import 'services/app_localizations.dart';

class HomePageWidget extends StatefulWidget {
  const HomePageWidget({super.key});

  static String routeName = 'HomePage';
  static String routePath = '/';

  @override
  State<HomePageWidget> createState() => _HomePageWidgetState();
}

class _HomePageWidgetState extends State<HomePageWidget> {
  final scaffoldKey = GlobalKey<ScaffoldState>();
  final PageController _bannerController = PageController(initialPage: 0);
  int _currentBanner = 0;
  Timer? _bannerTimer;
  String? _userName;
  bool _isLoggedIn = false;
  StreamSubscription<User?>? _authSubscription;
  int _bannersCount = 0;

  final String whatsappNumber = "966556682482";

  @override
  void initState() {
    super.initState();
    _initAuthStatus();
  }

  void _initAuthStatus() {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      setState(() => _isLoggedIn = true);
      _fetchUserData(user.uid);
    }

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((User? newUser) {
      if (newUser != null) {
        if (mounted) {
          setState(() => _isLoggedIn = true);
          _fetchUserData(newUser.uid);
        }
      } else {
        if (mounted) {
          setState(() {
            _isLoggedIn = false;
            _userName = null;
          });
        }
      }
    });
  }

  Future<void> _fetchUserData(String uid) async {
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      if (doc.exists && mounted) {
        setState(() => _userName = doc.data()?['fullName']);
      }
    } catch (e) {
      debugPrint('Error fetching user data: $e');
    }
  }

  Stream<int> _getUnreadNotificationsCount() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return Stream.value(0);
    return FirebaseFirestore.instance
        .collection('notifications')
        .where('target', isEqualTo: user.uid)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  void _startBannerTimer(int count) {
    _bannerTimer?.cancel();
    if (count <= 1) return;
    _bannerTimer = Timer.periodic(const Duration(seconds: 4), (Timer timer) {
      if (_bannerController.hasClients) {
        if (_currentBanner < count - 1) {
          _currentBanner++;
        } else {
          _currentBanner = 0;
        }
        _bannerController.animateToPage(
          _currentBanner,
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  Future<void> _handleBannerClick(String type, String value) async {
    if (type == 'internal') {
      _protectedNavigate(value);
    } else if (type == 'external') {
      final Uri url = Uri.parse(value);
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        debugPrint('Could not launch $url');
      }
    }
  }

  Future<void> _launchURL(String url) async {
    final Uri uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      debugPrint('Could not launch $url');
    }
  }

  void _protectedNavigate(String routePath) {
    if (_isLoggedIn) {
      context.push(routePath);
    } else {
      context.push(LoginOTPWidget.routePath);
    }
  }

  Stream<bool> _hasActiveOrderStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return Stream.value(false);
    
    return FirebaseFirestore.instance
        .collection('orders')
        .where('userId', isEqualTo: user.uid)
        .where('status', whereIn: [
          'new', 'searching', 'accepted', 'on_way', 
          'driver_arrived', 'loading', 'at_dropoff', 
          'unloading', 'driver_completed'
        ])
        .snapshots()
        .map((snapshot) => snapshot.docs.isNotEmpty);
  }

  Future<void> _trackActiveOrder() async {
    if (!_isLoggedIn) {
      context.push(LoginOTPWidget.routePath);
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final activeOrders = await FirebaseFirestore.instance
          .collection('orders')
          .where('userId', isEqualTo: user.uid)
          .where('status', whereIn: [
            'new', 'searching', 'accepted', 'on_way', 
            'driver_arrived', 'loading', 'at_dropoff', 
            'unloading', 'driver_completed'
          ])
          .orderBy('createdAt', descending: true)
          .limit(1)
          .get();

      if (mounted) Navigator.pop(context);

      if (activeOrders.docs.isNotEmpty) {
        final orderId = activeOrders.docs.first.id;
        if (mounted) context.push('/orderTracking/$orderId');
      } else {
        if (mounted) {
          _showNoActiveOrderDialog();
        }
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
      debugPrint('Error tracking order: $e');
    }
  }

  void _showNoActiveOrderDialog() {
    final localization = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.info_outline, size: 60, color: Color(0xFF1A237E)),
            const SizedBox(height: 20),
            Text(
              localization?.translate('no_active_orders_title') ?? 'لا يوجد طلبات قائمة',
              style: GoogleFonts.almarai(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 10),
            Text(
              localization?.translate('no_active_orders_msg') ?? 'ليس لديك أي رحلات نشطة حالياً لمتابعتها. يمكنك البدء بطلب جديد الآن.',
              textAlign: TextAlign.center,
              style: GoogleFonts.almarai(fontSize: 14, color: Colors.grey[600]),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1A237E),
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(localization?.translate('ok') ?? 'حسناً', style: GoogleFonts.almarai(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _bannerController.dispose();
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context);
    String tr(String key) => localization?.translate(key) ?? key;

    return Scaffold(
      key: scaffoldKey,
      backgroundColor: AppTheme.primaryBackground,
      drawer: _buildDrawer(context),
      appBar: AppBar(
        backgroundColor: AppTheme.primaryColor,
        automaticallyImplyLeading: false,
        title: Text(
          tr('home'),
          style: GoogleFonts.almarai(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
        ),
        actions: [
          StreamBuilder<int>(
            stream: _getUnreadNotificationsCount(),
            builder: (context, snapshot) {
              final count = snapshot.data ?? 0;
              return Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.notifications_none_rounded, size: 28, color: Colors.white),
                    onPressed: () => context.push(NotificationsListWidget.routePath),
                  ),
                  if (count > 0)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                        constraints: const BoxConstraints(minWidth: 10, minHeight: 10),
                      ),
                    ),
                ],
              );
            }
          ),
          IconButton(
            icon: const Icon(Icons.format_list_bulleted_rounded, size: 30),
            onPressed: () => scaffoldKey.currentState?.openDrawer(),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.only(bottom: !_isLoggedIn ? 100 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildMarqueeAnnouncement(),
              _buildDynamicBanners(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _buildSmallActionCard(
                            context, 
                            title: tr('new_order'), 
                            icon: Icons.local_shipping_rounded, 
                            onTap: () => _protectedNavigate(NewOrderWidget.routePath)
                          )
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildSmallActionCard(
                            context, 
                            title: tr('my_wallet'), 
                            icon: Icons.account_balance_wallet_rounded, 
                            onTap: () => _protectedNavigate('/Wallet')
                          )
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildReferralCard(),
                    const Divider(height: 40, thickness: 1),
                    Text(tr('main_menu'), style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildQuickServiceCard(
                            context, 
                            title: tr('order_history'),
                            icon: Icons.history_rounded,
                            onTap: () => _protectedNavigate(OrdersHistoryWidget.routePath)
                          )
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildQuickServiceCard(
                            context, 
                            title: tr('profile'), 
                            icon: Icons.person_rounded,
                            onTap: () => _protectedNavigate(ProfileWidget.routePath)
                          )
                        ),
                      ],
                    ),
                    StreamBuilder<bool>(
                      stream: _hasActiveOrderStream(),
                      builder: (context, snapshot) {
                        final hasActiveOrder = snapshot.data ?? false;
                        if (!hasActiveOrder) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: _buildQuickServiceCard(
                            context, 
                            title: tr('active_order_tracking'), 
                            icon: Icons.location_on_rounded,
                            iconColor: Colors.orange,
                            onTap: _trackActiveOrder 
                          ),
                        );
                      }
                    ),
                    const SizedBox(height: 24),
                    Text(tr('info_and_support'), style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildQuickLinkCard(
                            context, 
                            title: tr('support_chat'), 
                            subtitle: tr('support_subtitle'), 
                            icon: Icons.chat_rounded,
                            onTap: () => context.push(HelpCenterWidget.routePath)
                          ),
                          const SizedBox(width: 12),
                          _buildQuickLinkCard(
                            context, 
                            title: tr('about_us'), 
                            subtitle: tr('about_subtitle'), 
                            icon: Icons.info_outline_rounded,
                            onTap: () => context.push(AboutUsWidget.routePath)
                          ),
                          const SizedBox(width: 12),
                          _buildQuickLinkCard(
                            context, 
                            title: tr('terms'), 
                            subtitle: tr('terms_subtitle'), 
                            icon: Icons.gavel_rounded,
                            onTap: () => context.push(TermsAndConditionsWidget.routePath)
                          ),
                          const SizedBox(width: 12),
                          _buildQuickLinkCard(
                            context, 
                            title: tr('privacy'), 
                            subtitle: tr('privacy_subtitle'), 
                            icon: Icons.privacy_tip_rounded,
                            onTap: () => context.push(PrivacyPolicyWidget.routePath)
                          ),
                          const SizedBox(width: 12),
                          _buildQuickLinkCard(
                            context, 
                            title: tr('cancellation_policy'), 
                            subtitle: tr('cancellation_subtitle'), 
                            icon: Icons.cancel_schedule_send_rounded,
                            onTap: () => context.push(CancellationPolicyWidget.routePath)
                          ),
                          const SizedBox(width: 12),
                          _buildQuickLinkCard(
                            context, 
                            title: tr('payment_policy'),
                            subtitle: tr('payment_subtitle'),
                            icon: Icons.payments_rounded,
                            onTap: () => context.push(PaymentRefundPolicyWidget.routePath)
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(tr('faqs'), style: GoogleFonts.almarai(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
                    const SizedBox(height: 12),
                    _buildFaqList(),
                    const SizedBox(height: 30),
                    _buildDriverRegistrationCard(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomSheet: !_isLoggedIn 
        ? Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -5))],
            ),
            child: ElevatedButton(
              onPressed: () => context.push(LoginOTPWidget.routePath),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(
                tr('login_register'), 
                style: GoogleFonts.almarai(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)
              ),
            ),
          )
        : null,
    );
  }

  Widget _buildMarqueeAnnouncement() {
    final tr = AppLocalizations.of(context)!.translate;
    return Container(
      width: double.infinity,
      height: 40,
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      decoration: BoxDecoration(
        color: Colors.orange.shade700,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                const Icon(Icons.campaign_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text(
                  tr('announcement'),
                  style: GoogleFonts.almarai(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ).animate(onPlay: (controller) => controller.repeat()).moveX(
                  begin: -400,
                  end: 400,
                  duration: const Duration(seconds: 10),
                ),
          ),
        ),
      ),
    );
  }

  Widget _buildReferralCard() {
    final tr = AppLocalizations.of(context)!.translate;
    return InkWell(
      onTap: () => _protectedNavigate(ReferralProgramWidget.routePath),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.primaryColor, 
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.orange.withOpacity(0.2), width: 1.5),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 4))],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.card_giftcard_rounded, color: Colors.orange, size: 30),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('referral_title'),
                    style: GoogleFonts.almarai(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  Text(
                    tr('referral_subtitle'),
                    style: GoogleFonts.almarai(fontSize: 12, color: Colors.white.withOpacity(0.8)),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.white),
          ],
        ),
      ),
    );
  }

  Widget _buildFaqList() {
    final lp = Provider.of<LanguageProvider>(context);
    final isArabic = lp.appLocale.languageCode == 'ar';
    
    // Fallback for FAQs if not translated yet in Firestore (Ideally they should be in JSON or Firestore)
    // For now, let's keep them and maybe add to JSON if needed.
    final List<Map<String, String>> faqs = isArabic ? [
      {
        'q': 'كيف يمكنني طلب نقل جديد؟',
        'a': 'من الصفحة الرئيسية، اضغط على زر "طلب نقل جديد"، ثم حدد مواقع التحميل والتنزيل واختر نوع السيارة المناسب لك، وأكمل باقي التفاصيل ثم أكد الطلب.'
      },
      {
        'q': 'كيف يتم حساب تكلفة النقل؟',
        'a': 'يتم حساب التكلفة بناءً على المسافة المقطوعة بالكيلومترات، ونوع السيارة المختارة، والخدمات الإضافية (مثل عمال التحميل) ورسوم المنطقة (داخل أو خارج المدينة).'
      },
      {
        'q': 'هل يمكنني إلغاء الطلب بعد إرساله؟',
        'a': 'نعم، يمكنك إلغاء الطلب من خلال صفحة "طلباتي" طالما أن الطلب لا يزال في حالة الانتظار ولم يتم قبوله من قبل السائق بعد.'
      },
      {
        'q': 'كيف يمكنني التواصل مع السائق؟',
        'a': 'بمجرد قبول طلبك من قبل السائق، ستظهر لك أيقونة اتصال ومحادثة مباشرة معه لتنسيق عملية التحقق والوصول.'
      },
    ] : [
      {
        'q': 'How can I request a new transport?',
        'a': 'From the main page, click on the "New Order" button, then select the loading and unloading locations and choose the appropriate vehicle type for you, complete the rest of the details and then confirm the order.'
      },
      {
        'q': 'How is the transport cost calculated?',
        'a': 'The cost is calculated based on the distance covered in kilometers, the selected vehicle type, additional services (such as loading labor) and area fees (inside or outside the city).'
      },
      {
        'q': 'Can I cancel the order after sending it?',
        'a': 'Yes, you can cancel the order through the "My Orders" page as long as the order is still in the pending state and has not yet been accepted by the driver.'
      },
      {
        'q': 'How can I communicate with the driver?',
        'a': 'Once your order is accepted by the driver, a call and direct chat icon will appear with him to coordinate the verification and arrival process.'
      },
    ];

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: faqs.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.orange.withOpacity(0.2), width: 1.5),
          ),
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              title: Text(faqs[index]['q']!, style: GoogleFonts.almarai(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.primaryText)),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(
                    faqs[index]['a']!,
                    style: GoogleFonts.almarai(fontSize: 13, color: AppTheme.secondaryText, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDriverRegistrationCard() {
    final tr = AppLocalizations.of(context)!.translate;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primaryColor, AppTheme.tertiaryColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.local_shipping_rounded, color: Colors.white, size: 32),
          const SizedBox(height: 12),
          Text(
            tr('driver_registration_title'),
            style: GoogleFonts.almarai(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            tr('driver_registration_subtitle'),
            style: GoogleFonts.almarai(color: Colors.white.withOpacity(0.8), fontSize: 13),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => _launchURL("https://wa.me/$whatsappNumber?text=طلب التسجيل كسائق"),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentColor,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(tr('register_now'), style: GoogleFonts.almarai(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<String> _resolveImageUrl(String pathOrUrl) async {
    if (pathOrUrl.isEmpty) return "";
    if (pathOrUrl.startsWith('http')) return pathOrUrl;
    try {
      return await FirebaseStorage.instance.ref(pathOrUrl).getDownloadURL();
    } catch (e) {
      debugPrint("Error resolving storage image: $e");
      return "";
    }
  }

  Widget _buildDynamicBanners() {
    final lp = Provider.of<LanguageProvider>(context);
    final String currentLang = lp.appLocale.languageCode;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('banners').orderBy('order').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox(height: 180, child: Center(child: CircularProgressIndicator()));
        final banners = snapshot.data!.docs;
        if (banners.isEmpty) return const SizedBox.shrink();
        if (_bannersCount != banners.length) {
          _bannersCount = banners.length;
          _startBannerTimer(_bannersCount);
        }
        return SizedBox(
          height: 180,
          width: double.infinity,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              PageView.builder(
                controller: _bannerController,
                itemCount: banners.length,
                onPageChanged: (index) => setState(() => _currentBanner = index),
                itemBuilder: (context, index) {
                  final data = banners[index].data() as Map<String, dynamic>;
                  
                  String imageSource = "";
                  if (currentLang == 'en' && data['imageUrlEn'] != null && data['imageUrlEn'].toString().isNotEmpty) {
                    imageSource = data['imageUrlEn'];
                  } else {
                    imageSource = data['imageUrl'] ?? "";
                  }
                  
                  return GestureDetector(
                    onTap: () => _handleBannerClick(data['actionType'] ?? '', data['actionValue'] ?? ''),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: FutureBuilder<String>(
                          future: _resolveImageUrl(imageSource),
                          builder: (context, urlSnapshot) {
                            if (!urlSnapshot.hasData || urlSnapshot.data!.isEmpty) {
                              return Container(color: Colors.grey.shade200, child: const Center(child: CircularProgressIndicator()));
                            }
                            return CachedNetworkImage(
                              imageUrl: urlSnapshot.data!,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(color: Colors.grey.shade200),
                              errorWidget: (context, url, error) => Container(
                                color: AppTheme.tertiaryColor,
                                child: const Icon(Icons.broken_image, color: Colors.white, size: 50),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 25),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(banners.length, (index) => Container(
                    width: 8.0,
                    height: 8.0,
                    margin: const EdgeInsets.symmetric(horizontal: 4.0),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(_currentBanner == index ? 0.9 : 0.4),
                    ),
                  )),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSmallActionCard(BuildContext context, {required String title, required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 140,
        decoration: BoxDecoration(
          color: AppTheme.primaryColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.orange.withOpacity(0.2), width: 1.5),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 4))],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppTheme.accentColor, size: 48),
            const SizedBox(height: 12),
            Text(title, textAlign: TextAlign.center, style: GoogleFonts.cairo(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    final tr = AppLocalizations.of(context)!.translate;
    return Drawer(
      elevation: 0,
      child: Directionality(
        textDirection: Directionality.of(context),
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  Container(
                    width: double.infinity,
                    height: 170,
                    decoration: const BoxDecoration(color: AppTheme.primaryColor),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 20),
                        if (_isLoggedIn)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              _userName ?? (Localizations.localeOf(context).languageCode == 'ar' ? "جاري التحميل..." : "Loading..."),
                              textAlign: TextAlign.center,
                              style: GoogleFonts.almarai(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                            ),
                          )
                        else
                          const Icon(Icons.person_pin, size: 80, color: Colors.white),
                      ],
                    ),
                  ),
                  if (!_isLoggedIn) _buildDrawerItem(context, icon: Icons.account_circle_outlined, title: tr('login_register'), onTap: () => context.push(LoginOTPWidget.routePath)),
                  if (_isLoggedIn) _buildDrawerItem(context, icon: Icons.person_outline, title: tr('profile'), onTap: () => _protectedNavigate(ProfileWidget.routePath)),
                  _buildDrawerItem(context, icon: Icons.help_outline, title: tr('support_chat'), onTap: () => context.push(HelpCenterWidget.routePath)),
                  Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      leading: Icon(Icons.info_outline, color: Colors.grey[700]),
                      title: Text(tr('info_and_support'), style: GoogleFonts.almarai(fontSize: 14, fontWeight: FontWeight.w600)),
                      children: [
                        _buildDrawerSubItem(context, title: tr('about_us'), onTap: () => context.push(AboutUsWidget.routePath)),
                        _buildDrawerSubItem(context, title: tr('terms'), onTap: () => context.push(TermsAndConditionsWidget.routePath)),
                        _buildDrawerSubItem(context, title: tr('privacy'), onTap: () => context.push(PrivacyPolicyWidget.routePath)),
                        _buildDrawerSubItem(context, title: tr('cancellation_policy'), onTap: () => context.push(CancellationPolicyWidget.routePath)),
                        _buildDrawerSubItem(context, title: tr('payment_policy'), onTap: () => context.push(PaymentRefundPolicyWidget.routePath)),
                      ],
                    ),
                  ),
                  _buildDrawerItem(context, icon: Icons.settings_outlined, title: tr('settings'), onTap: () => context.push(SettingsWidget.routePath)),
                ],
              ),
            ),
            if (_isLoggedIn)
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: _buildDrawerItem(
                  context, 
                  icon: Icons.logout, 
                  title: tr('logout'),
                  color: Colors.red,
                  onTap: () async => await FirebaseAuth.instance.signOut()
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerItem(BuildContext context, {required IconData icon, required String title, required VoidCallback onTap, Color? color}) {
    return ListTile(
      leading: Icon(icon, color: color ?? Colors.grey[700]),
      title: Text(title, style: GoogleFonts.almarai(fontSize: 14, fontWeight: FontWeight.w600, color: color)),
      trailing: Icon(Icons.arrow_forward_ios, size: 16, color: color),
      onTap: onTap,
    );
  }

  Widget _buildDrawerSubItem(BuildContext context, {required String title, required VoidCallback onTap}) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    return ListTile(
      contentPadding: isAr ? const EdgeInsets.only(right: 56) : const EdgeInsets.only(left: 56),
      title: Text(title, style: GoogleFonts.almarai(fontSize: 13, fontWeight: FontWeight.w500)),
      onTap: onTap,
    );
  }

  Widget _buildQuickServiceCard(BuildContext context, {required String title, required IconData icon, required VoidCallback onTap, Color? iconColor}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.orange.withOpacity(0.2), width: 1.5),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (iconColor ?? AppTheme.primaryColor).withOpacity(0.1), 
                borderRadius: BorderRadius.circular(12)
              ),
              child: Icon(icon, color: iconColor ?? AppTheme.primaryColor, size: 32),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title, 
                style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
                maxLines: 2,
                overflow: TextOverflow.visible,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickLinkCard(BuildContext context, {required String title, required String subtitle, required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 260, 
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.orange.withOpacity(0.2), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppTheme.primaryColor, size: 26),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.almarai(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryText,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: GoogleFonts.almarai(
                      fontSize: 12,
                      color: AppTheme.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
