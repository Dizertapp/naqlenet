import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter_android/google_maps_flutter_android.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:provider/provider.dart';
import 'dart:io';

import 'theme/app_theme.dart';
import 'splash_screen.dart';
import 'home_page.dart';
import 'welcome.dart';
import 'login.dart';
import 'sign_up.dart';
import 'login_otp.dart';
import 'otp.dart';
import 'password_recovery.dart';
import 'new_order.dart';
import 'help_center.dart';
import 'map_selection.dart';
import 'profile.dart';
import 'orders_history.dart';
import 'about_us.dart';
import 'terms_and_conditions.dart';
import 'privacy_policy.dart';
import 'cancellation_policy.dart';
import 'payment_refund_policy.dart';
import 'settings.dart';
import 'order_summary.dart';
import 'searching_driver.dart';
import 'wallet.dart';
import 'order_tracking.dart';
import 'payment_page.dart';
import 'completed_order_details.dart';
import 'referral_program.dart';
import 'services/notification_service.dart';
import 'notifications_list.dart';
import 'services/language_provider.dart';
import 'services/app_localizations.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  await NotificationService.saveNotificationToFirestore(message);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  final GoogleMapsFlutterPlatform mapsImplementation = GoogleMapsFlutterPlatform.instance;
  if (mapsImplementation is GoogleMapsFlutterAndroid) {
    mapsImplementation.useAndroidViewSurface = true;
    try {
      await mapsImplementation.initializeWithRenderer(AndroidMapRenderer.legacy);
    } catch (e) {
      debugPrint("Google Maps initialization error: $e");
    }
  }

  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    await NotificationService.initialize();
  } catch (e) {
    print("Firebase initialization error: $e");
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

final _router = GoRouter(
  initialLocation: '/SplashScreen',
  routes: [
    GoRoute(
      name: SplashScreenWidget.routeName,
      path: SplashScreenWidget.routePath,
      builder: (context, state) => const SplashScreenWidget(),
    ),
    GoRoute(
      name: HomePageWidget.routeName,
      path: HomePageWidget.routePath,
      builder: (context, state) => const HomePageWidget(),
    ),
    GoRoute(
      name: WelcomeWidget.routeName,
      path: WelcomeWidget.routePath,
      builder: (context, state) => const WelcomeWidget(),
    ),
    GoRoute(
      name: LoginWidget.routeName,
      path: LoginWidget.routePath,
      builder: (context, state) => const LoginWidget(),
    ),
    GoRoute(
      name: SignUpWidget.routeName,
      path: SignUpWidget.routePath,
      builder: (context, state) => const SignUpWidget(),
    ),
    GoRoute(
      name: LoginOTPWidget.routeName,
      path: LoginOTPWidget.routePath,
      builder: (context, state) => const LoginOTPWidget(),
    ),
    GoRoute(
      name: OtpWidget.routeName,
      path: OtpWidget.routePath,
      builder: (context, state) {
        final Map<String, dynamic> extras = (state.extra as Map<String, dynamic>?) ?? {};
        return OtpWidget(
          verificationId: extras['verificationId']?.toString() ?? '',
          phoneNumber: extras['phoneNumber']?.toString() ?? '',
        );
      },
    ),
    GoRoute(
      name: PasswordRecoveryWidget.routeName,
      path: PasswordRecoveryWidget.routePath,
      builder: (context, state) => const PasswordRecoveryWidget(),
    ),
    GoRoute(
      name: NewOrderWidget.routeName,
      path: NewOrderWidget.routePath,
      builder: (context, state) => const NewOrderWidget(),
    ),
    GoRoute(
      name: HelpCenterWidget.routeName,
      path: HelpCenterWidget.routePath,
      builder: (context, state) => const HelpCenterWidget(),
    ),
    GoRoute(
      name: MapSelectionWidget.routeName,
      path: MapSelectionWidget.routePath,
      builder: (context, state) => const MapSelectionWidget(),
    ),
    GoRoute(
      name: ProfileWidget.routeName,
      path: ProfileWidget.routePath,
      builder: (context, state) => const ProfileWidget(),
    ),
    GoRoute(
      name: OrdersHistoryWidget.routeName,
      path: OrdersHistoryWidget.routePath,
      builder: (context, state) => const OrdersHistoryWidget(),
    ),
    GoRoute(
      name: AboutUsWidget.routeName,
      path: AboutUsWidget.routePath,
      builder: (context, state) => const AboutUsWidget(),
    ),
    GoRoute(
      name: TermsAndConditionsWidget.routeName,
      path: TermsAndConditionsWidget.routePath,
      builder: (context, state) => const TermsAndConditionsWidget(),
    ),
    GoRoute(
      name: PrivacyPolicyWidget.routeName,
      path: PrivacyPolicyWidget.routePath,
      builder: (context, state) => const PrivacyPolicyWidget(),
    ),
    GoRoute(
      name: CancellationPolicyWidget.routeName,
      path: CancellationPolicyWidget.routePath,
      builder: (context, state) => const CancellationPolicyWidget(),
    ),
    GoRoute(
      name: PaymentRefundPolicyWidget.routeName,
      path: PaymentRefundPolicyWidget.routePath,
      builder: (context, state) => const PaymentRefundPolicyWidget(),
    ),
    GoRoute(
      name: SettingsWidget.routeName,
      path: SettingsWidget.routePath,
      builder: (context, state) => const SettingsWidget(),
    ),
    GoRoute(
      name: WalletWidget.routeName,
      path: WalletWidget.routePath,
      builder: (context, state) => const WalletWidget(),
    ),
    GoRoute(
      name: 'OrderTracking',
      path: '/orderTracking/:orderId',
      builder: (context, state) {
        final orderId = state.pathParameters['orderId']!;
        return OrderTrackingWidget(orderId: orderId);
      },
    ),
    GoRoute(
      name: 'OrderSummary',
      path: '/orderSummary',
      builder: (context, state) {
        final extras = state.extra as Map<String, dynamic>? ?? {};
        return OrderSummaryWidget(
          cargoImages: List<File>.from(extras['cargoImages'] ?? []),
          vehicleName: extras['vehicleName']?.toString() ?? 'غير محدد',
          vehicleNameEn: extras['vehicleNameEn']?.toString() ?? '',
          vehicleBasePrice: (extras['vehicleBasePrice'] as num?)?.toInt() ?? 0,
          pickupLocations: List<LocationInfo>.from(extras['pickupLocations'] ?? []),
          dropoffLocations: List<LocationInfo>.from(extras['dropoffLocations'] ?? []),
          distanceKm: (extras['distanceKm'] as num?)?.toDouble() ?? 0.0,
          durationText: extras['durationText']?.toString() ?? '',
          totalPrice: (extras['totalPrice'] as num?)?.toInt() ?? 0,
          selectedServices: List<Map<String, dynamic>>.from(extras['selectedServices'] ?? []),
          transportType: extras['transportType']?.toString() ?? 'internal',
          cargoDescription: extras['cargoDescription']?.toString() ?? '',
          pickupDescs: List<String>.from(extras['pickupDescs'] ?? []),
          dropoffDescs: List<String>.from(extras['dropoffDescs'] ?? []),
          pickupImages: List<File?>.from(extras['pickupImages'] ?? []),
          dropoffImages: List<File?>.from(extras['dropoffImages'] ?? []),
          commissionRate: (extras['commissionRate'] as num?)?.toInt() ?? 10,
        );
      },
    ),
    GoRoute(
      name: SearchingDriverWidget.routeName,
      path: SearchingDriverWidget.routePath,
      builder: (context, state) {
        final orderId = state.pathParameters['orderId']!;
        final extras = state.extra as Map<String, dynamic>? ?? {};
        return SearchingDriverWidget(
          orderId: orderId,
          pickupLocations: List<LocationInfo>.from(extras['pickupLocations'] ?? []),
        );
      },
    ),
    GoRoute(
      name: 'PaymentPage',
      path: '/payment/:orderId',
      builder: (context, state) {
        final orderId = state.pathParameters['orderId']!;
        return PaymentPage(orderId: orderId);
      },
    ),
    GoRoute(
      name: 'CompletedOrderDetails',
      path: '/completedOrderDetails/:orderId',
      builder: (context, state) {
        final orderId = state.pathParameters['orderId']!;
        return CompletedOrderDetails(orderId: orderId);
      },
    ),
    GoRoute(
      name: ReferralProgramWidget.routeName,
      path: ReferralProgramWidget.routePath,
      builder: (context, state) => const ReferralProgramWidget(),
    ),
    GoRoute(
      name: NotificationsListWidget.routeName,
      path: NotificationsListWidget.routePath,
      builder: (context, state) => const NotificationsListWidget(),
    ),
  ],
);

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    
    return MaterialApp.router(
      title: 'Naqle',
      scaffoldMessengerKey: NotificationService.messengerKey,
      routerConfig: _router,
      theme: AppTheme.lightTheme,
      debugShowCheckedModeBanner: false,
      locale: languageProvider.appLocale,
      supportedLocales: const [
        Locale('ar', 'SA'),
        Locale('en', 'US'),
        Locale('ar'),
        Locale('en'),
      ],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      localeResolutionCallback: (locale, supportedLocales) {
        for (var supportedLocale in supportedLocales) {
          if (supportedLocale.languageCode == locale?.languageCode) {
            return supportedLocale;
          }
        }
        return supportedLocales.first;
      },
    );
  }
}
