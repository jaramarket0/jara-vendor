import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:alert_info/alert_info.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:get/get_navigation/src/root/get_material_app.dart';
import 'package:jara_vendor/data/apiClient/apiClient.dart';
import 'package:jara_vendor/firebase_options.dart';
import 'package:jara_vendor/routes/app_routes.dart';
import 'package:jara_vendor/send_token_service.dart';
import 'package:jara_vendor/utils/storage.dart';
import 'package:overlay_kit/overlay_kit.dart';
import 'dart:developer' as myLog;

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
// import 'screens/onboarding_screen/onboarding_screen.dart';
// import 'screens/profile_setup_screen/profile_setup_screen.dart';
// import 'screens/address_screen/address_screen.dart';
// import 'screens/summary_screen/summary_screen.dart';
// import 'screens/dashboard_screen/dashboard_screen.dart';
// import 'screens/profile_screen/profile_screen.dart';
// import 'screens/earnings_screen/earnings_screen.dart';
// import 'screens/orders_screen/orders_screen.dart';
// import 'screens/wallet_screen/wallet_screen.dart';
// import 'screens/splash_screen/splash_screen.dart';
// import 'screens/create_account/create_account.dart';
// import 'screens/email_verification/email_verification.dart';
// import 'screens/business_screen/business_screen.dart';
// import 'screens/product_selection/product_selection.dart';
// import 'screens/shop_size/shop_size.dart';
// import 'screens/payment_method/payment_method.dart';
// import 'screens/job_details/job_details.dart';
// import 'screens/market_list/market_list.dart';
// import 'screens/withdraw_money/withdraw_money.dart';
// import 'screens/bank_selection/bank_selection.dart';
// import 'screens/order_history/order_history.dart';
// import 'screens/job_progress/job_progress.dart';
// import 'screens/job_completed/job_completed.dart';

// ─── Globals ────────────────────────────────────────────────────────────────

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

final StreamController<NotificationResponse> selectNotificationStream =
    StreamController<NotificationResponse>.broadcast();

const MethodChannel platform = MethodChannel(
  'dexterx.dev/flutter_local_notifications_example',
);

String? selectedNotificationPayload;

const String urlLaunchActionId = 'id_1';
const String navigationActionId = 'id_3';
const String darwinNotificationCategoryText = 'textCategory';
const String darwinNotificationCategoryPlain = 'plainCategory';

// ─── Notification channels ──────────────────────────────────────────────────
//
// A channel's sound is fixed when Android first creates it and can NEVER be
// changed afterwards -- editing `sound:` in code does nothing on a phone that
// already has the channel. So the id carries a version: bumping it is the
// only way to ship a sound change to existing installs. If you change the
// sound again, bump this and nothing else.
const String orderChannelId = 'order_channel_v2';
const String orderChannelName = 'Order Notifications';
const String generalChannelId = 'high_importance_channel';

/// The custom alert, as it is named in android/app/src/main/res/raw/.
/// No file extension -- Android resolves it as a raw resource.
const String orderSoundResource = 'order_alert';

/// The push types that mean "an order is waiting for you", and so earn the
/// loud channel. Must stay in step with ANDROID_ORDER_ALERT_TYPES in the
/// backend's api/notifications.py -- the server names the channel for
/// notifications Android draws while this app is in the background, and this
/// list covers the ones the app draws itself in the foreground.
const Set<String> orderAlertTypes = {'new_order', 'market_offer'};

const AndroidNotificationChannel orderChannel = AndroidNotificationChannel(
  orderChannelId,
  orderChannelName,
  description: 'Loud alert when a new order arrives.',
  importance: Importance.max,
  sound: RawResourceAndroidNotificationSound(orderSoundResource),
  playSound: true,
  enableVibration: true,
);

const AndroidNotificationChannel generalChannel = AndroidNotificationChannel(
  generalChannelId,
  'High Importance Notifications',
  description: 'This channel is used for important notifications.',
  importance: Importance.max,
  playSound: true,
  enableVibration: true,
);

/// Creates the channels up front.
///
/// Needed because a notification sent from the server arrives while the app is
/// backgrounded and is drawn by the Android system, not by this code -- so the
/// channel must already exist with the right sound. Left to be created
/// implicitly by the first `show()`, the server's notification lands on an FCM
/// fallback channel and plays the default tone instead.
Future<void> _createNotificationChannels() async {
  final android = flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
  if (android == null) return;
  await android.createNotificationChannel(orderChannel);
  await android.createNotificationChannel(generalChannel);
}

