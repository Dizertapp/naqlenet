import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';
import 'package:auto_size_text/auto_size_text.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:provider/provider.dart';
import 'home_page.dart';
import 'services/app_localizations.dart';
import 'services/language_provider.dart';

class SplashScreenWidget extends StatefulWidget {
  const SplashScreenWidget({super.key});

  static String routeName = 'SplashScreen';
  static String routePath = '/SplashScreen';

  @override
  State<SplashScreenWidget> createState() => _SplashScreenWidgetState();
}

class _SplashScreenWidgetState extends State<SplashScreenWidget> with TickerProviderStateMixin {
  late final AnimationController _lottieController;
  double _contentOpacity = 1.0; 

  @override
  void initState() {
    super.initState();
    // تهيئة المتحكم بدون مدة زمنية في البداية (سيتم تحديدها عند تحميل الصورة)
    _lottieController = AnimationController(vsync: this);
    _startSplashLogic();
  }

  @override
  void dispose() {
    _lottieController.dispose();
    super.dispose();
  }

  Future<void> _checkAndRequestPermissions() async {
    try {
      NotificationSettings settings = await FirebaseMessaging.instance.getNotificationSettings();
      if (settings.authorizationStatus != AuthorizationStatus.authorized) {
        await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
    } catch (e) {
      debugPrint("Error requesting permissions: $e");
    }
  }

  _startSplashLogic() async {
    await _checkAndRequestPermissions();

    // ننتظر مدة كافية لعرض الحركة
    await Future.delayed(const Duration(milliseconds: 3800));
    if (mounted) {
      setState(() {
        _contentOpacity = 0.0;
      });
    }

    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    context.go(HomePageWidget.routePath);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tr = AppLocalizations.of(context)!.translate;
    
    final String whitePart = tr('splash_white_part');
    final String orangePart = tr('splash_orange_part');
    final String fullText = whitePart + orangePart;

    const double myFontSize = 26.0;

    return Scaffold(
      backgroundColor: theme.colorScheme.primary,
      body: Center(
        child: AnimatedOpacity(
          opacity: _contentOpacity,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOut,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Lottie.asset(
                  'assets/jsons/TRUCK_Loading.json',
                  controller: _lottieController,
                  width: 250,
                  height: 250,
                  fit: BoxFit.contain,
                  onLoaded: (composition) {
                    const double speedFactor = 1.35;
                    _lottieController.duration = Duration(
                      milliseconds: (composition.duration.inMilliseconds / speedFactor).round(),
                    );
                    // التأكد من أن الحركة تبدأ من البداية تماماً
                    _lottieController.reset();
                    _lottieController.repeat();
                  },
                  errorBuilder: (context, error, stackTrace) {
                    return const Icon(Icons.local_shipping, size: 100, color: Colors.white);
                  },
                ),
                const SizedBox(height: 24),
                TweenAnimationBuilder<double>(
                  duration: const Duration(milliseconds: 2000),
                  tween: Tween(begin: 0.0, end: 1.0),
                  builder: (context, value, child) {
                    int charCount = (value * fullText.length).round();
                    String visibleText = fullText.substring(0, charCount);
                    
                    return AutoSizeText.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: visibleText.length > whitePart.length 
                                ? whitePart 
                                : visibleText,
                            style: GoogleFonts.almarai(
                              color: Colors.white, 
                              fontWeight: FontWeight.bold,
                              fontSize: myFontSize,
                            ),
                          ),
                          if (visibleText.length > whitePart.length)
                            TextSpan(
                              text: visibleText.substring(whitePart.length),
                              style: GoogleFonts.almarai(
                                color: Colors.orange,
                                fontWeight: FontWeight.bold,
                                fontSize: myFontSize,
                              ),
                            ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                      minFontSize: 10,
                      maxLines: 2,
                      style: const TextStyle(fontSize: myFontSize),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