// ─── Background notification tap handler (must be top-level) ────────────────

@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse notificationResponse) {
  myLog.log('Notification tapped in background: ${notificationResponse.id}');
}

// ─── FCM background handler (must be top-level) ─────────────────────────────

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  myLog.log('Handling a background message: ${message.messageId}');

  final FlutterLocalNotificationsPlugin bgPlugin =
      FlutterLocalNotificationsPlugin();

  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');

  const InitializationSettings initializationSettings = InitializationSettings(
    android: initializationSettingsAndroid,
  );

  await bgPlugin.initialize(
    settings: initializationSettings, // named param (v20+)
    onDidReceiveNotificationResponse: selectNotificationStream.add,
    onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
  );

  if (message.notification != null) {
    final notification = message.notification!;
    final android = message.notification?.android;
    final isOrder = orderAlertTypes.contains(message.data['type']);

    if (android != null) {
      await bgPlugin.show(
        id: notification.hashCode,
        title: notification.title,
        body: notification.body,
        notificationDetails: NotificationDetails(
          android: isOrder
              ? const AndroidNotificationDetails(
                  orderChannelId,
                  orderChannelName,
                  channelDescription: 'Loud alert when a new order arrives.',
                  importance: Importance.max,
                  priority: Priority.max,
                  sound:
                      RawResourceAndroidNotificationSound(orderSoundResource),
                  playSound: true,
                  enableVibration: true,
                  ticker: 'ticker',
                )
              : const AndroidNotificationDetails(
                  generalChannelId,
                  'High Importance Notifications',
                  channelDescription:
                      'This channel is used for important notifications.',
                  importance: Importance.max,
                  priority: Priority.max,
                  playSound: true,
                  enableVibration: true,
                  ticker: 'ticker',
                ),
        ),
      );
    }
  }
}

// ─── FCM foreground message handler (must be top-level) ─────────────────────

void _handleForegroundMessage(RemoteMessage message) {
  myLog.log('Received a foreground message!');
  myLog.log('Message data: ${message.data}');

  if (message.notification != null) {
    myLog.log('Notification: ${message.notification}');

    final notification = message.notification!;
    final android = message.notification?.android;

    if (android != null && !kIsWeb) {
      final isOrder = orderAlertTypes.contains(message.data['type']);
      flutterLocalNotificationsPlugin.show(
        id: notification.hashCode,
        title: notification.title,
        body: notification.body,
        notificationDetails: NotificationDetails(
          android: isOrder
              ? const AndroidNotificationDetails(
                  orderChannelId,
                  orderChannelName,
                  channelDescription: 'Loud alert when a new order arrives.',
                  importance: Importance.max,
                  priority: Priority.max,
                  sound:
                      RawResourceAndroidNotificationSound(orderSoundResource),
                  playSound: true,
                  enableVibration: true,
                  ticker: 'ticker',
                )
              : const AndroidNotificationDetails(
                  generalChannelId,
                  'High Importance Notifications',
                  channelDescription:
                      'This channel is used for important notifications.',
                  importance: Importance.max,
                  priority: Priority.high,
                  playSound: true,
                  enableVibration: true,
                  ticker: 'ticker',
                ),
        ),
      );
    }
  }
}

// ─── Local notifications init (fast, in-process — must run before runApp) ───

Future<void> _initLocalNotifications() async {
  final List<DarwinNotificationCategory> darwinNotificationCategories = [
    DarwinNotificationCategory(
      darwinNotificationCategoryText,
      actions: [
        DarwinNotificationAction.text(
          'text_1',
          'Action 1',
          buttonTitle: 'Send',
          placeholder: 'Placeholder',
        ),
      ],
    ),
    DarwinNotificationCategory(
      darwinNotificationCategoryPlain,
      actions: [
        DarwinNotificationAction.plain('id_1', 'Action 1'),
        DarwinNotificationAction.plain(
          'id_2',
          'Action 2 (destructive)',
          options: {DarwinNotificationActionOption.destructive},
        ),
        DarwinNotificationAction.plain(
          navigationActionId,
          'Action 3 (foreground)',
          options: {DarwinNotificationActionOption.foreground},
        ),
        DarwinNotificationAction.plain(
          'id_4',
          'Action 4 (auth required)',
          options: {DarwinNotificationActionOption.authenticationRequired},
        ),
      ],
      options: {DarwinNotificationCategoryOption.hiddenPreviewShowTitle},
    ),
  ];

  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');

  final DarwinInitializationSettings initializationSettingsIOS =
      DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
        notificationCategories: darwinNotificationCategories,
      );

  final DarwinInitializationSettings initializationSettingsMacOS =
      DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
        notificationCategories: darwinNotificationCategories,
      );

  final LinuxInitializationSettings initializationSettingsLinux =
      LinuxInitializationSettings(
        defaultActionName: 'Open notification',
        defaultIcon: AssetsLinuxIcon('icons/app_icon.png'),
      );

  final InitializationSettings initializationSettings =
      InitializationSettings(
        android: initializationSettingsAndroid,
        iOS: initializationSettingsIOS,
        macOS: initializationSettingsMacOS,
        linux: initializationSettingsLinux,
      );

  await flutterLocalNotificationsPlugin.initialize(
    settings: initializationSettings,
    onDidReceiveNotificationResponse: selectNotificationStream.add,
    onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
  );

  await _createNotificationChannels();
}

// ─── Session role check ──────────────────────────────────────────────────────

bool _isRoleKnown(String role) => role.isNotEmpty && role != 'N/A';

/// Older Google/Apple sessions never stored a role, so ask the backend. Runs
/// after runApp so a slow network can't hold up launch; if the request fails
/// the session is left alone and this runs again next launch.
Future<void> _verifySessionRole() async {
  try {
    final response = await ApiClient(API_TIMEOUT_DURATION).getUser();
    if (response.statusCode != 200) return;

    final String role = jsonDecode(response.body)['data']?['role'] ?? '';
    if (!_isRoleKnown(role)) return;

    if (isVendorRole(role)) {
      await dataBase.saveRole(role);
      return;
    }
    await dataBase.clearAuthSession();
    Get.offAllNamed(AppRoutes.login);
    Get.snackbar(
      'Sign-In',
      notVendorAccountMessage,
      backgroundColor: Colors.red,
      colorText: Colors.white,
    );
  } catch (e) {
    myLog.log('Session role check failed: $e');
  }
}

// ─── FCM background setup (runs after runApp, never blocks UI) ───────────────

Future<void> _setupFcmInBackground(SendTokenService sendTokenService) async {
  try {
    final fcm = FirebaseMessaging.instance;

    final RemoteMessage? initialMessage = await FirebaseMessaging.instance
        .getInitialMessage();
    if (initialMessage != null) {
      myLog.log(
        'App launched from terminated state: ${initialMessage.messageId}',
      );
    }

    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      myLog.log('Message clicked!: $message');
    });
    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
      myLog.log('FCM Token refreshed: $newToken');
      sendTokenService.registerToken(newToken, null, null);
    });

    // Request permission — shows iOS dialog, then fetch token.
    // Both are network calls that can be slow; they must never block runApp().
    final NotificationSettings notificationSettings = await fcm
        .requestPermission(alert: true, badge: true, sound: true);

    if (notificationSettings.authorizationStatus ==
            AuthorizationStatus.authorized ||
        notificationSettings.authorizationStatus ==
            AuthorizationStatus.provisional) {
      myLog.log(
        'Notification permission: ${notificationSettings.authorizationStatus}',
      );
      String? fcmToken;
      if (!kIsWeb && Platform.isIOS && await fcm.getAPNSToken() == null) {
        myLog.log(
          'APNS token is not set yet (expected on iOS Simulator or if remote notification registration is pending). Skipping initial FCM token fetch.',
        );
      } else {
        fcmToken = await fcm
            .getToken()
            .timeout(const Duration(seconds: 20), onTimeout: () => null);
      }
      if (fcmToken != null) {
        myLog.log('FCM Token: $fcmToken');
        sendTokenService.registerToken(fcmToken, null, null);
      }
    } else {
      myLog.log('Notification permission denied');
    }
  } catch (e) {
    myLog.log('Notification/FCM setup error: $e');
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Firebase ─────────────────────────────────────────────────────────────

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  } catch (e) {
    myLog.log('Firebase init error: $e');
  }

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  // Local notifications plugin init (fast, in-process — needed before any show())
  try {
    await _initLocalNotifications();
  } catch (e) {
    myLog.log('Local notifications init error: $e');
  }

  final SendTokenService sendTokenService = Get.put(SendTokenService());

  // ── Desktop SQLite init ──────────────────────────────────────────────────

  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // ── App init ─────────────────────────────────────────────────────────────

  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // storage.dart already registers DataBase via Get.put — no duplicate needed
  String initialRoute = '/splash';
  bool roleNeedsVerifying = false;
  try {
    final token = await dataBase.getToken();
    if (token.isNotEmpty) {
      final storedRole = await dataBase.getRole();
      if (_isRoleKnown(storedRole) && !isVendorRole(storedRole)) {
        // A non-vendor session from before logins were restricted.
        await dataBase.clearAuthSession();
      } else {
        roleNeedsVerifying = !_isRoleKnown(storedRole);
        initialRoute = '/dashboard';
      }
    }
  } catch (e) {
    myLog.log('Token fetch error: $e');
  }

  // ── Error reporting overlay (visible in release mode) ────────────────────

  bool _isShowingError = false;
  void showError(Object error) {
    if (_isShowingError) return;
    _isShowingError = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = Get.context;
      if (ctx != null) {
        try {
          AlertInfo.show(
            typeInfo: TypeInfo.error,
            context: ctx,
            text: error.toString(),
          );
        } catch (_) {}
      }
      _isShowingError = false;
    });
  }

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.dumpErrorToConsole(details);
    showError(details.exception);
  };

  // Uncaught async errors. This used to be runZonedGuarded around runApp, but
  // the bindings are initialised at the top of main(), outside that zone, and
  // Flutter flags the mismatch on every start. PlatformDispatcher catches the
  // same errors without a second zone.
  PlatformDispatcher.instance.onError = (error, stack) {
    myLog.log('Uncaught error: $error\n$stack');
    showError(error);
    return true;
  };

  runApp(MyApp(initialRoute: initialRoute));

  // FCM permission + token run in the background after runApp fires.
  // They must never block runApp — they make network/dialog calls that can hang.
  unawaited(_setupFcmInBackground(sendTokenService));
  if (roleNeedsVerifying) unawaited(_verifySessionRole());
}

class MyApp extends StatelessWidget {
  final String initialRoute;
  const MyApp({super.key, required this.initialRoute});

  @override
  Widget build(BuildContext context) {
    return OverlayKit(
      child: GetMaterialApp(
        title: 'Jara Market',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFFFF9800),
            primary: const Color(0xFFFF9800),
          ),
          fontFamily: 'Poppins',
          scaffoldBackgroundColor: Colors.white,
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            elevation: 0,
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFFF9800)),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF9800),
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        initialRoute: initialRoute,
        // home: const SplashScreen(),
        getPages: AppRoutes.pages,
        // routes: {
        //   '/onboarding': (context) => const OnboardingScreen(),
        //   '/create-account': (context) => const CreateAccountScreen(),
        //   '/email-verification': (context) => const EmailVerificationScreen(),
        //   '/profile-setup': (context) => const ProfileSetupScreen(),
        //   '/business-name': (context) => const BusinessNameScreen(),
        //   '/product-selection': (context) => const ProductSelectionScreen(),
        //   '/shop-size': (context) => const ShopSizeScreen(),
        //   '/address': (context) => const AddressScreen(),
        //   '/payment-method': (context) => const PaymentMethodScreen(),
        //   '/summary': (context) => const SummaryScreen(),
        //   '/dashboard': (context) => const DashboardScreen(),
        //   '/job-details': (context) => const JobDetailsScreen(),
        //   '/job-progress': (context) => const JobProgressScreen(),
        //   '/job-completed': (context) => const JobCompletedScreen(),
        //   '/market-list': (context) => const MarketListScreen(),
        //   '/withdraw-money': (context) => const WithdrawMoneyScreen(),
        //   '/bank-selection': (context) => const BankSelectionScreen(),
        //   '/profile': (context) => const ProfileScreen(),
        //   '/earnings': (context) => const EarningsScreen(),
        //   '/orders': (context) => const OrdersScreen(),
        //   '/order-history': (context) => const OrderHistoryScreen(),
        //   '/wallet': (context) => const WalletScreen(),
        // },
      ),
    );
  }
}
