import 'package:flutter/material.dart';
import 'modes/alpha_page.dart';
import 'modes/beta_page.dart';
import 'modes/gamma_page.dart';
import 'modes/delta_page.dart';
import 'challenges/challenge_friend_page.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:permission_handler/permission_handler.dart';

// CACI Color Palette
class CaciColors {
  static const Color navyBlue = Color(0xFF1E3A8A);
  static const Color lightBlue = Color(0xFF3B82F6);
  static const Color teal = Color(0xFF14B8A6);
  static const Color beige = Color(0xFFF5F5DC);
  static const Color goldBrown = Color(0xFFD4AF37);
}

// Local Notifications Plugin
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Force portrait orientation on app startup
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  
  // Initialize timezone
  tz.initializeTimeZones();
  
  // Initialize local notifications (non-blocking)
  _initializeNotifications();
  
  runApp(const MyApp());
}

// Initialize local notifications
Future<void> _initializeNotifications() async {
  try {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    
    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    
    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );
    
    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        // Handle notification tap
        print('Notification tapped: ${response.payload}');
      },
    );
    
  // Request permissions for Android
  if (Platform.isAndroid) {
    final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
        flutterLocalNotificationsPlugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
    
    if (androidImplementation != null) {
      final bool? granted = await androidImplementation.requestNotificationsPermission();
      print('Android notification permission granted: $granted');
    }
  }
  
  // Request permissions for iOS
  if (Platform.isIOS) {
    final bool? result = await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
    print('iOS notification permission granted: $result');
  }
        
    print('Local notifications initialized successfully');
  } catch (e) {
    print('Failed to initialize local notifications: $e');
    // Continue app startup even if notifications fail
  }
}

// Check if notification plugin is available
Future<bool> _isNotificationPluginAvailable() async {
  try {
    // Try to get pending notifications to test if plugin is working
    await flutterLocalNotificationsPlugin.pendingNotificationRequests();
    return true;
  } catch (e) {
    print('Notification plugin not available: $e');
    return false;
  }
}

// Schedule daily reminder notification
Future<void> scheduleDailyReminder() async {
  try {
    // Check if plugin is available
    if (!await _isNotificationPluginAvailable()) {
      print('Notification plugin not available, skipping daily reminder');
      return;
    }
    
    await flutterLocalNotificationsPlugin.zonedSchedule(
      0,
      'Daily Practice Reminder',
      'Time to practice your math skills! 🧮',
      _nextInstanceOfTime(9, 0), // 9:00 AM
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_reminder',
          'Daily Reminders',
          channelDescription: 'Daily practice reminders',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
    print('Daily reminder scheduled successfully');
  } catch (e) {
    print('Failed to schedule daily reminder: $e');
  }
}

// Schedule achievement notification
Future<void> showAchievementNotification(String title, String message) async {
  try {
    // Check if plugin is available
    if (!await _isNotificationPluginAvailable()) {
      print('Notification plugin not available, skipping achievement notification');
      return;
    }
    
    // Use zonedSchedule instead of show() to work even when app is closed
    final scheduledTime = tz.TZDateTime.now(tz.local).add(const Duration(seconds: 1));
    final notificationId = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    
    await flutterLocalNotificationsPlugin.zonedSchedule(
      notificationId,
      title,
      message,
      scheduledTime,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'achievements',
          'Achievements',
          channelDescription: 'Achievement notifications',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          enableVibration: true,
          playSound: true,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
    print('Achievement notification scheduled successfully');
  } catch (e) {
    print('Failed to schedule achievement notification: $e');
  }
}

// Schedule shop update notification
Future<void> showShopUpdateNotification(String title, String message) async {
  try {
    // Check if plugin is available
    if (!await _isNotificationPluginAvailable()) {
      print('Notification plugin not available, skipping shop update notification');
      return;
    }
    
    // Use zonedSchedule instead of show() to work even when app is closed
    final scheduledTime = tz.TZDateTime.now(tz.local).add(const Duration(seconds: 1));
    final notificationId = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    
    await flutterLocalNotificationsPlugin.zonedSchedule(
      notificationId,
      title,
      message,
      scheduledTime,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'shop_updates',
          'Shop Updates',
          channelDescription: 'New shop item notifications',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          enableVibration: true,
          playSound: true,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
    print('Shop update notification scheduled successfully');
  } catch (e) {
    print('Failed to schedule shop update notification: $e');
  }
}

// Helper function to get next instance of specific time
tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
  final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
  tz.TZDateTime scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
  
  if (scheduledDate.isBefore(now)) {
    scheduledDate = scheduledDate.add(const Duration(days: 1));
  }
  
  return scheduledDate;
}

// Schedule energy restoration notification
Future<void> scheduleEnergyRestorationNotification(Duration duration) async {
  try {
    if (!await _isNotificationPluginAvailable()) {
      print('Notification plugin not available, skipping energy notification');
      return;
    }
    
    // Cancel any existing energy notifications
    await flutterLocalNotificationsPlugin.cancel(999);
    
    final scheduledTime = tz.TZDateTime.now(tz.local).add(duration);
    
    // Try exact alarm first, fall back to inexact if permission not granted
    try {
    await flutterLocalNotificationsPlugin.zonedSchedule(
      999, // Unique ID for energy notifications
      '⚡ Energy Restored!',
      'Your energy has been restored! Come back and play!',
      scheduledTime,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'energy_restoration',
          'Energy Restoration',
          channelDescription: 'Notifications when energy/lives are restored',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          enableVibration: true,
          playSound: true,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
    print('Energy restoration notification scheduled for $scheduledTime');
    } catch (exactError) {
      // If exact alarms are not permitted, try with inexact scheduling
      if (exactError.toString().contains('exact_alarms_not_permitted')) {
        try {
          await flutterLocalNotificationsPlugin.zonedSchedule(
            999, // Unique ID for energy notifications
            '⚡ Energy Restored!',
            'Your energy has been restored! Come back and play!',
            scheduledTime,
            const NotificationDetails(
              android: AndroidNotificationDetails(
                'energy_restoration',
                'Energy Restoration',
                channelDescription: 'Notifications when energy/lives are restored',
                importance: Importance.high,
                priority: Priority.high,
                icon: '@mipmap/ic_launcher',
                largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
                enableVibration: true,
                playSound: true,
              ),
              iOS: DarwinNotificationDetails(
                presentAlert: true,
                presentBadge: true,
                presentSound: true,
              ),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
          print('Energy restoration notification scheduled (inexact) for $scheduledTime');
        } catch (inexactError) {
          print('Failed to schedule energy restoration notification (inexact): $inexactError');
        }
      } else {
        print('Failed to schedule energy restoration notification: $exactError');
      }
    }
  } catch (e) {
    // Silently handle - notification is optional, timer will still work
    debugPrint('Energy notification scheduling failed (non-critical): $e');
  }
}

// Cancel energy restoration notification
Future<void> cancelEnergyRestorationNotification() async {
  try {
    // Check if plugin is available before trying to cancel
    if (!await _isNotificationPluginAvailable()) {
      print('Notification plugin not available, skipping cancel energy notification');
      return;
    }
    await flutterLocalNotificationsPlugin.cancel(999);
    print('Energy restoration notification cancelled');
  } catch (e) {
    // Silently handle - notification cancellation is optional
    debugPrint('Failed to cancel energy restoration notification: $e');
  }
}

// Cancel all notifications
Future<void> cancelAllNotifications() async {
  try {
    // Check if plugin is available
    if (!await _isNotificationPluginAvailable()) {
      print('Notification plugin not available, skipping cancel all notifications');
      return;
    }
    
    await flutterLocalNotificationsPlugin.cancelAll();
    print('All notifications cancelled successfully');
  } catch (e) {
    print('Failed to cancel notifications: $e');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CACI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: CaciColors.navyBlue,
            brightness: Brightness.light,
            primary: CaciColors.navyBlue,
            secondary: CaciColors.teal,
            tertiary: CaciColors.goldBrown,
            surface: CaciColors.beige,
            background: CaciColors.beige,
          ),
          primaryColor: CaciColors.navyBlue,
          primaryColorLight: CaciColors.lightBlue,
          primaryColorDark: const Color(0xFF0F172A),
          secondaryHeaderColor: CaciColors.teal,
          scaffoldBackgroundColor: CaciColors.beige,
          cardColor: Colors.white,
          appBarTheme: AppBarTheme(
            backgroundColor: CaciColors.navyBlue,
            foregroundColor: Colors.white,
            elevation: 0,
            centerTitle: true,
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: CaciColors.goldBrown,
              foregroundColor: Colors.white,
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      home: const MyHomePage(),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> with TickerProviderStateMixin, WidgetsBindingObserver {
  bool _showSplash = true;
  bool _showAbout = false;
  late AnimationController _fadeController;
  late AnimationController _aboutFadeController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _aboutFadeAnimation;

  @override
  void initState() {
    super.initState();
    
    // Force portrait orientation when app starts
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    
    // Add observer to handle app lifecycle
    WidgetsBinding.instance.addObserver(this);
    
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    ));
    
    // About fade animation
    _aboutFadeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    
    _aboutFadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _aboutFadeController,
      curve: Curves.easeInOut,
    ));
    
    _fadeController.forward();
    
    // Check if About has been shown before
    _checkAboutShown();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // When app resumes, ensure portrait orientation
    if (state == AppLifecycleState.resumed) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
    }
  }
  
  Future<void> _checkAboutShown() async {
    final prefs = await SharedPreferences.getInstance();
    final aboutShown = prefs.getBool('about_shown') ?? false;
    
    // Show splash screen for 5 seconds, then fade out
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) {
        _fadeController.reverse().then((_) {
          if (mounted) {
            if (!aboutShown) {
              // Show About if it hasn't been shown before
              setState(() {
                _showSplash = false;
                _showAbout = true;
              });
              // Fade in about content
              _aboutFadeController.forward();
            } else {
              // Skip About and go directly to main content
              setState(() {
                _showSplash = false;
                _showAbout = false;
              });
            }
          }
        });
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fadeController.dispose();
    _aboutFadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              CaciColors.navyBlue,
              CaciColors.teal,
            ],
            stops: [0.0, 1.0],
          ),
        ),
        child: _showSplash 
          ? FadeTransition(
              opacity: _fadeAnimation,
              child: const SplashScreen(),
            )
          : _showAbout
            ? FadeTransition(
                opacity: _aboutFadeAnimation,
                child: AboutContent(
                  onContinue: () async {
                    print('About Continue button pressed');
                    // Save that About has been shown
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('about_shown', true);
                    
                    _aboutFadeController.reverse().then((_) {
                      if (mounted) {
                        print('Setting _showAbout to false');
                        setState(() {
                          _showAbout = false;
                        });
                      }
                    });
                  },
                ),
              )
            : SizedBox(
                width: double.infinity,
                height: double.infinity,
                child: const MainContent(),
              ),
      ),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _logoController;
  late AnimationController _fadeOutController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<double> _logoFadeOutAnimation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    
    // Logo entrance animation
    _logoController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _logoController,
      curve: Curves.easeIn,
    ));

    _scaleAnimation = Tween<double>(
      begin: 0.5,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _logoController,
      curve: Curves.elasticOut,
    ));

    // Logo fade out animation
    _fadeOutController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _logoFadeOutAnimation = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(CurvedAnimation(
      parent: _fadeOutController,
      curve: Curves.easeOut,
    ));

    _logoController.forward();
    
    // Start fade out after 4 seconds
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) {
        _fadeOutController.forward();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _logoController.dispose();
    _fadeOutController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
          child: AnimatedBuilder(
            animation: Listenable.merge([_logoController, _fadeOutController]),
            builder: (context, child) {
              return FadeTransition(
                opacity: _fadeAnimation,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: FadeTransition(
                    opacity: _logoFadeOutAnimation,
                    child: Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.3),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Image.asset(
                          'assets/images/caci_logo.jpg',
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              decoration: BoxDecoration(
                                color: CaciColors.goldBrown,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Icon(
                                Icons.business,
                                size: 100,
                                color: Colors.white,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
  }
}

class AboutContent extends StatelessWidget {
  final VoidCallback onContinue;
  
  const AboutContent({super.key, required this.onContinue});

  // Helper function to get responsive font size with min and max limits
  double _getResponsiveFontSize(double screenWidth, double percentage, {double minSize = 8.0, double maxSize = 100.0}) {
    final calculatedSize = screenWidth * percentage;
    return calculatedSize.clamp(minSize, maxSize);
  }

  // Helper function to get responsive padding with min and max limits
  double _getResponsivePadding(double screenWidth, double percentage, {double minPadding = 8.0, double maxPadding = 40.0}) {
    final calculatedPadding = screenWidth * percentage;
    return calculatedPadding.clamp(minPadding, maxPadding);
  }
  
  // Helper function to get responsive spacing
  double _getResponsiveSpacing(double screenHeight, double percentage, {double minSpacing = 4.0, double maxSpacing = 30.0}) {
    final calculatedSpacing = screenHeight * percentage;
    return calculatedSpacing.clamp(minSpacing, maxSpacing);
  }
  
  // Helper function to get responsive size (for border radius, etc.)
  double _getResponsiveSize(double screenWidth, double percentage, {double minSize = 4.0, double maxSize = 100.0}) {
    final calculatedSize = screenWidth * percentage;
    return calculatedSize.clamp(minSize, maxSize);
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final maxContentWidth = screenWidth > 800 ? 800.0 : (screenWidth * 0.9).clamp(280.0, 800.0);
    
    // Calculate responsive button dimensions
    final buttonHeight = _getResponsiveSpacing(screenHeight, 0.06, minSpacing: 44.0, maxSpacing: 60.0);
    final buttonBorderRadius = _getResponsiveSize(screenWidth, 0.06, minSize: 20.0, maxSize: 30.0);
    final buttonFontSize = _getResponsiveFontSize(screenWidth, 0.05, minSize: 16.0, maxSize: 24.0);
    
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxContentWidth,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: _getResponsivePadding(screenWidth, 0.05, minPadding: 12.0, maxPadding: 40.0),
            vertical: _getResponsiveSpacing(screenHeight, 0.02, minSpacing: 8.0, maxSpacing: 24.0),
          ),
          child: Column(
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(_getResponsivePadding(screenWidth, 0.05, minPadding: 12.0, maxPadding: 40.0)),
                  decoration: BoxDecoration(
                    color: CaciColors.beige.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(_getResponsiveSize(screenWidth, 0.04, minSize: 12.0, maxSize: 24.0)),
                    border: Border.all(
                      color: CaciColors.teal.withOpacity(0.3),
                      width: _getResponsiveSize(screenWidth, 0.002, minSize: 1.0, maxSize: 2.0),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: CaciColors.navyBlue.withOpacity(0.2),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'About CACI',
                          style: TextStyle(
                            fontSize: _getResponsiveFontSize(screenWidth, 0.08, minSize: 24.0, maxSize: 48.0),
                            fontWeight: FontWeight.bold,
                            color: CaciColors.navyBlue,
                          ),
                        ),
                        SizedBox(height: _getResponsiveSpacing(screenHeight, 0.02, minSpacing: 8.0, maxSpacing: 24.0)),
                        Text(
                          'Welcome to CACI - Your premier destination for mathematical excellence and puzzle mastery.',
                          style: TextStyle(
                            fontSize: _getResponsiveFontSize(screenWidth, 0.045, minSize: 12.0, maxSize: 20.0),
                            color: CaciColors.navyBlue.withOpacity(0.8),
                            height: 1.6,
                          ),
                        ),
                        SizedBox(height: _getResponsiveSpacing(screenHeight, 0.02, minSpacing: 8.0, maxSpacing: 24.0)),
                        Text(
                          'Our Mission',
                          style: TextStyle(
                            fontSize: _getResponsiveFontSize(screenWidth, 0.06, minSize: 18.0, maxSize: 32.0),
                            fontWeight: FontWeight.bold,
                            color: CaciColors.teal,
                          ),
                        ),
                        SizedBox(height: _getResponsiveSpacing(screenHeight, 0.01, minSpacing: 4.0, maxSpacing: 12.0)),
                        Text(
                          'CACI is dedicated to providing innovative mathematical solutions and engaging puzzle experiences that challenge and inspire learners of all levels.',
                          style: TextStyle(
                            fontSize: _getResponsiveFontSize(screenWidth, 0.045, minSize: 12.0, maxSize: 20.0),
                            color: CaciColors.navyBlue.withOpacity(0.8),
                            height: 1.6,
                          ),
                        ),
                        SizedBox(height: _getResponsiveSpacing(screenHeight, 0.02, minSpacing: 8.0, maxSpacing: 24.0)),
                        Text(
                          'Features',
                          style: TextStyle(
                            fontSize: _getResponsiveFontSize(screenWidth, 0.06, minSize: 18.0, maxSize: 32.0),
                            fontWeight: FontWeight.bold,
                            color: CaciColors.teal,
                          ),
                        ),
                        SizedBox(height: _getResponsiveSpacing(screenHeight, 0.01, minSpacing: 4.0, maxSpacing: 12.0)),
                        Text(
                          '• Interactive Math Puzzles\n• Step-by-step Solutions\n• Progress Tracking\n• Multiple Difficulty Levels\n• Community Challenges\n• Educational Resources',
                          style: TextStyle(
                            fontSize: _getResponsiveFontSize(screenWidth, 0.045, minSize: 12.0, maxSize: 20.0),
                            color: CaciColors.navyBlue.withOpacity(0.8),
                            height: 1.6,
                          ),
                        ),
                        SizedBox(height: _getResponsiveSpacing(screenHeight, 0.02, minSpacing: 8.0, maxSpacing: 24.0)),
                        Text(
                          'Get Started',
                          style: TextStyle(
                            fontSize: _getResponsiveFontSize(screenWidth, 0.06, minSize: 18.0, maxSize: 32.0),
                            fontWeight: FontWeight.bold,
                            color: CaciColors.teal,
                          ),
                        ),
                        SizedBox(height: _getResponsiveSpacing(screenHeight, 0.01, minSpacing: 4.0, maxSpacing: 12.0)),
                        Text(
                          'Begin your mathematical journey with CACI. Explore our collection of puzzles, track your progress, and join our community of math enthusiasts.',
                          style: TextStyle(
                            fontSize: _getResponsiveFontSize(screenWidth, 0.045, minSize: 12.0, maxSize: 20.0),
                            color: CaciColors.navyBlue.withOpacity(0.8),
                            height: 1.6,
                          ),
                        ),
                        SizedBox(height: _getResponsiveSpacing(screenHeight, 0.02, minSpacing: 8.0, maxSpacing: 24.0)),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(height: _getResponsiveSpacing(screenHeight, 0.02, minSpacing: 8.0, maxSpacing: 20.0)),
              SizedBox(
                width: double.infinity,
                height: buttonHeight,
                child: ElevatedButton(
                  onPressed: onContinue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CaciColors.goldBrown,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(buttonBorderRadius),
                    ),
                    elevation: 8,
                  ),
                  child: Text(
                    'Continue',
                    style: TextStyle(
                      fontSize: buttonFontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MainContent extends StatefulWidget {
  const MainContent({super.key});

  @override
  State<MainContent> createState() => _MainContentState();
}

class _MainContentState extends State<MainContent> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  
  // Shop state management
  Map<String, int> _dailyPurchases = {}; // Track daily purchases (item -> count)
  final Map<String, DateTime> _purchaseTimes = {}; // Track when items were purchased
  Map<String, int> _bagItems = {}; // Items in bag/inventory (item -> quantity)
  final Map<String, int> _quantityStates = {}; // Track quantity selection for each item
  final Map<String, int> _shopQuantityStates = {}; // Track quantity selection for shop items
  DateTime _lastResetDate = DateTime.now(); // Track last reset date
  
  // User progress stats
  int _totalSolved = 0; // Total puzzles solved
  int _currentStreak = 0; // Current streak
  int _totalStars = 0; // Total stars earned
  int _totalHints = 0; // Total hints available
  int _totalLives = 0; // Total lives available
  int _userLevel = 1; // User level
  double _overallAccuracy = 0.0; // Overall accuracy percentage
  
  // Category breakdown progress (0.0 to 1.0)
  double _alphaProgress = 0.0;
  double _betaProgress = 0.0;
  double _gammaProgress = 0.0;
  double _deltaProgress = 0.0;
  
  // Cache last calculated values to prevent unnecessary updates
  int _lastTotalSolved = -1;
  double _lastAlphaProgress = -1.0;
  double _lastBetaProgress = -1.0;
  double _lastGammaProgress = -1.0;
  double _lastDeltaProgress = -1.0;
  double _lastOverallAccuracy = -1.0;
  bool _isUpdatingStats = false; // Prevent concurrent updates
  
  // Achievement system - ordered from easiest to hardest
  final List<Map<String, dynamic>> _achievements = [
    {
      'id': 'first_puzzle',
      'title': 'First Steps',
      'description': 'Solve your first puzzle',
      'icon': Icons.play_arrow,
      'color': CaciColors.teal,
      'isUnlocked': false,
      'progress': 0.0,
      'target': 1,
      'current': 0,
      'starReward': 10,
      'rewardClaimed': false,
    },
    {
      'id': 'streak_keeper',
      'title': 'Streak Keeper',
      'description': 'Maintain a 7-day streak',
      'icon': Icons.local_fire_department,
      'color': Colors.orange,
      'isUnlocked': false,
      'progress': 0.0,
      'target': 7,
      'current': 0,
      'starReward': 25,
      'rewardClaimed': false,
    },
    {
      'id': 'accuracy_ace',
      'title': 'Accuracy Ace',
      'description': 'Achieve 90% accuracy',
      'icon': Icons.track_changes,
      'color': CaciColors.lightBlue,
      'isUnlocked': false,
      'progress': 0.0,
      'target': 90,
      'current': 0,
      'starReward': 30,
      'rewardClaimed': false,
    },
    {
      'id': 'puzzle_master',
      'title': 'Puzzle Master',
      'description': 'Solve 50 puzzles',
      'icon': Icons.extension,
      'color': CaciColors.goldBrown,
      'isUnlocked': false,
      'progress': 0.0,
      'target': 50,
      'current': 0,
      'starReward': 50,
      'rewardClaimed': false,
    },
    {
      'id': 'star_collector',
      'title': 'Star Collector',
      'description': 'Earn 200 stars',
      'icon': Icons.star,
      'color': CaciColors.goldBrown,
      'isUnlocked': false,
      'progress': 0.0,
      'target': 200,
      'current': 0,
      'starReward': 75,
      'rewardClaimed': false,
    },
    {
      'id': 'level_up',
      'title': 'Level Up',
      'description': 'Reach level 10',
      'icon': Icons.trending_up,
      'color': CaciColors.navyBlue,
      'isUnlocked': false,
      'progress': 0.0,
      'target': 10,
      'current': 0,
      'starReward': 100,
      'rewardClaimed': false,
    },
  ];
  
  // Theme mode
  bool _isDarkMode = false;
  
  // Notification settings
  bool _notificationsEnabled = true;
  bool _dailyReminders = true;
  bool _achievementAlerts = true;
  bool _shopUpdates = true;
  
  // Sound effects settings
  bool _soundEffectsEnabled = true;
  bool _backgroundMusicEnabled = true;
  
  // Daily goal settings
  int _dailyGoal = 5; // Default daily goal
  int _todaySolved = 0; // Puzzles solved today
  String _lastDailyResetDate = ''; // Track when we last reset daily count
  
  // Inbox/Notifications system
  List<Map<String, dynamic>> _inboxItems = [];
  
  // Profile customization
  String _userName = '';
  String _userTitle = '';
  Uint8List? _profileImageBytes; // For all platforms
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadUserData(); // Load saved data when app starts
    _scheduleNotificationsBasedOnSettings();
    print('App initialized. Total stars: $_totalStars');
  }
  
  // Schedule notifications based on user settings
  Future<void> _scheduleNotificationsBasedOnSettings() async {
    if (_notificationsEnabled && _dailyReminders) {
      await scheduleDailyReminder();
    }
  }

  // Get time-based greeting
  String _getTimeBasedGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) {
      return 'Good Morning';
    } else if (hour < 17) {
      return 'Good Afternoon';
    } else {
      return 'Good Evening';
    }
  }

  // Convert image to base64 for reliable storage
  Future<Uint8List?> _convertImageToBytes(String sourcePath) async {
    try {
      final sourceFile = File(sourcePath);
      final bytes = await sourceFile.readAsBytes();
      return bytes;
    } catch (e) {
      print('Error converting image to bytes: $e');
      return null;
    }
  }

  // Data persistence methods
  Future<void> _saveUserData() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Save profile data
    await prefs.setString('userName', _userName);
    await prefs.setString('userTitle', _userTitle);
    
    // Save profile image as base64 (works on all platforms)
    if (_profileImageBytes != null) {
      await prefs.setString('profileImage', base64Encode(_profileImageBytes!));
    }
    
    // Save shop data
    await prefs.setString('bagItems', _bagItems.entries.map((e) => '${e.key}:${e.value}').join(','));
    
    // Save daily purchases as JSON
    final dailyPurchasesJson = jsonEncode(_dailyPurchases);
    await prefs.setString('dailyPurchases', dailyPurchasesJson);
    
    // Save last reset date
    await prefs.setString('lastResetDate', _lastResetDate.toIso8601String());
    
    // Save user stats
    await prefs.setInt('totalSolved', _totalSolved);
    await prefs.setInt('currentStreak', _currentStreak);
    await prefs.setInt('totalStars', _totalStars);
    await prefs.setInt('totalLives', _totalLives);
    await prefs.setInt('totalHints', _totalHints);
    print('Saving total stars: $_totalStars, lives: $_totalLives, hints: $_totalHints');
    await prefs.setInt('userLevel', _userLevel);
    await prefs.setDouble('overallAccuracy', _overallAccuracy);
    
    // Save purchase times
    await prefs.setString('purchaseTimes', _purchaseTimes.entries
        .map((e) => '${e.key}:${e.value.millisecondsSinceEpoch}')
        .join(','));
    
    // Save theme mode
    await prefs.setBool('isDarkMode', _isDarkMode);
    
    // Save notification settings
    await prefs.setBool('notificationsEnabled', _notificationsEnabled);
    await prefs.setBool('dailyReminders', _dailyReminders);
    await prefs.setBool('achievementAlerts', _achievementAlerts);
    await prefs.setBool('shopUpdates', _shopUpdates);
    
    // Save sound effects settings
    await prefs.setBool('soundEffectsEnabled', _soundEffectsEnabled);
    await prefs.setBool('backgroundMusicEnabled', _backgroundMusicEnabled);
    
    // Save daily goal settings
    await prefs.setInt('dailyGoal', _dailyGoal);
    await prefs.setInt('todaySolved', _todaySolved);
    await prefs.setString('lastDailyResetDate', _lastDailyResetDate);
    
    // Save inbox items (convert DateTime to string for JSON)
    final inboxItemsForJson = _inboxItems.map((item) => {
      'id': item['id'],
      'title': item['title'],
      'message': item['message'],
      'stars': item['stars'],
      'type': item['type'],
      'isClaimed': item['isClaimed'],
      'timestamp': (item['timestamp'] as DateTime).toIso8601String(),
    }).toList();
    
    final inboxJson = jsonEncode(inboxItemsForJson);
    await prefs.setString('inboxItems', inboxJson);
    print('Saved ${_inboxItems.length} inbox items to storage (${inboxJson.length} chars)');
  }

  // Calculate total solved levels from all modes
  Future<int> _calculateTotalSolvedLevels() async {
    final prefs = await SharedPreferences.getInstance();
    int total = 0;
    
    // Count alpha levels (10 levels)
    for (int i = 1; i <= 10; i++) {
      if (prefs.getBool('alpha_level_${i}_completed') ?? false) {
        total++;
      }
    }
    
    // Count beta levels (15 levels)
    for (int i = 1; i <= 15; i++) {
      if (prefs.getBool('beta_level_${i}_completed') ?? false) {
        total++;
      }
    }
    
    // Count gamma levels (20 levels)
    for (int i = 1; i <= 20; i++) {
      if (prefs.getBool('gamma_level_${i}_completed') ?? false) {
        total++;
      }
    }
    
    // Count delta levels (30 levels)
    for (int i = 1; i <= 30; i++) {
      if (prefs.getBool('delta_level_${i}_completed') ?? false) {
        total++;
      }
    }
    
    return total;
  }
  
  // Calculate category breakdown progress
  Future<Map<String, double>> _calculateCategoryBreakdown() async {
    final prefs = await SharedPreferences.getInstance();
    final Map<String, double> breakdown = {};
    
    // Alpha: 10 levels total
    int alphaCompleted = 0;
    for (int i = 1; i <= 10; i++) {
      if (prefs.getBool('alpha_level_${i}_completed') ?? false) {
        alphaCompleted++;
      }
    }
    breakdown['alpha'] = alphaCompleted / 10.0;
    
    // Beta: 15 levels total
    int betaCompleted = 0;
    for (int i = 1; i <= 15; i++) {
      if (prefs.getBool('beta_level_${i}_completed') ?? false) {
        betaCompleted++;
      }
    }
    breakdown['beta'] = betaCompleted / 15.0;
    
    // Gamma: 20 levels total
    int gammaCompleted = 0;
    for (int i = 1; i <= 20; i++) {
      if (prefs.getBool('gamma_level_${i}_completed') ?? false) {
        gammaCompleted++;
      }
    }
    breakdown['gamma'] = gammaCompleted / 20.0;
    
    // Delta: 30 levels total
    int deltaCompleted = 0;
    for (int i = 1; i <= 30; i++) {
      if (prefs.getBool('delta_level_${i}_completed') ?? false) {
        deltaCompleted++;
      }
    }
    breakdown['delta'] = deltaCompleted / 30.0;
    
    return breakdown;
  }
  
  // Check if all Alpha levels are completed
  Future<bool> _areAllAlphaLevelsCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    for (int i = 1; i <= 10; i++) {
      if (!(prefs.getBool('alpha_level_${i}_completed') ?? false)) {
        return false;
      }
    }
    return true;
  }
  
  // Check if all Beta levels are completed
  Future<bool> _areAllBetaLevelsCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    for (int i = 1; i <= 15; i++) {
      if (!(prefs.getBool('beta_level_${i}_completed') ?? false)) {
        return false;
      }
    }
    return true;
  }
  
  // Check if all Gamma levels are completed
  Future<bool> _areAllGammaLevelsCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    for (int i = 1; i <= 20; i++) {
      if (!(prefs.getBool('gamma_level_${i}_completed') ?? false)) {
        return false;
      }
    }
    return true;
  }
  
  // Show locked mode dialog
  void _showLockedModeDialog(String modeName, String requiredMode) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.lock, color: Colors.orange.shade700),
            const SizedBox(width: 8),
            Text('Mode Locked'),
          ],
        ),
        content: Text(
          'You need to complete all levels in $requiredMode mode before you can access $modeName mode.',
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
  
  // Calculate overall accuracy
  // Accuracy = (completed levels) / (unlocked levels or total levels attempted)
  Future<double> _calculateOverallAccuracy() async {
    final prefs = await SharedPreferences.getInstance();
    
    int totalCompleted = 0;
    int totalUnlocked = 0;
    
    // Count Alpha levels
    for (int i = 1; i <= 10; i++) {
      final isUnlocked = i == 1 ? true : (prefs.getBool('alpha_level_${i}_unlocked') ?? false);
      if (isUnlocked) {
        totalUnlocked++;
        if (prefs.getBool('alpha_level_${i}_completed') ?? false) {
          totalCompleted++;
        }
      }
    }
    
    // Count Beta levels
    // Beta level 1 is unlocked only if all Alpha levels are completed
    bool allAlphaCompleted = true;
    for (int alphaLevel = 1; alphaLevel <= 10; alphaLevel++) {
      if (!(prefs.getBool('alpha_level_${alphaLevel}_completed') ?? false)) {
        allAlphaCompleted = false;
        break;
      }
    }
    for (int i = 1; i <= 15; i++) {
      final isUnlocked = i == 1 
          ? allAlphaCompleted 
          : (prefs.getBool('beta_level_${i}_unlocked') ?? false);
      if (isUnlocked) {
        totalUnlocked++;
        if (prefs.getBool('beta_level_${i}_completed') ?? false) {
          totalCompleted++;
        }
      }
    }
    
    // Count Gamma levels
    // Gamma level 1 is unlocked only if all Beta levels are completed
    bool allBetaCompleted = true;
    for (int betaLevel = 1; betaLevel <= 15; betaLevel++) {
      if (!(prefs.getBool('beta_level_${betaLevel}_completed') ?? false)) {
        allBetaCompleted = false;
        break;
      }
    }
    for (int i = 1; i <= 20; i++) {
      final isUnlocked = i == 1 
          ? allBetaCompleted 
          : (prefs.getBool('gamma_level_${i}_unlocked') ?? false);
      if (isUnlocked) {
        totalUnlocked++;
        if (prefs.getBool('gamma_level_${i}_completed') ?? false) {
          totalCompleted++;
        }
      }
    }
    
    // Count Delta levels
    // Delta level 1 is unlocked only if all Gamma levels are completed
    bool allGammaCompleted = true;
    for (int gammaLevel = 1; gammaLevel <= 20; gammaLevel++) {
      if (!(prefs.getBool('gamma_level_${gammaLevel}_completed') ?? false)) {
        allGammaCompleted = false;
        break;
      }
    }
    for (int i = 1; i <= 30; i++) {
      final isUnlocked = i == 1 
          ? allGammaCompleted 
          : (prefs.getBool('delta_level_${i}_unlocked') ?? false);
      if (isUnlocked) {
        totalUnlocked++;
        if (prefs.getBool('delta_level_${i}_completed') ?? false) {
          totalCompleted++;
        }
      }
    }
    
    // Calculate accuracy: completed / unlocked (or 0 if no levels unlocked)
    if (totalUnlocked == 0) {
      return 0.0;
    }
    return (totalCompleted / totalUnlocked).clamp(0.0, 1.0);
  }
  
  // Update stats from all modes (only if values actually changed)
  Future<void> _updateStatsFromModes({bool force = false}) async {
    // Prevent concurrent updates
    if (_isUpdatingStats && !force) return;
    
    _isUpdatingStats = true;
    try {
      final calculatedTotal = await _calculateTotalSolvedLevels();
      final categoryBreakdown = await _calculateCategoryBreakdown();
      final overallAccuracy = await _calculateOverallAccuracy();
      
      // Check if values actually changed
      final alphaProgress = categoryBreakdown['alpha'] ?? 0.0;
      final betaProgress = categoryBreakdown['beta'] ?? 0.0;
      final gammaProgress = categoryBreakdown['gamma'] ?? 0.0;
      final deltaProgress = categoryBreakdown['delta'] ?? 0.0;
      
      final hasChanged = force ||
          calculatedTotal != _lastTotalSolved ||
          alphaProgress != _lastAlphaProgress ||
          betaProgress != _lastBetaProgress ||
          gammaProgress != _lastGammaProgress ||
          deltaProgress != _lastDeltaProgress ||
          overallAccuracy != _lastOverallAccuracy;
      
      // Calculate user level based on total solved (every 5 levels = 1 user level)
      final newUserLevel = ((calculatedTotal / 5).floor() + 1).clamp(1, 100);
      
      // Only update if values changed
      if (hasChanged && mounted) {
        // Check if total solved increased (new puzzle completed)
        final totalSolvedIncreased = calculatedTotal > _lastTotalSolved;
        
        setState(() {
          _totalSolved = calculatedTotal;
          _alphaProgress = alphaProgress;
          _betaProgress = betaProgress;
          _gammaProgress = gammaProgress;
          _deltaProgress = deltaProgress;
          _overallAccuracy = overallAccuracy;
          _userLevel = newUserLevel;
          
          // Update cache
          _lastTotalSolved = calculatedTotal;
          _lastAlphaProgress = alphaProgress;
          _lastBetaProgress = betaProgress;
          _lastGammaProgress = gammaProgress;
          _lastDeltaProgress = deltaProgress;
          _lastOverallAccuracy = overallAccuracy;
        });
        
        // Increment today's solved if a new puzzle was completed
        if (totalSolvedIncreased) {
          await _incrementTodaySolved();
        }
        
        await _saveUserData();
        _updateStreak();
        _checkAchievements();
      }
    } finally {
      _isUpdatingStats = false;
    }
  }

  // Update streak when a level is completed
  Future<void> _updateStreak() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    // Get last play date
    final lastPlayDateString = prefs.getString('lastPlayDate');
    DateTime? lastPlayDate;
    if (lastPlayDateString != null) {
      lastPlayDate = DateTime.parse(lastPlayDateString);
      lastPlayDate = DateTime(lastPlayDate.year, lastPlayDate.month, lastPlayDate.day);
    }
    
    // If no last play date or it's a new day
    if (lastPlayDate == null) {
      // First time playing - start streak at 1
      _currentStreak = 1;
    } else if (lastPlayDate.isBefore(today)) {
      // Check if it's consecutive (yesterday)
      final yesterday = today.subtract(const Duration(days: 1));
      if (lastPlayDate.isAtSameMomentAs(yesterday)) {
        // Consecutive day - increment streak
        _currentStreak++;
      } else {
        // Streak broken - reset to 1
        _currentStreak = 1;
      }
    }
    // If same day, don't change streak (already played today)
    
    // Save last play date and streak
    await prefs.setString('lastPlayDate', today.toIso8601String());
    await prefs.setInt('currentStreak', _currentStreak);
    
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _loadUserData() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Load profile data
    _userName = prefs.getString('userName') ?? '';
    _userTitle = prefs.getString('userTitle') ?? '';
    
    // Load profile image
    final imageBase64 = prefs.getString('profileImage');
    if (imageBase64 != null) {
      _profileImageBytes = base64Decode(imageBase64);
    }
    
    // Load shop data
    final bagItemsString = prefs.getString('bagItems') ?? '';
    if (bagItemsString.isNotEmpty) {
      _bagItems = {};
      for (final item in bagItemsString.split(',')) {
        if (item.contains(':')) {
          final parts = item.split(':');
          if (parts.length == 2) {
            _bagItems[parts[0]] = int.tryParse(parts[1]) ?? 1;
          }
        }
      }
    }
    
    // Load daily purchases
    final dailyPurchasesJson = prefs.getString('dailyPurchases');
    if (dailyPurchasesJson != null) {
      final Map<String, dynamic> dailyPurchasesMap = jsonDecode(dailyPurchasesJson);
      _dailyPurchases = dailyPurchasesMap.map((key, value) => MapEntry(key, value as int));
    }
    
    // Load last reset date
    final lastResetDateString = prefs.getString('lastResetDate');
    if (lastResetDateString != null) {
      _lastResetDate = DateTime.parse(lastResetDateString);
    }
    
    // Calculate total solved from all modes instead of loading from saved value
    _totalSolved = await _calculateTotalSolvedLevels();
    
    // Calculate category breakdown and accuracy
    final categoryBreakdown = await _calculateCategoryBreakdown();
    final overallAccuracy = await _calculateOverallAccuracy();
    _alphaProgress = categoryBreakdown['alpha'] ?? 0.0;
    _betaProgress = categoryBreakdown['beta'] ?? 0.0;
    _gammaProgress = categoryBreakdown['gamma'] ?? 0.0;
    _deltaProgress = categoryBreakdown['delta'] ?? 0.0;
    _overallAccuracy = overallAccuracy;
    
    // Initialize cache with loaded values
    _lastTotalSolved = _totalSolved;
    _lastAlphaProgress = _alphaProgress;
    _lastBetaProgress = _betaProgress;
    _lastGammaProgress = _gammaProgress;
    _lastDeltaProgress = _deltaProgress;
    _lastOverallAccuracy = _overallAccuracy;
    
    // Load other user stats
    final savedCurrentStreak = prefs.getInt('currentStreak');
    final savedTotalStars = prefs.getInt('totalStars');
    
    // Check if streak should be reset (if last play was not today or yesterday)
    final lastPlayDateString = prefs.getString('lastPlayDate');
    if (lastPlayDateString != null) {
      final lastPlayDate = DateTime.parse(lastPlayDateString);
      final today = DateTime.now();
      final todayDate = DateTime(today.year, today.month, today.day);
      final lastPlayDateOnly = DateTime(lastPlayDate.year, lastPlayDate.month, lastPlayDate.day);
      final yesterday = todayDate.subtract(const Duration(days: 1));
      
      // If last play was more than 1 day ago, reset streak
      if (lastPlayDateOnly.isBefore(yesterday)) {
        _currentStreak = 0;
        await prefs.setInt('currentStreak', 0);
      } else {
        _currentStreak = savedCurrentStreak ?? 0;
      }
    } else {
      _currentStreak = savedCurrentStreak ?? 0;
    }
    
    // Check if this is first install (no saved stars or hints)
    final savedTotalHints = prefs.getInt('totalHints');
    final isFirstInstall = savedTotalStars == null && savedTotalHints == null;
    
    if (isFirstInstall) {
      // First install - set default values: 150 stars and 5 hints
      _totalStars = 150;
      _totalHints = 5;
      await prefs.setInt('totalStars', 150);
      await prefs.setInt('totalHints', 5);
      
      // FIXED: Clear ALL level completion data on first install to ensure no puzzles are marked as solved
      // Clear all alpha levels
      for (int i = 1; i <= 10; i++) {
        await prefs.remove('alpha_level_${i}_completed');
        await prefs.remove('alpha_level_${i}_unlocked');
        await prefs.remove('alpha_level_${i}_failed');
      }
      // Clear all beta levels
      for (int i = 1; i <= 15; i++) {
        await prefs.remove('beta_level_${i}_completed');
        await prefs.remove('beta_level_${i}_unlocked');
        await prefs.remove('beta_level_${i}_failed');
      }
      // Clear all gamma levels
      for (int i = 1; i <= 20; i++) {
        await prefs.remove('gamma_level_${i}_completed');
        await prefs.remove('gamma_level_${i}_unlocked');
        await prefs.remove('gamma_level_${i}_failed');
      }
      // Clear all delta levels
      for (int i = 1; i <= 30; i++) {
        await prefs.remove('delta_level_${i}_completed');
        await prefs.remove('delta_level_${i}_unlocked');
        await prefs.remove('delta_level_${i}_failed');
      }
      // Clear any saved totalSolved value
      await prefs.remove('totalSolved');
      
      // Clear inbox items on first install
      await prefs.remove('inboxItems');
      _inboxItems = [];
      print('First install: Cleared inbox items');
    } else if (savedTotalStars != null && savedTotalStars == 120) {
      // Legacy check - remove old value
      await prefs.remove('totalStars');
      _totalStars = 0;
    } else {
      _totalStars = savedTotalStars ?? 0;
    }
    
    _totalLives = prefs.getInt('totalLives') ?? 0;
    if (!isFirstInstall) {
      _totalHints = savedTotalHints ?? 0;
    }
    print('Loaded total stars: $_totalStars, lives: $_totalLives, hints: $_totalHints');
    
    // Calculate user level from total solved instead of loading saved value
    // (calculatedTotal is already calculated above)
    _userLevel = ((_totalSolved / 5).floor() + 1).clamp(1, 100);
    
    // Load purchase times
    String purchaseTimesStr = prefs.getString('purchaseTimes') ?? '';
    if (purchaseTimesStr.isNotEmpty) {
      _purchaseTimes.clear();
      purchaseTimesStr.split(',').forEach((entry) {
        if (entry.contains(':')) {
          List<String> parts = entry.split(':');
          if (parts.length == 2) {
            String itemName = parts[0];
            int timestamp = int.tryParse(parts[1]) ?? 0;
            _purchaseTimes[itemName] = DateTime.fromMillisecondsSinceEpoch(timestamp);
          }
        }
      });
    }
    
    // Load theme mode
    _isDarkMode = prefs.getBool('isDarkMode') ?? false;
    
    // Load notification settings
    _notificationsEnabled = prefs.getBool('notificationsEnabled') ?? true;
    _dailyReminders = prefs.getBool('dailyReminders') ?? true;
    _achievementAlerts = prefs.getBool('achievementAlerts') ?? true;
    _shopUpdates = prefs.getBool('shopUpdates') ?? true;
    
    // Load sound effects settings
    _soundEffectsEnabled = prefs.getBool('soundEffectsEnabled') ?? true;
    _backgroundMusicEnabled = prefs.getBool('backgroundMusicEnabled') ?? true;
    
    // Load daily goal settings
    _dailyGoal = prefs.getInt('dailyGoal') ?? 5;
    _lastDailyResetDate = prefs.getString('lastDailyResetDate') ?? '';
    _checkAndResetDailyCount(); // Check if we need to reset today's count
    _todaySolved = prefs.getInt('todaySolved') ?? 0;
    
    // Load inbox items (only if not first install)
    final inboxJson = prefs.getString('inboxItems');
    print('Loading inbox items from storage...');
    if (inboxJson != null && inboxJson.isNotEmpty && !isFirstInstall) {
      try {
        final List<dynamic> inboxList = jsonDecode(inboxJson);
        _inboxItems = inboxList.map((item) => {
          'id': item['id'],
          'title': item['title'],
          'message': item['message'],
          'stars': item['stars'],
          'type': item['type'],
          'isClaimed': item['isClaimed'],
          'timestamp': DateTime.parse(item['timestamp']),
        }).toList();
        print('Successfully loaded ${_inboxItems.length} inbox items');
        for (int i = 0; i < _inboxItems.length; i++) {
          print('  Item $i: ${_inboxItems[i]['title']} (${_inboxItems[i]['isClaimed'] ? 'claimed' : 'unclaimed'})');
        }
      } catch (e) {
        print('Error loading inbox items: $e');
        _inboxItems = [];
      }
    } else {
      print('No inbox items found in storage (json: ${inboxJson?.length ?? 0} chars)');
      _inboxItems = [];
    }
    
    // Load achievement states
    for (int i = 0; i < _achievements.length; i++) {
      final achievementId = _achievements[i]['id'] as String;
      _achievements[i]['isUnlocked'] = prefs.getBool('achievement_${achievementId}_unlocked') ?? false;
      _achievements[i]['rewardClaimed'] = prefs.getBool('achievement_${achievementId}_rewardClaimed') ?? false;
    }
    
    setState(() {}); // Update UI with loaded data
    
    // Check achievements after loading stats to sync with current progress
    _checkAchievements();
  }

  // Check if daily reset is needed (at midnight)
  void _checkDailyReset() {
    DateTime now = DateTime.now();
    if (now.day != _lastResetDate.day || now.month != _lastResetDate.month || now.year != _lastResetDate.year) {
      setState(() {
        _dailyPurchases.clear();
        _purchaseTimes.clear(); // Clear purchase times at midnight
        _lastResetDate = now;
      });
    }
  }
  
  // Check and reset daily solved count if it's a new day
  void _checkAndResetDailyCount() {
    final now = DateTime.now();
    final today = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    
    if (_lastDailyResetDate != today) {
      setState(() {
        _todaySolved = 0;
        _lastDailyResetDate = today;
      });
      _saveUserData();
    }
  }
  
  // Increment today's solved count when a puzzle is completed
  Future<void> _incrementTodaySolved() async {
    _checkAndResetDailyCount(); // Check if we need to reset first
    setState(() {
      _todaySolved++;
    });
    await _saveUserData();
  }
  
  // Toggle theme mode
  void _toggleTheme() {
    setState(() {
      _isDarkMode = !_isDarkMode;
    });
    _saveUserData();
  }

  // Smooth page transition helper (fade + slide)
  Future<void> _pushWithTransition(Widget page) async {
    await Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 280),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, animation, secondaryAnimation) => page,
        transitionsBuilder: (_, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
          final offsetTween = Tween<Offset>(begin: const Offset(0.0, 0.04), end: Offset.zero).chain(CurveTween(curve: Curves.easeOutCubic));
          final fade = Tween<double>(begin: 0.0, end: 1.0).animate(curved);
          return FadeTransition(
            opacity: fade,
            child: SlideTransition(position: curved.drive(offsetTween), child: child),
          );
        },
      ),
    );
    // Reload stars from SharedPreferences when returning from page
    _reloadStarsFromPrefs();
  }
  
  // Reload stars from SharedPreferences
  Future<void> _reloadStarsFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final savedStars = prefs.getInt('totalStars') ?? 0;
    if (savedStars != _totalStars) {
      setState(() {
        _totalStars = savedStars;
      });
      debugPrint('✅ Reloaded stars from SharedPreferences: $_totalStars');
    }
  }
  
  // Reload all user data (stars, lives, hints) from SharedPreferences
  Future<void> _reloadAllUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final savedStars = prefs.getInt('totalStars') ?? 0;
    final savedLives = prefs.getInt('totalLives') ?? 0;
    final savedHints = prefs.getInt('totalHints') ?? 0;
    
    setState(() {
      _totalStars = savedStars;
      _totalLives = savedLives;
      _totalHints = savedHints;
    });
    debugPrint('✅ Reloaded all user data - Stars: $_totalStars, Lives: $_totalLives, Hints: $_totalHints');
  }
  
  // Add item to inbox
  void _addToInbox(String title, String message, int stars, String type) {
    print('Adding to inbox: $title, $stars stars');
    setState(() {
      _inboxItems.add({
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'title': title,
        'message': message,
        'stars': stars,
        'type': type,
        'isClaimed': false,
        'timestamp': DateTime.now(),
      });
    });
    print('Inbox items count: ${_inboxItems.length}');
    
    // Save immediately to ensure persistence
    _saveUserData();
    print('Inbox items saved to storage');
    
    // Send notification when inbox item is added
    _sendInboxNotification(title, message, stars);
  }
  
  // Send notification for inbox items
  Future<void> _sendInboxNotification(String title, String message, int stars) async {
    try {
      // Check if plugin is available
      if (!await _isNotificationPluginAvailable()) {
        print('Notification plugin not available, skipping inbox notification');
        return;
      }
      
      // Use zonedSchedule instead of show() to work even when app is closed
      final scheduledTime = tz.TZDateTime.now(tz.local).add(const Duration(seconds: 1));
      final notificationId = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      
      await flutterLocalNotificationsPlugin.zonedSchedule(
        notificationId,
        '📬 New Inbox Item',
        '$title - Tap to claim $stars stars!',
        scheduledTime,
        NotificationDetails(
          android: AndroidNotificationDetails(
            'inbox_notifications',
            'Inbox Notifications',
            channelDescription: 'New inbox item notifications',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
            largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
            enableVibration: true,
            playSound: true,
            styleInformation: BigTextStyleInformation(
              'You have a new reward in your inbox!\n\n$title\n$message\n\nTap to claim $stars stars!',
              contentTitle: '📬 New Inbox Item',
              htmlFormatContentTitle: true,
              htmlFormatBigText: true,
            ),
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
            categoryIdentifier: 'inbox_category',
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: 'inbox_${DateTime.now().millisecondsSinceEpoch}',
      );
      print('Inbox notification scheduled successfully');
    } catch (e) {
      print('Failed to schedule inbox notification: $e');
    }
  }
  
  // Removed unused _showInboxDialog method

  // Claim inbox item
  void _claimInboxItem(int index) {
    if (index < _inboxItems.length && !_inboxItems[index]['isClaimed']) {
      final starsToAdd = _inboxItems[index]['stars'] as int;
      print('Claiming $starsToAdd stars. Current total: $_totalStars');
      
      setState(() {
        _inboxItems[index]['isClaimed'] = true;
        _totalStars += starsToAdd;
      });
      
      print('New total stars: $_totalStars');
      _saveUserData();
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('+$starsToAdd stars claimed! ⭐'),
          backgroundColor: CaciColors.teal,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  // Removed unused _simulatePuzzleSolved and _updateAccuracy methods
  
  // Removed unused _updateAllStats and _refreshAllStats methods

  // Removed unused _simulateStreakReset method

  // Check and unlock achievements
  Future<void> _checkAchievements() async {
    for (int i = 0; i < _achievements.length; i++) {
      final achievement = _achievements[i];
      final isUnlocked = achievement['isUnlocked'] as bool? ?? false;
      
      // Update progress for all achievements based on current stats
      double newProgress = 0.0;
      int currentValue = 0;
      
      switch (achievement['id']) {
        case 'first_puzzle':
          currentValue = _totalSolved;
          newProgress = (_totalSolved / 1).clamp(0.0, 1.0);
          break;
        case 'puzzle_master':
          currentValue = _totalSolved;
          newProgress = (_totalSolved / 50).clamp(0.0, 1.0);
          break;
        case 'streak_keeper':
          currentValue = _currentStreak;
          newProgress = (_currentStreak / 7).clamp(0.0, 1.0);
          break;
        case 'accuracy_ace':
          currentValue = (_overallAccuracy * 100).toInt();
          newProgress = ((_overallAccuracy * 100) / 90).clamp(0.0, 1.0);
          break;
        case 'level_up':
          currentValue = _userLevel;
          newProgress = (_userLevel / 10).clamp(0.0, 1.0);
          break;
        case 'star_collector':
          currentValue = _totalStars;
          newProgress = (_totalStars / 200).clamp(0.0, 1.0);
          break;
      }
      
      // Update progress and current value
      setState(() {
        _achievements[i]['progress'] = newProgress;
        _achievements[i]['current'] = currentValue;
      });
      
      // Check if should unlock
      if (!isUnlocked && newProgress >= 1.0) {
        final achievementId = achievement['id'] as String;
        setState(() {
          _achievements[i]['isUnlocked'] = true;
        });
        
        // Save achievement unlock state
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('achievement_${achievementId}_unlocked', true);
        
        // Add to inbox for reward claiming
        _addToInbox(
          '🏆 Achievement Unlocked!',
          'You unlocked "${achievement['title']}" and earned ${achievement['starReward']} stars!',
          achievement['starReward'] as int? ?? 0,
          'achievement',
        );
      }
    }
  }
  
  // Claim achievement reward
  Future<void> _claimAchievementReward(int index) async {
    final achievement = _achievements[index];
    final starReward = achievement['starReward'] as int? ?? 0;
    final rewardClaimed = achievement['rewardClaimed'] as bool? ?? false;
    
    if (!rewardClaimed) {
      final achievementId = achievement['id'] as String;
      setState(() {
        _totalStars += starReward;
        _achievements[index]['rewardClaimed'] = true;
      });
      
      // Save achievement reward claimed state
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('achievement_${achievementId}_rewardClaimed', true);
      
      _saveUserData();
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🎉 You received $starReward stars!'),
          backgroundColor: CaciColors.goldBrown,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  // Image picker functionality
  Future<void> _pickImage() async {
    try {
      if (kIsWeb) {
        // Use web-specific implementation
        await _pickImageWeb();
      } else {
        // Request storage permission first
        final PermissionStatus status = await Permission.storage.request();
        if (status != PermissionStatus.granted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Storage permission is required to select images'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 2),
            ),
          );
          return;
        }
        
        // Use standard image picker for mobile/desktop
        final XFile? image = await _picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 300,
          maxHeight: 300,
          imageQuality: 80,
        );
        
        if (image != null) {
          // Convert image to bytes for storage
          final imageBytes = await _convertImageToBytes(image.path);
          
          if (imageBytes != null) {
            setState(() {
              _profileImageBytes = imageBytes;
            });
            
            // Save data after image update
            _saveUserData();
            
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Profile picture updated and saved!'),
                backgroundColor: CaciColors.teal,
                duration: const Duration(seconds: 2),
              ),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Failed to save profile picture'),
                backgroundColor: Colors.red,
                duration: const Duration(seconds: 2),
              ),
            );
          }
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to pick image: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  // Web-specific image picker using HTML file input
  Future<void> _pickImageWeb() async {
    try {
      // Try the web image picker first
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 300,
        maxHeight: 300,
        imageQuality: 80,
      );
      
      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _profileImageBytes = bytes;
        });
        
        // Save data after image update
        _saveUserData();
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Profile picture updated!'),
            backgroundColor: CaciColors.teal,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      // If web picker fails, show informative dialog
      _showWebFilePicker();
    }
  }

  // Get emoji for item based on item name
  String _getItemEmoji(String itemName) {
    if (itemName.contains('Hint')) {
      return '💡';
    } else if (itemName.contains('Energy')) {
      return '⚡';
    } else {
      return '📦'; // Default emoji for unknown items
    }
  }

  // Get display name for item
  String _getDisplayName(String itemName) {
    if (itemName.contains('Energy')) {
      return '50 Energy';
    }
    return itemName;
  }

  // Get detailed description for item based on item name
  String _getItemDescription(String itemName) {
    if (itemName.contains('Hint')) {
      return 'Get a helpful hint to solve challenging problems! This will guide you towards the correct solution without giving away the answer completely. Perfect for when you\'re stuck on a difficult level.';
    } else if (itemName.contains('Energy')) {
      return 'Restore energy to continue playing! When you make a mistake, you\'ll lose energy. This item gives you another chance to keep your progress and continue your learning journey.';
    } else {
      return 'A special item to enhance your learning experience! Use it wisely to get the most out of your educational journey.';
    }
  }

  // Show bag dialog
  void _showBagDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
                      child: Container(
            constraints: BoxConstraints(
              minHeight: MediaQuery.of(context).size.height * 0.6,
              maxHeight: MediaQuery.of(context).size.height * 0.85,
              minWidth: MediaQuery.of(context).size.width * 0.8,
              maxWidth: MediaQuery.of(context).size.width * 0.95,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.max,
        children: [
                // Enhanced Header
          Container(
                  padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [CaciColors.teal, CaciColors.teal.withOpacity(0.8)],
                    ),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(24),
                      topRight: Radius.circular(24),
                    ),
                      ),
                      child: Row(
                        children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.inventory_2,
                        color: Colors.white,
                        size: 24,
                      ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                      Text(
                        'My Bag',
                        style: TextStyle(
                                fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                            const SizedBox(height: 4),
                            Text(
                              '${_bagItems.values.fold(0, (sum, count) => sum + count)} items',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withOpacity(0.9),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                          Icons.close,
                          color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Enhanced Content
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                  child: _bagItems.isEmpty
                      ? Container(
                          padding: const EdgeInsets.all(40),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                                Container(
                                  width: 80,
                                  height: 80,
                                  decoration: BoxDecoration(
                                    color: CaciColors.teal.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Icon(
                                Icons.inventory_2_outlined,
                                    size: 40,
                                    color: CaciColors.teal.withOpacity(0.6),
                              ),
                                ),
                                const SizedBox(height: 24),
                              Text(
                                'Your bag is empty',
                                style: TextStyle(
                                    fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: CaciColors.navyBlue,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Visit the shop to purchase items!',
                                style: TextStyle(
                                    fontSize: 16,
                                  color: CaciColors.navyBlue.withOpacity(0.7),
                                ),
                              ),
                                const SizedBox(height: 24),
                                ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    // Use a post-frame callback to avoid setState during build
                                    WidgetsBinding.instance.addPostFrameCallback((_) {
                                      setState(() {
                                        _selectedIndex = 1; // Navigate to shop
                                      });
                                    });
                                  },
                                  icon: const Icon(Icons.shopping_cart),
                                  label: const Text('Go to Shop'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: CaciColors.teal,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                ),
                              ),
                            ],
                          ),
                        )
                        : GridView.builder(
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 16,
                              mainAxisSpacing: 16,
                              childAspectRatio: 0.9,
                            ),
                          itemCount: _bagItems.length,
                          itemBuilder: (context, index) {
                              final itemName = _bagItems.keys.elementAt(index);
                              final quantity = _bagItems[itemName] ?? 1;
                              return GestureDetector(
                                onTap: () => _showBagItemDetails(itemName),
                                child: Container(
                              decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        CaciColors.beige,
                                        CaciColors.beige.withOpacity(0.8),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                      color: CaciColors.teal.withOpacity(0.2),
                                  width: 1,
                                ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.05),
                                        blurRadius: 8,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 32,
                                          height: 32,
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [CaciColors.teal, CaciColors.teal.withOpacity(0.8)],
                                            ),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Center(
                                            child: Text(
                                              _getItemEmoji(itemName),
                                              style: const TextStyle(fontSize: 16),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Flexible(
                                          child: Text(
                                            _getDisplayName(itemName),
                                            textAlign: TextAlign.center,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: CaciColors.navyBlue,
                                              height: 1.1,
                                            ),
                                          ),
                                        ),
                                        if (quantity > 1) ...[
                                          const SizedBox(height: 2),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: CaciColors.teal,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              'x$quantity',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 9,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showBagItemDetails(String itemName) async {
    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            // Use a static variable to maintain state across rebuilds
            if (!_quantityStates.containsKey(itemName)) {
              _quantityStates[itemName] = 1;
            }
            int quantity = _quantityStates[itemName]!;
            int maxQuantity = _bagItems[itemName] ?? 1;
            
            void updateQuantity(int newQuantity) {
              setState(() {
                _quantityStates[itemName] = newQuantity;
                quantity = newQuantity;
                // Update maxQuantity in real-time
                maxQuantity = _bagItems[itemName] ?? 1;
              });
            }
            
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                  decoration: BoxDecoration(
                                      color: CaciColors.teal,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: Text(
                        _getItemEmoji(itemName),
                        style: const TextStyle(fontSize: 18),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                          Expanded(
                   child: Text(
                      _getDisplayName(itemName),
                      style: TextStyle(
                        color: CaciColors.navyBlue,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.2,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(color: CaciColors.navyBlue.withOpacity(0.1), height: 1),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: CaciColors.beige,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: CaciColors.teal.withOpacity(0.15), width: 1),
                    ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                          'Description',
                          style: TextStyle(
                            color: CaciColors.navyBlue,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _getItemDescription(itemName),
                          style: TextStyle(
                            color: CaciColors.navyBlue.withOpacity(0.8),
                            height: 1.35,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Quantity Selector
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: CaciColors.teal.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: CaciColors.teal.withOpacity(0.15), width: 1),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quantity to Use',
                          style: TextStyle(
                            color: CaciColors.navyBlue,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Minus Button
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () {
                                  if (quantity > 1) {
                                    updateQuantity(quantity - 1);
                                  }
                                },
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: quantity > 1 ? CaciColors.teal : Colors.grey.withOpacity(0.3),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Icon(
                                    Icons.remove,
                                    color: quantity > 1 ? Colors.white : Colors.grey,
                                    size: 16,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            // Quantity Display
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: CaciColors.teal.withOpacity(0.3), width: 1),
                              ),
                              child: Text(
                                '$quantity',
                                  style: TextStyle(
                                            fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: CaciColors.navyBlue,
                                  ),
                                ),
                            ),
                            const SizedBox(width: 16),
                            // Plus Button
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () {
                                  if (quantity < maxQuantity) {
                                    updateQuantity(quantity + 1);
                                  }
                                },
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: quantity < maxQuantity ? CaciColors.teal : Colors.grey.withOpacity(0.3),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Icon(
                                    Icons.add,
                                    color: quantity < maxQuantity ? Colors.white : Colors.grey,
                                    size: 16,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                                Text(
                          'Available: $maxQuantity',
                                  style: TextStyle(
                                            color: CaciColors.navyBlue.withOpacity(0.6),
                            fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text('Cancel', style: TextStyle(color: CaciColors.navyBlue)),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CaciColors.teal,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) {
                        return AlertDialog(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          title: Text('Use $quantity $itemName${quantity > 1 ? 's' : ''}?', 
                            style: TextStyle(color: CaciColors.navyBlue, fontWeight: FontWeight.bold, letterSpacing: 0.2)),
                          content: Text('Are you sure you want to use $quantity $itemName${quantity > 1 ? 's' : ''} now?', 
                            style: TextStyle(color: CaciColors.navyBlue.withOpacity(0.85), height: 1.35)),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(context).pop(false),
                              child: Text('Cancel', style: TextStyle(color: CaciColors.navyBlue)),
                            ),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(backgroundColor: CaciColors.teal, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                              onPressed: () => Navigator.of(context).pop(true),
                              icon: const Icon(Icons.check, color: Colors.white, size: 18),
                              label: const Text('Yes, use', style: TextStyle(color: Colors.white)),
                            ),
                          ],
                        );
                      },
                    );

                    if (confirmed == true) {
                      // Apply the item effects based on item type
                      if (itemName.contains('Hint')) {
                        // Add hints to the game (this will be used in mode screens)
                        setState(() {
                          _totalHints += quantity;
                        });
                        // Save the updated hints immediately
                        _saveUserData();
                      } else if (itemName.contains('Energy')) {
                        // Add lives to the game (this will be used in mode screens)
                        // Each energy item gives 50 energy
                        setState(() {
                          _totalLives += quantity * 50;
                        });
                        // Save the updated energy immediately
                        _saveUserData();
                      }
                      
                      // Remove the specified quantity of items
                      final currentQuantity = _bagItems[itemName] ?? 0;
                      if (currentQuantity <= quantity) {
                        _bagItems.remove(itemName);
                      } else {
                        _bagItems[itemName] = currentQuantity - quantity;
                      }
                      
                      setState(() {
                        // Update the main app state
                      });
                      
                      Navigator.of(context).pop(); // Close the item details dialog
                      
                      // Close the My Bag dialog and reopen it to show updated quantities
                      Navigator.of(context).pop(); // Close My Bag dialog
                      _showBagDialog(); // Reopen with updated quantities
                      
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Used $quantity ${itemName.contains('Energy') ? '50 Energy' : itemName}${quantity > 1 ? 's' : ''}! ${itemName.contains('Hint') ? 'Hints added to your game!' : itemName.contains('Energy') ? 'Energy added to your game!' : ''}'),
                          backgroundColor: CaciColors.teal,
                          duration: const Duration(seconds: 3),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.play_arrow, color: Colors.white, size: 18),
                  label: const Text('Use', style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Fallback web file picker
  void _showWebFilePicker() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'Image Upload',
            style: TextStyle(
              color: CaciColors.navyBlue,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                Icons.info_outline,
                size: 64,
                color: CaciColors.teal,
              ),
              const SizedBox(height: 16),
                              Text(
                'Image picker is not fully supported in this web browser.',
                textAlign: TextAlign.center,
                        style: TextStyle(
                  color: CaciColors.navyBlue.withOpacity(0.7),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'For the best experience with image uploads, please use:',
                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                  color: CaciColors.navyBlue.withOpacity(0.6),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '• Mobile app (Android/iOS)\n• Desktop app (Windows/Mac)\n• Chrome browser with camera access',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: CaciColors.navyBlue.withOpacity(0.5),
                                ),
                              ),
                            ],
            ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'Got it',
                style: TextStyle(color: CaciColors.navyBlue),
                          ),
                        ),
                      ],
        );
      },
    );
  }

  // Helper method to get profile image widget
  Widget _getProfileImageWidget(double width, double height) {
    if (_profileImageBytes != null) {
      return Image.memory(
        _profileImageBytes!,
        fit: BoxFit.cover,
        width: width,
        height: height,
        errorBuilder: (context, error, stackTrace) {
          // If image fails to load, show default icon
          return Container(
            color: CaciColors.beige,
            child: Icon(
              Icons.person,
              size: width * 0.5,
              color: CaciColors.navyBlue,
                            ),
                          );
                        },
      );
    } else {
      return Container(
        color: CaciColors.beige,
        child: Icon(
          Icons.person,
          size: width * 0.5,
          color: CaciColors.navyBlue,
        ),
      );
    }
  }

  // Edit profile dialog
  void _showEditProfileDialog() {
    TextEditingController nameController = TextEditingController(text: _userName);
    TextEditingController titleController = TextEditingController(text: _userTitle);
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 20,
                        child: Container(
                padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white,
                              CaciColors.beige.withOpacity(0.3),
                            ],
                          ),
                ),
                child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                    // Header
                    Row(
                        children: [
                          Container(
                          padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                            color: CaciColors.teal.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.person,
                                color: CaciColors.teal,
                            size: 24,
                              ),
                        ),
                        const SizedBox(width: 12),
                              Text(
                          'Edit Profile',
                                style: TextStyle(
                            fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                    color: CaciColors.navyBlue,
                                  ),
                                ),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => Navigator.of(context).pop(),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: CaciColors.navyBlue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.close,
                              color: CaciColors.navyBlue,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Profile Picture Section
                    GestureDetector(
                      onTap: () async {
                        await _pickImage();
                        setDialogState(() {}); // Rebuild dialog after image pick
                      },
                      child: Container(
                        width: 80,
                        height: 80,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                        border: Border.all(
                                  color: CaciColors.teal,
                            width: 4,
                                ),
                        boxShadow: [
                          BoxShadow(
                              color: CaciColors.teal.withOpacity(0.3),
                              blurRadius: 15,
                              offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                        child: ClipOval(
                          child: _getProfileImageWidget(120, 120),
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 8),

                    Text(
                      'Tap to change picture',
                                style: TextStyle(
                        fontSize: 14,
                        color: CaciColors.navyBlue.withOpacity(0.7),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // Name Field
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                            color: CaciColors.navyBlue.withOpacity(0.1),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                      child: TextField(
                        controller: nameController,
                        decoration: InputDecoration(
                          labelText: 'Name',
                          hintText: 'Enter your name',
                          prefixIcon: Icon(Icons.person_outline, color: CaciColors.teal),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide.none,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide(color: CaciColors.teal, width: 2),
                          ),
                          labelStyle: TextStyle(color: CaciColors.navyBlue.withOpacity(0.7)),
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 12),

                    // Title Field
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                            color: CaciColors.navyBlue.withOpacity(0.1),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: TextField(
                        controller: titleController,
                        decoration: InputDecoration(
                          labelText: 'Title',
                          hintText: 'Enter your title',
                          prefixIcon: Icon(Icons.work_outline, color: CaciColors.teal),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide.none,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide(color: CaciColors.teal, width: 2),
                          ),
                          labelStyle: TextStyle(color: CaciColors.navyBlue.withOpacity(0.7)),
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 16),

                    // Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(color: CaciColors.navyBlue.withOpacity(0.3)),
                              ),
                            ),
                            child: Text(
                              'Cancel',
                                style: TextStyle(
                                color: CaciColors.navyBlue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              setState(() {
                                _userName = nameController.text.isNotEmpty ? nameController.text : '';
                                _userTitle = titleController.text.isNotEmpty ? titleController.text : '';
                              });
                              
                              // Add reward to inbox instead of giving directly
                              _addToInbox(
                                'Profile Updated!',
                                'Great job customizing your profile!',
                                50,
                                'reward'
                              );
                              
                              // Save data after profile update
                              _saveUserData();
                              
                              Navigator.of(context).pop();
                              
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Profile updated! Check your inbox for rewards! 📬'),
                                  backgroundColor: CaciColors.teal,
                                  duration: const Duration(seconds: 3),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: CaciColors.teal,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 3,
                            ),
                            child: Text(
                              'Save Changes',
                                style: TextStyle(
                                fontWeight: FontWeight.w600,
                                ),
                              ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // Purchase method (kept for potential future use)
  // ignore: unused_element
  void _purchaseItem(String itemName, int price, {int dailyLimit = 1}) {
    _checkDailyReset(); // Check if reset is needed
    
    int currentPurchases = _dailyPurchases[itemName] ?? 0;
    
    if (_totalStars >= price && currentPurchases < dailyLimit) {
      setState(() {
        _totalStars -= price;
        _dailyPurchases[itemName] = currentPurchases + 1;
        _bagItems[itemName] = (_bagItems[itemName] ?? 0) + 1;
      });
      
      // Save data after purchase
      _saveUserData();
      
      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Successfully purchased $itemName! Added to your bag.'),
          backgroundColor: CaciColors.teal,
          duration: const Duration(seconds: 2),
        ),
      );
    } else if (currentPurchases >= dailyLimit) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Daily limit reached for $itemName! Try again tomorrow.'),
          backgroundColor: Colors.orange,
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Not enough stars! You need ${price - _totalStars} more stars.'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    print('MainContent build method called');
    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: false, // Prevent keyboard from affecting layout
      body: Column(
        children: [
          // Header Section
                    Container(
            padding: const EdgeInsets.fromLTRB(20, 36, 20, 20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                  CaciColors.navyBlue,
                  CaciColors.lightBlue,
                  CaciColors.teal,
                ],
                stops: const [0.0, 0.6, 1.0],
              ),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
              boxShadow: [
                BoxShadow(
                  color: CaciColors.navyBlue.withOpacity(0.4),
                  blurRadius: 25,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              children: [
                // User Profile
                GestureDetector(
                  onTap: _showEditProfileDialog,
                  child: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: CaciColors.goldBrown,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withOpacity(0.3),
                        width: 2,
                      ),
                    ),
                    child: _profileImageBytes != null
                        ? ClipOval(
                            child: _getProfileImageWidget(50, 50),
                          )
                        : const Icon(
                            Icons.person,
                            color: Colors.white,
                            size: 30,
                          ),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                      child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                        '${_getTimeBasedGreeting()}, $_userName',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                          color: Colors.white,
                            ),
                          ),
                          Text(
                        _userTitle,
                            style: TextStyle(
                              fontSize: 14,
                          color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                // Points Display
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: CaciColors.goldBrown,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.star,
                        color: Colors.white,
                        size: 16,
                      ),
                      SizedBox(width: 4),
                      Text(
                        '$_totalStars',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
          
          // Main Content Area
          Expanded(
              child: _selectedIndex == 0
                  ? _buildHomePage()
                  : _selectedIndex == 4
                  ? _buildInboxPage()
                : _buildOtherPage(_selectedIndex),
          ),
          
          // Bottom Navigation
          Container(
            height: 86,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
              boxShadow: [
                BoxShadow(
                  color: CaciColors.navyBlue.withOpacity(0.2),
                  blurRadius: 30,
                  offset: const Offset(0, -8),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(Icons.home, 'Home', 0),
                _buildNavItem(Icons.emoji_events, 'Challenges', 1),
                _buildNavItem(Icons.bar_chart, 'Stats', 2),
                _buildNavItem(Icons.shopping_bag, 'Shop', 3),
                _buildNavItem(Icons.inbox, 'Inbox', 4),
                _buildNavItem(Icons.person, 'Profile', 5),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Removed unused _buildCategoryCard method

  // Removed unused _buildAchievementsCard method

  // Removed unused _buildBadge method

  // Removed unused _buildPerformanceSummaryCard method

  // Removed unused _buildStatItem method


  Widget _buildInboxPage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Modern Header Section
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  CaciColors.navyBlue.withOpacity(0.9),
                  CaciColors.teal.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: CaciColors.navyBlue.withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.inbox,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '📬 Inbox',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          shadows: [
                            Shadow(
                              color: Colors.black.withOpacity(0.3),
                              offset: const Offset(0, 2),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Claim your rewards and notifications',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withOpacity(0.9),
                          shadows: [
                            Shadow(
                              color: Colors.black.withOpacity(0.2),
                              offset: const Offset(0, 1),
                              blurRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Inbox Items
          if (_inboxItems.isEmpty)
            Container(
              padding: const EdgeInsets.all(40),
              decoration: BoxDecoration(
                color: CaciColors.beige,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: CaciColors.teal.withOpacity(0.3),
                  width: 1,
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.inbox_outlined,
                    size: 64,
                    color: CaciColors.teal.withOpacity(0.5),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No notifications yet',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: CaciColors.navyBlue,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Complete actions to receive rewards!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: CaciColors.navyBlue.withOpacity(0.7),
                    ),
                  ),
                ],
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _inboxItems.length,
              itemBuilder: (context, index) {
                final item = _inboxItems[index];
                final isClaimed = item['isClaimed'] as bool;
                
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: isClaimed ? null : () => _claimInboxItem(index),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isClaimed ? CaciColors.beige.withOpacity(0.5) : CaciColors.beige,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isClaimed 
                                ? CaciColors.navyBlue.withOpacity(0.2)
                                : CaciColors.teal.withOpacity(0.3),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: CaciColors.navyBlue.withOpacity(0.1),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: isClaimed 
                                    ? CaciColors.navyBlue.withOpacity(0.3)
                                    : CaciColors.teal,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                isClaimed ? Icons.check : Icons.star,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item['title'],
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: isClaimed 
                                          ? CaciColors.navyBlue.withOpacity(0.6)
                                          : CaciColors.navyBlue,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item['message'],
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: CaciColors.navyBlue.withOpacity(0.7),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.star,
                                        size: 14,
                                        color: CaciColors.goldBrown,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '+${item['stars']} stars',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: CaciColors.goldBrown,
                                        ),
                                      ),
                                      const Spacer(),
                                      if (isClaimed)
                                        Text(
                                          'Claimed',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: CaciColors.teal,
                                          ),
                                        )
                                      else
                                        Text(
                                          'Tap to claim',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: CaciColors.teal,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildHomePage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Area - Greeting and User Info
          _buildTopArea(),
          
          const SizedBox(height: 24),
          
          // Quick Stats Row
          _buildQuickStatsRow(),
          
          const SizedBox(height: 24),
          
          // Today's Challenge Card
          _buildTodaysChallengeCard(),
          
          const SizedBox(height: 16),
          
          // Progress Tracker Card
          _buildProgressTrackerCard(),
          
          const SizedBox(height: 16),
          
          // Learning Paths Grid
          _buildLearningPathsGrid(),
          
          const SizedBox(height: 16),
          
          // Achievements Section
          _buildAchievementsSection(),
          
          const SizedBox(height: 24),
          
          // Performance Summary
          _buildPerformanceSummary(),
          
          const SizedBox(height: 100), // Space for bottom nav
        ],
      ),
    );
  }

  // List of motivational quotes
  final List<String> _motivationalQuotes = [
    'Every problem solved is a step closer to mastery!',
    'Mathematics is the language of the universe - speak it fluently!',
    'Your potential is limitless - keep solving, keep growing!',
    'The only way to learn mathematics is to do mathematics!',
    'Success is the sum of small efforts repeated day in and day out.',
    'Mathematics is not about numbers, it\'s about thinking!',
    'Challenge yourself today, celebrate progress tomorrow!',
    'In mathematics, you don\'t understand things, you just get used to them.',
    'The expert in anything was once a beginner - keep going!',
    'Mathematics is the music of reason - play your best!',
    'Each puzzle you solve makes you stronger and smarter!',
    'Learning is a treasure that will follow you everywhere!',
    'Don\'t count the days, make the days count with math!',
    'Mathematics is the key that unlocks the door to the universe.',
    'Practice doesn\'t make perfect, it makes permanent - practice well!',
    'Mathematics is the art of giving the same name to different things.',
    'The study of mathematics is like air to the mind - essential for growth!',
    'Every equation is a story waiting to be solved by you!',
    'Mathematics is the foundation of all sciences - build it strong!',
    'Your brain is a muscle - exercise it with mathematics every day!',
    'Mathematics teaches you to think logically and solve problems creatively!',
    'The beauty of mathematics lies in its simplicity and elegance!',
    'Mathematics is not just about getting the right answer - it\'s about the journey!',
    'Every mistake in math is a stepping stone to understanding!',
    'Mathematics is the poetry of logical ideas - write your own poem!',
    'The more you practice mathematics, the more confident you become!',
    'Mathematics is the language in which God has written the universe!',
    'Your mathematical journey is unique - embrace the challenges!',
    'Mathematics is the science of patterns - find your own patterns!',
    'Every problem has a solution - you just need to find the right approach!',
    'Mathematics is not a spectator sport - dive in and participate!',
    'The best way to learn mathematics is to teach it to someone else!',
    'Mathematics is the art of making the complex simple!',
    'Your mathematical skills are like a muscle - they grow stronger with use!',
    'Mathematics is the foundation of innovation and progress!',
    'Every mathematical concept you learn opens new doors of possibility!',
    'Mathematics is the bridge between imagination and reality!',
    'The more you understand mathematics, the more you understand the world!',
    'Mathematics is not about memorizing formulas - it\'s about understanding concepts!',
    'Your mathematical journey is a marathon, not a sprint - pace yourself!',
    'Mathematics is the key to unlocking your full potential!',
    'Every mathematical problem is an opportunity to grow and learn!',
    'Mathematics is the art of making the impossible possible!',
    'Your mathematical skills are your superpower - use them wisely!',
    'Mathematics is the foundation of critical thinking and problem-solving!',
    'Every mathematical concept you master makes you more powerful!',
    'Mathematics is the language of logic - speak it fluently!',
    'Your mathematical journey is filled with discoveries and breakthroughs!',
    'Mathematics is the art of turning problems into solutions!',
    'Every mathematical challenge you face makes you stronger!',
    'Mathematics is the key to understanding the mysteries of the universe!',
    'Your mathematical skills are your greatest asset - invest in them!',
    'Mathematics is the foundation of all technological advancement!',
    'Every mathematical problem solved is a victory worth celebrating!',
    'Mathematics is the art of making sense of the world around us!',
    'Your mathematical journey is a story of growth, discovery, and achievement!',
  ];

  // Get a random motivational quote
  String _getRandomQuote() {
    final random = Random();
    return _motivationalQuotes[random.nextInt(_motivationalQuotes.length)];
  }

  Widget _buildTopArea() {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 400;
    
    return Container(
      padding: EdgeInsets.all(isSmallScreen ? 16 : 20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _getRandomQuote(),
            style: TextStyle(
              fontSize: 16,
              color: CaciColors.navyBlue.withOpacity(0.8),
              fontStyle: FontStyle.italic,
              fontFamily: 'Poppins',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStatsRow() {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 400;
    
    return Row(
      children: [
        Expanded(child: _buildStatCard('Puzzles Solved', '$_totalSolved', Icons.extension, CaciColors.teal)),
        SizedBox(width: isSmallScreen ? 8 : 12),
        Expanded(child: _buildStatCard('Accuracy', '${(_overallAccuracy * 100).toInt()}%', Icons.track_changes, CaciColors.goldBrown)),
        SizedBox(width: isSmallScreen ? 8 : 12),
        Expanded(child: _buildStatCard('Level', '$_userLevel', Icons.trending_up, CaciColors.lightBlue)),
      ],
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.9),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: CaciColors.navyBlue,
              fontFamily: 'Poppins',
            ),
          ),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: CaciColors.navyBlue.withOpacity(0.7),
              fontFamily: 'Poppins',
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildTodaysChallengeCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: CaciColors.goldBrown.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.emoji_events, color: CaciColors.goldBrown, size: 24),
              ),
              const SizedBox(width: 12),
              const Text(
                '🎯 Today\'s Goal',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: CaciColors.navyBlue,
                  fontFamily: 'Poppins',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            _todaySolved >= _dailyGoal 
                ? '🎉 Goal Achieved!' 
                : 'Solve $_dailyGoal puzzles today',
            style: TextStyle(
              fontSize: 16,
              color: CaciColors.navyBlue,
              fontFamily: 'Poppins',
              fontWeight: _todaySolved >= _dailyGoal ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: LinearProgressIndicator(
                  value: _dailyGoal > 0 ? (_todaySolved / _dailyGoal).clamp(0.0, 1.0) : 0.0,
                  backgroundColor: CaciColors.teal.withOpacity(0.3),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    _todaySolved >= _dailyGoal ? CaciColors.goldBrown : CaciColors.teal,
                  ),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$_todaySolved/$_dailyGoal',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: CaciColors.navyBlue,
                  fontFamily: 'Poppins',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: () {
              // Navigate to first available mode or show mode selection
              setState(() {
                _selectedIndex = 1; // Navigate to challenges/modes page
              });
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: _todaySolved >= _dailyGoal 
                      ? [CaciColors.goldBrown, CaciColors.goldBrown.withOpacity(0.8)]
                      : [CaciColors.teal, CaciColors.lightBlue],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _todaySolved >= _dailyGoal 
                    ? 'Goal Complete! 🎉' 
                    : 'Continue Challenge',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  fontFamily: 'Poppins',
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressTrackerCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 80,
                height: 80,
                child: CircularProgressIndicator(
                  value: 0.0, // No progress initially
                  strokeWidth: 6,
                  backgroundColor: CaciColors.teal.withOpacity(0.3),
                  valueColor: const AlwaysStoppedAnimation<Color>(CaciColors.teal),
                ),
              ),
              Column(
                children: [
                  Text(
                    '0%', // No progress initially
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: CaciColors.navyBlue,
                      fontFamily: 'Poppins',
                    ),
                  ),
                  Text(
                    'XP',
                    style: TextStyle(
                      fontSize: 12,
                      color: CaciColors.navyBlue.withOpacity(0.7),
                      fontFamily: 'Poppins',
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Level $_userLevel → ${_userLevel + 1}',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: CaciColors.navyBlue,
                    fontFamily: 'Poppins',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Keep solving puzzles to level up!',
                  style: TextStyle(
                    fontSize: 14,
                    color: CaciColors.navyBlue.withOpacity(0.7),
                    fontFamily: 'Poppins',
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: CaciColors.teal.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '🔥 $_currentStreak-day streak',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: CaciColors.navyBlue,
                      fontFamily: 'Poppins',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLearningPathsGrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Learning Paths',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
            fontFamily: 'Poppins',
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final screenWidth = constraints.maxWidth;
            final isSmallScreen = screenWidth < 400;
            
            return GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              crossAxisSpacing: isSmallScreen ? 6 : 8,
              mainAxisSpacing: isSmallScreen ? 6 : 8,
              childAspectRatio: isSmallScreen ? 2.0 : 2.2,
              children: [
                _buildLearningPathCard('Alpha', Icons.abc, Colors.teal, _alphaProgress),
                _buildLearningPathCard('Beta', Icons.functions, Colors.amber, _betaProgress),
                _buildLearningPathCard('Gamma', Icons.calculate, Colors.blue, _gammaProgress),
                _buildLearningPathCard('Delta', Icons.science, Colors.teal, _deltaProgress),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildLearningPathCard(String name, IconData icon, Color color, double progress) {
    // Check if mode is locked
    bool isLocked = false;
    String requiredMode = '';
    switch (name) {
      case 'Alpha':
        isLocked = false; // Alpha is always unlocked
        break;
      case 'Beta':
        // Will check async, but for UI we'll show as potentially locked
        isLocked = true; // Assume locked, will check on tap
        requiredMode = 'Alpha';
        break;
      case 'Gamma':
        isLocked = true;
        requiredMode = 'Beta';
        break;
      case 'Delta':
        isLocked = true;
        requiredMode = 'Gamma';
        break;
    }
    
    return FutureBuilder<bool>(
      future: name == 'Alpha' 
        ? Future.value(true) 
        : name == 'Beta' 
          ? _areAllAlphaLevelsCompleted()
          : name == 'Gamma'
            ? _areAllBetaLevelsCompleted()
            : _areAllGammaLevelsCompleted(),
      builder: (context, snapshot) {
        final isUnlocked = snapshot.data ?? false;
        final actuallyLocked = name != 'Alpha' && !isUnlocked;
        
        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            splashColor: actuallyLocked ? Colors.grey.withOpacity(0.1) : color.withOpacity(0.15),
            highlightColor: actuallyLocked ? Colors.grey.withOpacity(0.05) : color.withOpacity(0.05),
            onTap: () {
          Widget page;
          switch (name) {
            case 'Alpha':
              page = AlphaPage(
                initialLives: _totalLives,
                initialHints: _totalHints,
                totalStars: _totalStars,
                onStateChanged: (lives, hints) {
                  setState(() {
                    _totalLives = lives;
                    _totalHints = hints;
                  });
                  _saveUserData();
                },
              );
              _pushWithTransition(page).then((_) async {
                await _reloadAllUserData();
                await _updateStatsFromModes(force: true);
                if (mounted) setState(() {}); // Force UI refresh
              });
              return;
            case 'Beta':
              // Check if all Alpha levels are completed
              _areAllAlphaLevelsCompleted().then((isUnlocked) {
                if (!isUnlocked) {
                  _showLockedModeDialog('Beta', 'Alpha');
                  return;
                }
                final page = BetaPage(
                  initialLives: _totalLives,
                  initialHints: _totalHints,
                  totalStars: _totalStars,
                  onStateChanged: (lives, hints) {
                    setState(() {
                      _totalLives = lives;
                      _totalHints = hints;
                    });
                    _saveUserData();
                  },
                  onStarsChanged: (stars) {
                    setState(() {
                      _totalStars = stars;
                    });
                    _saveUserData();
                  },
                );
                _pushWithTransition(page).then((_) async {
                  await _reloadAllUserData();
                  await _updateStatsFromModes(force: true);
                  if (mounted) setState(() {}); // Force UI refresh
                });
              });
              return;
            case 'Gamma':
              // Check if all Beta levels are completed
              _areAllBetaLevelsCompleted().then((isUnlocked) {
                if (!isUnlocked) {
                  _showLockedModeDialog('Gamma', 'Beta');
                  return;
                }
                final page = GammaPage(
                  initialLives: _totalLives,
                  initialHints: _totalHints,
                  totalStars: _totalStars,
                  onStateChanged: (lives, hints) {
                    setState(() {
                      _totalLives = lives;
                      _totalHints = hints;
                    });
                    _saveUserData();
                  },
                  onStarsChanged: (stars) {
                    setState(() {
                      _totalStars = stars;
                    });
                    _saveUserData();
                  },
                );
                _pushWithTransition(page).then((_) async {
                  await _reloadAllUserData();
                  await _updateStatsFromModes(force: true);
                  if (mounted) setState(() {}); // Force UI refresh
                });
              });
              return;
            case 'Delta':
              // Check if all Gamma levels are completed
              _areAllGammaLevelsCompleted().then((isUnlocked) {
                if (!isUnlocked) {
                  _showLockedModeDialog('Delta', 'Gamma');
                  return;
                }
                final page = DeltaPage(
                  initialLives: _totalLives,
                  initialHints: _totalHints,
                  totalStars: _totalStars,
                  onStateChanged: (lives, hints) {
                    setState(() {
                      _totalLives = lives;
                      _totalHints = hints;
                    });
                    _saveUserData();
                  },
                  onStarsChanged: (stars) {
                    setState(() {
                      _totalStars = stars;
                    });
                    _saveUserData();
                  },
                );
                _pushWithTransition(page).then((_) async {
                  await _reloadAllUserData();
                  await _updateStatsFromModes(force: true);
                  if (mounted) setState(() {}); // Force UI refresh
                });
              });
              return;
            default:
              page = const AlphaPage();
          }
          _pushWithTransition(page).then((_) {
            _reloadStarsFromPrefs();
            _updateStatsFromModes(force: true);
          });
            },
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: actuallyLocked ? Colors.grey.shade200 : Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: actuallyLocked 
                      ? Colors.grey.withOpacity(0.1)
                      : Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: actuallyLocked 
                                ? Colors.grey.withOpacity(0.2)
                                : color.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Icon(
                              icon, 
                              color: actuallyLocked ? Colors.grey : color, 
                              size: 16
                            ),
                          ),
                          const Spacer(),
                          if (!actuallyLocked)
                            Text(
                              '${(progress * 100).toInt()}%',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: color,
                                fontFamily: 'Poppins',
                              ),
                            )
                          else
                            Icon(
                              Icons.lock,
                              color: Colors.grey.shade600,
                              size: 16,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        name,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: actuallyLocked 
                            ? Colors.grey.shade600
                            : CaciColors.navyBlue,
                          fontFamily: 'Poppins',
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (!actuallyLocked)
                        LinearProgressIndicator(
                          value: progress,
                          backgroundColor: color.withOpacity(0.2),
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                          minHeight: 4,
                          borderRadius: BorderRadius.circular(2),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            'Complete $requiredMode first',
                            style: TextStyle(
                              fontSize: 9,
                              color: Colors.grey.shade600,
                              fontFamily: 'Poppins',
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                  if (actuallyLocked)
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAchievementsSection() {
    final unlockedCount = _achievements.where((achievement) => achievement['isUnlocked'] == true).length;
    final totalCount = _achievements.length;
    final progress = unlockedCount / totalCount;
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                '🏆 Achievements',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: CaciColors.navyBlue,
                  fontFamily: 'Poppins',
                ),
              ),
              const Spacer(),
              Text(
                '$unlockedCount/$totalCount unlocked',
                style: TextStyle(
                  fontSize: 14,
                  color: CaciColors.navyBlue.withOpacity(0.7),
                  fontFamily: 'Poppins',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LinearProgressIndicator(
            value: progress,
            backgroundColor: CaciColors.teal.withOpacity(0.3),
            valueColor: const AlwaysStoppedAnimation<Color>(CaciColors.goldBrown),
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 90,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _achievements.length,
              itemBuilder: (context, index) {
                final achievement = _achievements[index];
                return _buildAchievementCard(achievement);
              },
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildAchievementCard(Map<String, dynamic> achievement) {
    final isUnlocked = achievement['isUnlocked'] as bool? ?? false;
    final progress = achievement['progress'] as double? ?? 0.0;
    final color = achievement['color'] as Color? ?? Colors.grey;
    final icon = achievement['icon'] as IconData? ?? Icons.help;
    final title = achievement['title'] as String? ?? 'Unknown';
    final description = achievement['description'] as String? ?? 'No description';
    final current = achievement['current'] as int? ?? 0;
    final target = achievement['target'] as int? ?? 1;
    final starReward = achievement['starReward'] as int? ?? 0;
    final rewardClaimed = achievement['rewardClaimed'] as bool? ?? false;
    
    return Container(
      width: 110,
      height: 90,
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        color: isUnlocked ? color.withOpacity(0.1) : Colors.grey.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isUnlocked ? color.withOpacity(0.3) : Colors.grey.withOpacity(0.3),
          width: 1,
        ),
        boxShadow: isUnlocked ? [
          BoxShadow(
            color: color.withOpacity(0.2),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ] : null,
      ),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isUnlocked ? color : Colors.grey,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Icon(
                    icon,
                    color: Colors.white,
                    size: 12,
                  ),
                ),
                const Spacer(),
                if (isUnlocked)
                  Icon(
                    rewardClaimed ? Icons.check_circle : Icons.star,
                    color: rewardClaimed ? Colors.green : color,
                    size: 12,
                  )
                else
                  Icon(
                    Icons.lock,
                    color: Colors.grey,
                    size: 12,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: isUnlocked ? CaciColors.navyBlue : Colors.grey,
                fontFamily: 'Poppins',
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              description,
              style: TextStyle(
                fontSize: 8,
                color: isUnlocked ? CaciColors.navyBlue.withOpacity(0.7) : Colors.grey,
                fontFamily: 'Poppins',
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            if (!isUnlocked) ...[
              LinearProgressIndicator(
                value: progress,
                backgroundColor: Colors.grey.withOpacity(0.3),
                valueColor: AlwaysStoppedAnimation<Color>(color),
                minHeight: 1.5,
                borderRadius: BorderRadius.circular(1),
              ),
              const SizedBox(height: 1),
              Text(
                '$current/$target',
                style: TextStyle(
                  fontSize: 7,
                  color: Colors.grey,
                  fontFamily: 'Poppins',
                ),
              ),
            ] else if (isUnlocked && !rewardClaimed) ...[
              // Show claim button for unlocked but unclaimed achievements
              SizedBox(
                width: double.infinity,
                height: 16,
                child: ElevatedButton(
                  onPressed: () => _claimAchievementReward(_achievements.indexOf(achievement)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: color,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    'Claim $starReward⭐',
                    style: const TextStyle(
                      fontSize: 7,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Poppins',
                    ),
                  ),
                ),
              ),
            ] else if (isUnlocked && rewardClaimed) ...[
              // Show claimed status
              Container(
                width: double.infinity,
                height: 16,
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.green.withOpacity(0.3)),
                ),
                child: const Center(
                  child: Text(
                    'Claimed',
                    style: TextStyle(
                      fontSize: 7,
                      color: Colors.green,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Poppins',
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPerformanceSummary() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Performance Summary',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: CaciColors.navyBlue,
              fontFamily: 'Poppins',
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildPerformanceItem(
                Icons.trending_up,
                'Solved',
                '$_totalSolved',
              ),
              const SizedBox(width: 20),
              _buildPerformanceItem(
                Icons.local_fire_department,
                'Streak',
                '$_currentStreak days',
              ),
              const SizedBox(width: 20),
              _buildPerformanceItem(
                Icons.check_circle,
                'Accuracy',
                '${(_overallAccuracy * 100).toStringAsFixed(1)}%',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPerformanceItem(IconData icon, String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: CaciColors.teal.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: CaciColors.teal, size: 24),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: CaciColors.navyBlue,
              fontFamily: 'Poppins',
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: CaciColors.navyBlue.withOpacity(0.7),
              fontFamily: 'Poppins',
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }


  Widget _buildOtherPage(int index) {
    if (index == 1) {
        return _buildChallengesPage();
    } else if (index == 2) {
      return _buildStatsPage();
    } else if (index == 3) {
      return _buildShopPage();
    } else if (index == 5) {
      return _buildProfilePage();
    }
    
    String pageName = '';
    IconData pageIcon = Icons.home;
    
    switch (index) {
      default:
        pageName = 'Home';
        pageIcon = Icons.home;
        break;
    }
    
    return Container(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: CaciColors.goldBrown,
                shape: BoxShape.circle,
              ),
              child: Icon(
                pageIcon,
                size: 50,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              pageName,
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: CaciColors.navyBlue,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Coming Soon!',
              style: TextStyle(
                fontSize: 18,
                color: CaciColors.navyBlue.withOpacity(0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChallengesPage() {
    return SingleChildScrollView(
        padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Modern Header Section
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  CaciColors.navyBlue.withOpacity(0.9),
                  CaciColors.teal.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: CaciColors.navyBlue.withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.emoji_events,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                        '🏆 Challenges',
              style: TextStyle(
                          fontSize: 22,
                fontWeight: FontWeight.bold,
                          color: Colors.white,
                          shadows: [
                            Shadow(
                              color: Colors.black.withOpacity(0.3),
                              offset: const Offset(0, 2),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Test your skills with exciting challenges',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withOpacity(0.9),
                          shadows: [
                            Shadow(
                              color: Colors.black.withOpacity(0.2),
                              offset: const Offset(0, 1),
                              blurRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
            const SizedBox(height: 20),
          
            // Challenge a Friend Card
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ChallengeFriendPage()),
              );
            },
            child: Container(
                  width: double.infinity,
            padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: CaciColors.beige,
              borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                  width: 50,
                  height: 50,
                        decoration: BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                        ),
                  child: Icon(
                          Icons.people,
                          color: Colors.white,
                    size: 24,
                        ),
                      ),
                const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                          children: [
                            Text(
                            'Challenge a Friend',
                              style: TextStyle(
                              fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: CaciColors.navyBlue,
                              ),
                            ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.psychology,
                            color: Colors.red,
                            size: 20,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                            Text(
                              'Player 1 vs Player 2: Who solves it faster?',
                              style: TextStyle(
                                fontSize: 14,
                                color: CaciColors.navyBlue.withOpacity(0.7),
                              ),
                            ),
                          ],
                        ),
                      ),
                Stack(
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: Colors.blue,
                          child: Icon(Icons.person, color: Colors.white, size: 12),
                        ),
                        Transform.translate(
                          offset: const Offset(-8, 0),
                          child: CircleAvatar(
                            radius: 12,
                            backgroundColor: Colors.pink,
                            child: Icon(Icons.person, color: Colors.white, size: 12),
                          ),
                        ),
                        Transform.translate(
                          offset: const Offset(-8, 0),
                          child: CircleAvatar(
                            radius: 12,
                            backgroundColor: Colors.orange,
                            child: Icon(Icons.person, color: Colors.white, size: 12),
                          ),
                        ),
                      ],
                    ),
                    Positioned(
                      right: 0,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '1',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Modes Section
          Text(
            'Modes',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              shadows: [
                Shadow(
                  color: Colors.black.withOpacity(0.3),
                  offset: const Offset(0, 2),
                  blurRadius: 4,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          
          // Mode Cards
          Column(
            children: [
              _buildDetailedModeCard('Alpha', 'Basic puzzles for beginners', Icons.school, CaciColors.teal, 'Easy'),
              const SizedBox(height: 12),
              _buildDetailedModeCard('Beta', 'Intermediate level challenges', Icons.trending_up, CaciColors.goldBrown, 'Medium'),
              const SizedBox(height: 12),
              _buildDetailedModeCard('Gamma', 'Advanced problem solving', Icons.psychology, CaciColors.lightBlue, 'Hard'),
              const SizedBox(height: 12),
              _buildDetailedModeCard('Delta', 'Expert level mastery', Icons.star, CaciColors.navyBlue, 'Expert'),
            ],
          ),
        ],
      ),
    );
  }

  // Removed unused _buildChallengeCard method

  Widget _buildDetailedModeCard(String title, String description, IconData icon, Color color, String difficulty) {
    // Determine which prerequisite mode is needed
    String? requiredMode;
    Future<bool>? unlockCheck;
    if (title == 'Alpha') {
      unlockCheck = Future.value(true); // Alpha is always unlocked
    } else if (title == 'Beta') {
      requiredMode = 'Alpha';
      unlockCheck = _areAllAlphaLevelsCompleted();
    } else if (title == 'Gamma') {
      requiredMode = 'Beta';
      unlockCheck = _areAllBetaLevelsCompleted();
    } else if (title == 'Delta') {
      requiredMode = 'Gamma';
      unlockCheck = _areAllGammaLevelsCompleted();
    } else {
      unlockCheck = Future.value(true);
    }
    
    return FutureBuilder<bool>(
      future: unlockCheck,
      builder: (context, snapshot) {
        final isUnlocked = snapshot.data ?? false;
        final isLocked = title != 'Alpha' && !isUnlocked;
        
        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            splashColor: isLocked ? Colors.grey.withOpacity(0.1) : color.withOpacity(0.15),
            highlightColor: isLocked ? Colors.grey.withOpacity(0.05) : color.withOpacity(0.05),
            onTap: () {
          Widget page;
          switch (title) {
            case 'Alpha':
              page = AlphaPage(
                initialLives: _totalLives,
                initialHints: _totalHints,
                totalStars: _totalStars,
                onStateChanged: (lives, hints) {
                  setState(() {
                    _totalLives = lives;
                    _totalHints = hints;
                  });
                  _saveUserData();
                },
                onStarsChanged: (stars) {
                  setState(() {
                    _totalStars = stars;
                  });
                  _saveUserData();
                },
              );
              _pushWithTransition(page).then((_) {
                // Reload stars and update stats when returning from Alpha page
                _reloadStarsFromPrefs();
                _updateStatsFromModes(force: true); // Force update when returning from mode
              });
              return;
            case 'Beta':
              // Check if all Alpha levels are completed
              _areAllAlphaLevelsCompleted().then((isUnlocked) {
                if (!isUnlocked) {
                  _showLockedModeDialog('Beta', 'Alpha');
                  return;
                }
                final page = BetaPage(
                  initialLives: _totalLives,
                  initialHints: _totalHints,
                  totalStars: _totalStars,
                  onStateChanged: (lives, hints) {
                    setState(() {
                      _totalLives = lives;
                      _totalHints = hints;
                    });
                    _saveUserData();
                  },
                  onStarsChanged: (stars) {
                    setState(() {
                      _totalStars = stars;
                    });
                    _saveUserData();
                  },
                );
                _pushWithTransition(page).then((_) async {
                  // Reload all user data and update stats when returning from Beta page
                  await _reloadAllUserData();
                  await _updateStatsFromModes(force: true);
                  if (mounted) setState(() {}); // Force UI refresh
                });
              });
              return;
            case 'Gamma':
              // Check if all Beta levels are completed
              _areAllBetaLevelsCompleted().then((isUnlocked) {
                if (!isUnlocked) {
                  _showLockedModeDialog('Gamma', 'Beta');
                  return;
                }
                final page = GammaPage(
                  initialLives: _totalLives,
                  initialHints: _totalHints,
                  totalStars: _totalStars,
                  onStateChanged: (lives, hints) {
                    setState(() {
                      _totalLives = lives;
                      _totalHints = hints;
                    });
                    _saveUserData();
                  },
                  onStarsChanged: (stars) {
                    setState(() {
                      _totalStars = stars;
                    });
                    _saveUserData();
                  },
                );
                _pushWithTransition(page).then((_) async {
                  // Reload all user data and update stats when returning from Gamma page
                  await _reloadAllUserData();
                  await _updateStatsFromModes(force: true);
                  if (mounted) setState(() {}); // Force UI refresh
                });
              });
              return;
            case 'Delta':
              // Check if all Gamma levels are completed
              _areAllGammaLevelsCompleted().then((isUnlocked) {
                if (!isUnlocked) {
                  _showLockedModeDialog('Delta', 'Gamma');
                  return;
                }
                final page = DeltaPage(
                  initialLives: _totalLives,
                  initialHints: _totalHints,
                  totalStars: _totalStars,
                  onStateChanged: (lives, hints) {
                    setState(() {
                      _totalLives = lives;
                      _totalHints = hints;
                    });
                    _saveUserData();
                  },
                  onStarsChanged: (stars) {
                    setState(() {
                      _totalStars = stars;
                    });
                    _saveUserData();
                  },
                );
                _pushWithTransition(page).then((_) async {
                  // Reload all user data and update stats when returning from Delta page
                  await _reloadAllUserData();
                  await _updateStatsFromModes(force: true);
                  if (mounted) setState(() {}); // Force UI refresh
                });
              });
              return;
            default:
              page = const AlphaPage();
          }
          _pushWithTransition(page).then((_) async {
            // Reload all user data and update stats when returning from any mode page
            await _reloadAllUserData();
            await _updateStatsFromModes(force: true);
            if (mounted) setState(() {}); // Force UI refresh
          });
        },
            child: Stack(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isLocked ? Colors.grey.shade200 : CaciColors.beige,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isLocked 
                        ? Colors.grey.withOpacity(0.3)
                        : color.withOpacity(0.3),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isLocked
                          ? Colors.grey.withOpacity(0.1)
                          : CaciColors.navyBlue.withOpacity(0.1),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: isLocked ? Colors.grey : color,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isLocked ? Icons.lock : icon,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: isLocked 
                                  ? Colors.grey.shade600
                                  : CaciColors.navyBlue,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              isLocked 
                                ? 'Complete all $requiredMode levels first'
                                : description,
                              style: TextStyle(
                                fontSize: 12,
                                color: isLocked
                                  ? Colors.grey.shade600
                                  : CaciColors.navyBlue.withOpacity(0.7),
                              ),
                            ),
                            const SizedBox(height: 6),
                            if (!isLocked)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(
                                  color: color.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  difficulty,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: color,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.grey.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.lock_outline,
                                      size: 10,
                                      color: Colors.grey.shade600,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Locked',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.grey.shade600,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      Icon(
                        isLocked ? Icons.lock : Icons.arrow_forward_ios,
                        color: isLocked
                          ? Colors.grey.shade600
                          : CaciColors.navyBlue.withOpacity(0.7),
                        size: 14,
                      ),
                    ],
                  ),
                ),
                if (isLocked)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildShopPage() {
    return Container(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          // Modern Header Section
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  CaciColors.navyBlue.withOpacity(0.9),
                  CaciColors.teal.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: CaciColors.navyBlue.withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.shopping_bag,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '🪙 Star Shop',
              style: TextStyle(
                          fontSize: 22,
                fontWeight: FontWeight.bold,
                          color: Colors.white,
                          shadows: [
                            Shadow(
                              color: Colors.black.withOpacity(0.3),
                              offset: const Offset(0, 2),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
            Text(
              'Exchange your stars for amazing items!',
              style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withOpacity(0.9),
                          shadows: [
                            Shadow(
                              color: Colors.black.withOpacity(0.2),
                              offset: const Offset(0, 1),
                              blurRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
            const SizedBox(height: 24),
            
            // My Bag Button
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 16),
              child: ElevatedButton.icon(
                onPressed: () {
                  _showBagDialog();
                },
                icon: Icon(Icons.inventory),
                label: Text('My Bag (${_bagItems.length} items)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: CaciColors.teal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
            
            // Balance Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    CaciColors.goldBrown,
                    CaciColors.goldBrown.withOpacity(0.8),
                  ],
                ),
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                    color: CaciColors.goldBrown.withOpacity(0.3),
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your Balance',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            Icons.star,
                            color: Colors.white,
                            size: 24,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '$_totalStars Stars',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.account_balance_wallet,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            _buildShopItem('💡 Hint', '30 Stars', Icons.lightbulb, Colors.amber, 'Hint', 30, 3),
            const SizedBox(height: 12),
            _buildShopItem('⚡ 50 Energy', '150 Stars', Icons.bolt, Colors.red, 'Energy', 150, 50),
            const SizedBox(height: 12),
            _buildShopItem('⚡ Double XP (1 Day)', '200 Stars', Icons.trending_up, Colors.orange, 'Double XP (1 Day)', 200, 1),
          ],
        ),
      ),
    );
  }

  Widget _buildShopItem(String title, String price, IconData icon, Color iconColor, String itemName, int itemPrice, int dailyLimit) {
    _checkDailyReset(); // Check if reset is needed
    
    int currentPurchases = _dailyPurchases[itemName] ?? 0;
    bool canAfford = _totalStars >= itemPrice;
    bool limitReached = currentPurchases >= dailyLimit;
    
    // Initialize quantity state for this item
    if (!_shopQuantityStates.containsKey(itemName)) {
      _shopQuantityStates[itemName] = 1;
    }
    // Always get the current quantity from state
    int getCurrentQuantity() => _shopQuantityStates[itemName] ?? 1;
    
    // Calculate countdown time (reset at midnight)
    String countdownText = '';
    if (limitReached) {
      DateTime now = DateTime.now();
      DateTime tomorrow = DateTime(now.year, now.month, now.day + 1);
      DateTime midnight = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
      
      Duration remaining = midnight.difference(now);
      int hours = remaining.inHours;
      int minutes = remaining.inMinutes % 60;
      countdownText = 'Resets at midnight (${hours}h ${minutes}m)';
    }
    
    return Material(
      color: Colors.transparent,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: CaciColors.beige,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: CaciColors.teal.withOpacity(0.3),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: CaciColors.navyBlue.withOpacity(0.15),
                blurRadius: 12,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: CaciColors.navyBlue,
                      ),
                    ),
                    SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          Icons.star,
                          color: CaciColors.goldBrown,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Text(
                        getCurrentQuantity() > 1 ? '${itemPrice * getCurrentQuantity()} Stars' : price,
                          style: TextStyle(
                            fontSize: 12,
                            color: CaciColors.navyBlue.withOpacity(0.7),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  // Quantity Selector
                  // Responsive quantity selector
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth < 250) {
                        // For very small screens, stack vertically
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Quantity: ',
                              style: TextStyle(
                                fontSize: 12,
                                color: CaciColors.navyBlue.withOpacity(0.7),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Minus Button
                                GestureDetector(
                                  onTap: () {
                                    int currentQty = getCurrentQuantity();
                                    if (currentQty > 1) {
                                      setState(() {
                                        _shopQuantityStates[itemName] = currentQty - 1;
                                      });
                                    }
                                  },
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: getCurrentQuantity() > 1 ? CaciColors.teal : Colors.grey.withOpacity(0.3),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Icon(
                                      Icons.remove,
                                      color: getCurrentQuantity() > 1 ? Colors.white : Colors.grey,
                                      size: 14,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // Quantity Display
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: CaciColors.teal.withOpacity(0.3), width: 1),
                                  ),
                                  child: Text(
                                    '${getCurrentQuantity()}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: CaciColors.navyBlue,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // Plus Button
                                GestureDetector(
                                  onTap: () {
                                    int maxQuantity = dailyLimit - currentPurchases;
                                    int currentQty = _shopQuantityStates[itemName] ?? 1;
                                    print('=== PLUS BUTTON DEBUG ===');
                                    print('Item: $itemName');
                                    print('Current quantity before: $currentQty');
                                    print('Max quantity: $maxQuantity');
                                    print('Daily limit: $dailyLimit');
                                    print('Shop states before: $_shopQuantityStates');
                                    if (currentQty < maxQuantity && currentQty < dailyLimit) {
                                      setState(() {
                                        _shopQuantityStates[itemName] = currentQty + 1;
                                      });
                                      print('Shop states after: $_shopQuantityStates');
                                      print('New quantity: ${_shopQuantityStates[itemName]}');
                                    }
                                    print('========================');
                                  },
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: (getCurrentQuantity() < (dailyLimit - currentPurchases) && getCurrentQuantity() < dailyLimit) ? CaciColors.teal : Colors.grey.withOpacity(0.3),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Icon(
                                      Icons.add,
                                      color: (getCurrentQuantity() < (dailyLimit - currentPurchases) && getCurrentQuantity() < dailyLimit) ? Colors.white : Colors.grey,
                                      size: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      } else {
                        // For normal screens, use horizontal layout
                        return Row(
                          children: [
                            Text(
                              'Quantity: ',
                              style: TextStyle(
                                fontSize: 12,
                                color: CaciColors.navyBlue.withOpacity(0.7),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            // Minus Button
                            GestureDetector(
                              onTap: () {
                                int currentQuantity = _shopQuantityStates[itemName] ?? 1;
                                if (currentQuantity > 1) {
                                  setState(() {
                                    _shopQuantityStates[itemName] = currentQuantity - 1;
                                  });
                                }
                              },
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: getCurrentQuantity() > 1 ? CaciColors.teal : Colors.grey.withOpacity(0.3),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Icon(
                                  Icons.remove,
                                  color: getCurrentQuantity() > 1 ? Colors.white : Colors.grey,
                                  size: 14,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Quantity Display
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: CaciColors.teal.withOpacity(0.3), width: 1),
                              ),
                              child: Text(
                                '${getCurrentQuantity()}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: CaciColors.navyBlue,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Plus Button
                            GestureDetector(
                              onTap: () {
                                int currentQty = getCurrentQuantity();
                                int maxQuantity = dailyLimit - currentPurchases;
                                if (currentQty < maxQuantity && currentQty < dailyLimit) {
                                  setState(() {
                                    _shopQuantityStates[itemName] = currentQty + 1;
                                  });
                                }
                              },
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: (getCurrentQuantity() < (dailyLimit - currentPurchases) && getCurrentQuantity() < dailyLimit) ? CaciColors.teal : Colors.grey.withOpacity(0.3),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Icon(
                                  Icons.add,
                                  color: (getCurrentQuantity() < (dailyLimit - currentPurchases) && getCurrentQuantity() < dailyLimit) ? Colors.white : Colors.grey,
                                  size: 14,
                                ),
                              ),
                            ),
                          ],
                        );
                      }
                    },
                    ),
                    if (dailyLimit > 1) ...[
                    const SizedBox(height: 3),
                      Text(
                      'Daily limit: $currentPurchases/$dailyLimit (${dailyLimit - currentPurchases} remaining)',
                        style: TextStyle(
                          fontSize: 10,
                          color: limitReached ? Colors.red : CaciColors.navyBlue.withOpacity(0.6),
                        ),
                      ),
                    ],
                    if (countdownText.isNotEmpty) ...[
                      SizedBox(height: 3),
                      Text(
                        countdownText,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.orange,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  const SizedBox(height: 8),
                  // Total and Buy Button Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Total Cost
                      Text(
                        'Total: ${itemPrice * getCurrentQuantity()} Stars',
                        style: TextStyle(
                          fontSize: 11,
                          color: CaciColors.navyBlue.withOpacity(0.8),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      // Buy Button
              ElevatedButton(
                onPressed: limitReached 
                  ? null 
                          : () {
                            // Get the current quantity from the state map at purchase time
                            int currentQuantity = _shopQuantityStates[itemName] ?? 1;
                            print('=== PURCHASE DEBUG ===');
                            print('Item: $itemName');
                            print('Quantity from state map: $currentQuantity');
                            print('Item price: $itemPrice');
                            print('Total cost: ${itemPrice * currentQuantity}');
                            print('Current stars: $_totalStars');
                            print('Shop quantity states: $_shopQuantityStates');
                            print('Bag items before: $_bagItems');
                            print('====================');
                            
                            int totalCost = itemPrice * currentQuantity;
                            int remainingDailyLimit = dailyLimit - currentPurchases;
                            bool canPurchaseQuantity = currentQuantity <= remainingDailyLimit;
                            
                            if (_totalStars >= totalCost && canPurchaseQuantity) {
                              setState(() {
                                _totalStars -= totalCost;
                                _dailyPurchases[itemName] = currentPurchases + currentQuantity;
                                _purchaseTimes[itemName] = DateTime.now(); // Record purchase time
                                _bagItems[itemName] = (_bagItems[itemName] ?? 0) + currentQuantity;
                              });
                              
                              print('=== AFTER PURCHASE ===');
                              print('Stars after: $_totalStars');
                              print('Bag items after: $_bagItems');
                              print('Daily purchases: $_dailyPurchases');
                              print('=====================');
                              
                              _saveUserData(); // Save the updated stats
                              
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Successfully purchased $currentQuantity $itemName${currentQuantity > 1 ? 's' : ''}! Added to your bag.'),
                                  backgroundColor: CaciColors.teal,
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            } else if (!canPurchaseQuantity) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Cannot purchase $currentQuantity $itemName${currentQuantity > 1 ? 's' : ''}. Only $remainingDailyLimit remaining today.'),
                                  backgroundColor: Colors.red,
                                  duration: const Duration(seconds: 3),
                                ),
                              );
                            } else if (_totalStars < totalCost) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Not enough stars! Need $totalCost stars, have $_totalStars.'),
                                  backgroundColor: Colors.red,
                                  duration: const Duration(seconds: 3),
                                ),
                              );
                            }
                          },
                style: ElevatedButton.styleFrom(
                  backgroundColor: limitReached 
                    ? Colors.grey
                    : (canAfford ? CaciColors.goldBrown : Colors.red),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                ),
                child: Text(
                  limitReached ? 'Limit Reached' : (canAfford ? 'Buy' : 'Too Expensive'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Refresh stats when app comes back to foreground (force update in case changes happened)
    if (state == AppLifecycleState.resumed) {
      _updateStatsFromModes(force: true);
    }
  }
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh stats when stats page becomes visible
    if (_selectedIndex == 4) {
      _updateStatsFromModes();
    }
  }
  
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Widget _buildStatsPage() {
    // Refresh stats when building stats page
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _selectedIndex == 4) {
        _updateStatsFromModes();
      }
    });
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          
          // Your Statistics Card - Matching Shop header size
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  CaciColors.navyBlue.withOpacity(0.9),
                  CaciColors.teal.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: CaciColors.navyBlue.withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.bar_chart,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
                        'Your Statistics',
            style: TextStyle(
                          fontSize: 22,
              fontWeight: FontWeight.bold,
                          color: Colors.white,
                          shadows: [
                            Shadow(
                              color: Colors.black.withOpacity(0.3),
                              offset: const Offset(0, 2),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
          Text(
            'Track your learning progress',
            style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withOpacity(0.9),
                          shadows: [
                            Shadow(
                              color: Colors.black.withOpacity(0.2),
                              offset: const Offset(0, 1),
                              blurRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Accuracy Section - Smaller horizontal card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.teal, Colors.blue],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.15),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(
                    Icons.track_changes,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
            child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                        '${(_overallAccuracy * 100).toInt()}%',
                  style: TextStyle(
                          fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'Overall Accuracy',
                  style: TextStyle(
                          fontSize: 12,
                    color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Stats Grid (2x2) - Matching the image exactly
          Row(
            children: [
              Expanded(
                child: _buildImageStatCard('Solved', '$_totalSolved', Icons.check_circle, Colors.blue),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildImageStatCard('Streak', '$_currentStreak', Icons.local_fire_department, Colors.red),
              ),
            ],
          ),
          
          const SizedBox(height: 12),
          
          Row(
            children: [
              Expanded(
                child: _buildImageStatCard('Stars', '$_totalStars', Icons.star, Colors.amber),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildImageStatCard('Level', '$_userLevel', Icons.trending_up, Colors.blue),
              ),
            ],
          ),
          
          const SizedBox(height: 24),
          
          // Category Breakdown Section - Matching the image exactly
          Text(
            'Category Breakdown',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Category Grid (2x2) - Two containers, each with 2 categories
          Row(
            children: [
              Expanded(
                child: _buildCategoryContainer([
                  _buildCategoryItem('Alpha', _alphaProgress, Colors.teal),
                  _buildCategoryItem('Beta', _betaProgress, Colors.green),
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildCategoryContainer([
                  _buildCategoryItem('Gamma', _gammaProgress, Colors.purple),
                  _buildCategoryItem('Delta', _deltaProgress, Colors.orange),
                ]),
              ),
            ],
          ),
          
          const SizedBox(height: 24),
          
          // Performance Insights Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: CaciColors.beige,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              "Start solving puzzles to see your progress insights!",
              style: TextStyle(
                fontSize: 14,
              color: CaciColors.navyBlue,
              ),
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Next Reward Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: CaciColors.beige,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Text(
                  '🏅',
                  style: TextStyle(fontSize: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Solve puzzles to unlock rewards',
                    style: TextStyle(
                      fontSize: 14,
                      color: CaciColors.navyBlue,
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 100), // Space for bottom nav
        ],
      ),
    );
  }
  
  // Stat card matching the image design exactly
  Widget _buildImageStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CaciColors.beige,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: color,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: CaciColors.navyBlue.withOpacity(0.7),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: CaciColors.navyBlue,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  // Removed unused _buildSimpleStatCard method
  
  // Category container with 2 categories inside
  Widget _buildCategoryContainer(List<Widget> categories) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CaciColors.beige,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: categories,
      ),
    );
  }
  
  // Individual category item (no container, just the progress ring and text)
  Widget _buildCategoryItem(String name, double progress, Color color) {
    return Expanded(
      child: Column(
        children: [
          SizedBox(
            width: 60,
            height: 60,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 6,
                  backgroundColor: color.withOpacity(0.2),
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
                Text(
                  '${(progress * 100).toInt()}%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: CaciColors.navyBlue,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            name,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: CaciColors.navyBlue,
            ),
          ),
        ],
      ),
    );
  }
  
  // Removed unused _buildImageCategoryCard method
  
  // Removed unused _buildSimpleCategoryCard method
  
  // Removed unused _buildImprovedStatCard, _buildCircularCategoryCard, and _buildCategoryProgressBar methods
  
  Widget _buildProfilePage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          // Profile Header
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  CaciColors.lightBlue,
                  CaciColors.teal,
                ],
              ),
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: CaciColors.navyBlue.withOpacity(0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                GestureDetector(
                  onTap: _showEditProfileDialog,
                  child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 50,
                    backgroundColor: CaciColors.beige,
                      child: _profileImageBytes != null
                          ? ClipOval(
                              child: _getProfileImageWidget(100, 100),
                            )
                          : Text(
                      '😊',
                      style: TextStyle(fontSize: 48),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _userName,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _userTitle,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withOpacity(0.9),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildProfileStat('Level', '$_userLevel'),
                    Container(
                      width: 1,
                      height: 40,
                      color: Colors.white.withOpacity(0.3),
                    ),
                    _buildProfileStat('Solved', '$_totalSolved'),
                    Container(
                      width: 1,
                      height: 40,
                      color: Colors.white.withOpacity(0.3),
                    ),
                    _buildProfileStat('Accuracy', '${(_overallAccuracy * 100).toInt()}%'),
                    Container(
                      width: 1,
                      height: 40,
                      color: Colors.white.withOpacity(0.3),
                    ),
                    _buildProfileStat('Stars', '$_totalStars'),
                  ],
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Edit Profile Button
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 20),
            child: ElevatedButton.icon(
              onPressed: _showEditProfileDialog,
              icon: Icon(Icons.edit),
              label: Text('Edit Profile'),
              style: ElevatedButton.styleFrom(
                backgroundColor: CaciColors.goldBrown,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          
          Text(
            'Settings',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              shadows: [
                Shadow(
                  color: Colors.black.withOpacity(0.3),
                  offset: const Offset(0, 2),
                  blurRadius: 4,
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Settings Section
          _buildSettingsItem('🔔', 'Notifications', 'Manage your alerts', () => _showNotificationSettings()),
          const SizedBox(height: 12),
          _buildSettingsItem('🎯', 'Daily Goal', 'Set your puzzle target', () => _showDailyGoalSettings()),
          const SizedBox(height: 12),
          _buildSettingsItem('🎵', 'Sound Effects', 'Toggle game sounds', () => _showSoundEffectsSettings()),
          const SizedBox(height: 12),
          _buildSettingsItem('ℹ️', 'About CACI', 'Learn more about us', () => _showAboutCACI()),
        ],
      ),
    );
  }
  
  Widget _buildProfileStat(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.white.withOpacity(0.9),
          ),
        ),
      ],
    );
  }
  
  
  // Show notification settings dialog
  void _showNotificationSettings() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 20,
              child: Container(
                width: MediaQuery.of(context).size.width * 0.9,
                height: 500,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white,
                      CaciColors.beige.withOpacity(0.3),
                    ],
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      // Header
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: CaciColors.teal.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.notifications,
                              color: CaciColors.teal,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Notifications',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: CaciColors.navyBlue,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.of(context).pop(),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: CaciColors.navyBlue.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.close,
                                color: CaciColors.navyBlue,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      
                      // Master Toggle
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: CaciColors.beige,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: CaciColors.teal.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.notifications_active,
                              color: CaciColors.teal,
                              size: 24,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Enable Notifications',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: CaciColors.navyBlue,
                                    ),
                                  ),
                                  Text(
                                    'Master switch for all notifications',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: CaciColors.navyBlue.withOpacity(0.7),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: _notificationsEnabled,
                              onChanged: (value) async {
                                setDialogState(() {
                                  _notificationsEnabled = value;
                                });
                                _saveUserData();
                                
                                if (value) {
                                  // Enable notifications
                                  if (_dailyReminders) {
                                    await scheduleDailyReminder();
                                  }
                                } else {
                                  // Disable all notifications
                                  await cancelAllNotifications();
                                }
                              },
                              activeThumbColor: CaciColors.teal,
                            ),
                          ],
                        ),
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Daily Reminders
                      _buildNotificationOption(
                        'Daily Reminders',
                        'Get reminded to practice daily',
                        Icons.schedule,
                        _dailyReminders,
                        (value) async {
                          setDialogState(() {
                            _dailyReminders = value;
                          });
                          _saveUserData();
                          
                          if (value && _notificationsEnabled) {
                            await scheduleDailyReminder();
                          } else {
                            await flutterLocalNotificationsPlugin.cancel(0);
                          }
                        },
                        setDialogState,
                      ),
                      
                      const SizedBox(height: 12),
                      
                      // Achievement Alerts
                      _buildNotificationOption(
                        'Achievement Alerts',
                        'Get notified when you earn achievements',
                        Icons.emoji_events,
                        _achievementAlerts,
                        (value) {
                          setDialogState(() {
                            _achievementAlerts = value;
                          });
                          _saveUserData();
                        },
                        setDialogState,
                      ),
                      
                      const SizedBox(height: 12),
                      
                      // Shop Updates
                      _buildNotificationOption(
                        'Shop Updates',
                        'Get notified about new shop items',
                        Icons.shopping_bag,
                        _shopUpdates,
                        (value) {
                          setDialogState(() {
                            _shopUpdates = value;
                          });
                          _saveUserData();
                        },
                        setDialogState,
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Request Permissions Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            try {
                              if (Platform.isAndroid) {
                                final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
                                    flutterLocalNotificationsPlugin
                                        .resolvePlatformSpecificImplementation<
                                            AndroidFlutterLocalNotificationsPlugin>();
                                
                                if (androidImplementation != null) {
                                  final bool? granted = await androidImplementation.requestNotificationsPermission();
                                  if (granted == true) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Notification permission granted! 🔔'),
                                        backgroundColor: CaciColors.teal,
                                        duration: const Duration(seconds: 3),
                                      ),
                                    );
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Permission denied. Please enable in Settings. ⚙️'),
                                        backgroundColor: Colors.orange,
                                        duration: const Duration(seconds: 3),
                                      ),
                                    );
                                  }
                                }
                              } else if (Platform.isIOS) {
                                final bool? result = await flutterLocalNotificationsPlugin
                                    .resolvePlatformSpecificImplementation<
                                        IOSFlutterLocalNotificationsPlugin>()
                                    ?.requestPermissions(
                                      alert: true,
                                      badge: true,
                                      sound: true,
                                    );
                                if (result == true) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Notification permission granted! 🔔'),
                                      backgroundColor: CaciColors.teal,
                                      duration: const Duration(seconds: 3),
                                    ),
                                  );
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Permission denied. Please enable in Settings. ⚙️'),
                                      backgroundColor: Colors.orange,
                                      duration: const Duration(seconds: 3),
                                    ),
                                  );
                                }
                              }
                            } catch (e) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Error requesting permission: $e'),
                                  backgroundColor: Colors.red,
                                  duration: const Duration(seconds: 3),
                                ),
                              );
                            }
                          },
                          icon: Icon(Icons.security),
                          label: Text('Request Permission'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: CaciColors.goldBrown,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      
                      const SizedBox(height: 12),
                      
                      // Test Inbox Notification Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            // Add a test inbox item
                            _addToInbox(
                              'Test Reward',
                              'This is a test notification for your inbox!',
                              25,
                              'test'
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Test inbox notification sent! 📬'),
                                backgroundColor: CaciColors.teal,
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                          icon: Icon(Icons.inbox),
                          label: Text('Test Inbox Notification'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: CaciColors.teal,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      
                      const SizedBox(height: 12),
                      
                      // Test Achievement Notification Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            await showAchievementNotification(
                              'Test Achievement',
                              'Your notifications are working! 🎉'
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Test achievement notification sent! 🏆'),
                                backgroundColor: CaciColors.navyBlue,
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                          icon: Icon(Icons.emoji_events),
                          label: Text('Test Achievement'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: CaciColors.navyBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Save Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Notification settings saved! 🔔'),
                                backgroundColor: CaciColors.teal,
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: CaciColors.teal,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(
                            'Save Settings',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
  
  // Show sound effects settings dialog
  void _showSoundEffectsSettings() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 20,
              child: Container(
                width: MediaQuery.of(context).size.width * 0.9,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white,
                      CaciColors.beige.withOpacity(0.3),
                    ],
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: CaciColors.teal.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.volume_up,
                              color: CaciColors.teal,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Sound Effects',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: CaciColors.navyBlue,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.of(context).pop(),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: CaciColors.navyBlue.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.close,
                                color: CaciColors.navyBlue,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      
                      // Sound Effects Toggle
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: CaciColors.beige,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: CaciColors.teal.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _soundEffectsEnabled ? Icons.volume_up : Icons.volume_off,
                              color: CaciColors.teal,
                              size: 24,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Enable Sound Effects',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: CaciColors.navyBlue,
                                    ),
                                  ),
                                  Text(
                                    'Play sounds for correct/wrong answers and game actions',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: CaciColors.navyBlue.withOpacity(0.7),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: _soundEffectsEnabled,
                              onChanged: (value) async {
                                setDialogState(() {
                                  _soundEffectsEnabled = value;
                                });
                                await _saveUserData();
                              },
                              activeThumbColor: CaciColors.teal,
                              activeTrackColor: CaciColors.teal.withOpacity(0.3),
                              inactiveThumbColor: CaciColors.navyBlue.withOpacity(0.5),
                              inactiveTrackColor: CaciColors.navyBlue.withOpacity(0.2),
                            ),
                          ],
                        ),
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Background Music Toggle
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: CaciColors.beige,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: CaciColors.teal.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _backgroundMusicEnabled ? Icons.music_note : Icons.music_off,
                              color: CaciColors.teal,
                              size: 24,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Enable Background Music',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: CaciColors.navyBlue,
                                    ),
                                  ),
                                  Text(
                                    'Play background music during gameplay',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: CaciColors.navyBlue.withOpacity(0.7),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: _backgroundMusicEnabled,
                              onChanged: (value) async {
                                setDialogState(() {
                                  _backgroundMusicEnabled = value;
                                });
                                await _saveUserData();
                                
                                // Stop background music if disabled
                                if (!value) {
                                  // Stop BGM in all modes
                                  try {
                                    // We'll need to stop BGM in all level screens
                                    // This will be handled when they check the setting
                                  } catch (e) {
                                    debugPrint('Error stopping background music: $e');
                                  }
                                }
                              },
                              activeThumbColor: CaciColors.teal,
                              activeTrackColor: CaciColors.teal.withOpacity(0.3),
                              inactiveThumbColor: CaciColors.navyBlue.withOpacity(0.5),
                              inactiveTrackColor: CaciColors.navyBlue.withOpacity(0.2),
                            ),
                          ],
                        ),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Save Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Audio settings saved! 🎵'),
                                backgroundColor: CaciColors.teal,
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: CaciColors.teal,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(
                            'Done',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
  
  // Show daily goal settings dialog
  void _showDailyGoalSettings() {
    int tempGoal = _dailyGoal;
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 20,
              child: Container(
                width: MediaQuery.of(context).size.width * 0.9,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white,
                      CaciColors.beige.withOpacity(0.3),
                    ],
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: CaciColors.teal.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.track_changes,
                              color: CaciColors.teal,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Daily Goal',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: CaciColors.navyBlue,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.of(context).pop(),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: CaciColors.navyBlue.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.close,
                                color: CaciColors.navyBlue,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      
                      // Current Progress
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: CaciColors.beige,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: CaciColors.teal.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Today\'s Progress',
                              style: TextStyle(
                                fontSize: 14,
                                color: CaciColors.navyBlue.withOpacity(0.7),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '$_todaySolved / $_dailyGoal',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: CaciColors.navyBlue,
                              ),
                            ),
                            const SizedBox(height: 12),
                            LinearProgressIndicator(
                              value: _dailyGoal > 0 ? (_todaySolved / _dailyGoal).clamp(0.0, 1.0) : 0.0,
                              backgroundColor: CaciColors.teal.withOpacity(0.3),
                              valueColor: const AlwaysStoppedAnimation<Color>(CaciColors.teal),
                              minHeight: 8,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ],
                        ),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Goal Selection
                      Text(
                        'Set Daily Goal',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: CaciColors.navyBlue,
                        ),
                      ),
                      const SizedBox(height: 16),
                      
                      // Quick selection buttons
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [1, 3, 5, 10, 15, 20].map((goal) {
                          final isSelected = tempGoal == goal;
                          return GestureDetector(
                            onTap: () {
                              setDialogState(() {
                                tempGoal = goal;
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                              decoration: BoxDecoration(
                                color: isSelected ? CaciColors.teal : CaciColors.beige,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected ? CaciColors.teal : CaciColors.teal.withOpacity(0.3),
                                  width: 2,
                                ),
                              ),
                              child: Text(
                                '$goal puzzles',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: isSelected ? Colors.white : CaciColors.navyBlue,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Custom input
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: CaciColors.beige,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: CaciColors.teal.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(
                              'Custom:',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: CaciColors.navyBlue,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  hintText: 'Enter goal',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide(color: CaciColors.teal.withOpacity(0.3)),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: const BorderSide(color: CaciColors.teal),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                ),
                                onChanged: (value) {
                                  final parsed = int.tryParse(value);
                                  if (parsed != null && parsed > 0 && parsed <= 100) {
                                    setDialogState(() {
                                      tempGoal = parsed;
                                    });
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Save Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () async {
                            setState(() {
                              _dailyGoal = tempGoal;
                            });
                            await _saveUserData();
                            Navigator.of(context).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Daily goal set to $_dailyGoal puzzles! 🎯'),
                                backgroundColor: CaciColors.teal,
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: CaciColors.teal,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(
                            'Save Goal',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
  
  void _showAboutCACI() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        final screenWidth = MediaQuery.of(context).size.width;
        final screenHeight = MediaQuery.of(context).size.height;
        
        // Responsive helper functions
        double getResponsiveSize(double percentage, {double min = 8.0, double max = 100.0}) {
          final calculated = screenWidth * percentage;
          return calculated.clamp(min, max);
        }
        
        double getResponsivePadding(double percentage, {double min = 8.0, double max = 40.0}) {
          final calculated = screenWidth * percentage;
          return calculated.clamp(min, max);
        }
        
        double getResponsiveSpacing(double percentage, {double min = 4.0, double max = 30.0}) {
          final calculated = screenHeight * percentage;
          return calculated.clamp(min, max);
        }
        
        // Calculate responsive values
        final dialogPadding = getResponsivePadding(0.05, min: 12.0, max: 24.0);
        final borderRadius = getResponsiveSize(0.04, min: 12.0, max: 24.0);
        final iconSize = getResponsiveSize(0.06, min: 20.0, max: 32.0);
        final titleFontSize = getResponsiveSize(0.055, min: 18.0, max: 28.0);
        final headingFontSize = getResponsiveSize(0.048, min: 16.0, max: 24.0);
        final bodyFontSize = getResponsiveSize(0.037, min: 12.0, max: 18.0);
        final spacing = getResponsiveSpacing(0.02, min: 8.0, max: 20.0);
        final smallSpacing = getResponsiveSpacing(0.015, min: 6.0, max: 12.0);
        final buttonHeight = getResponsiveSpacing(0.06, min: 44.0, max: 56.0);
        final buttonFontSize = getResponsiveSize(0.04, min: 14.0, max: 20.0);
        
        // Responsive dialog width
        final dialogWidth = screenWidth > 600 
            ? 600.0 
            : (screenWidth * 0.9).clamp(280.0, 600.0);
        
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
          elevation: 20,
          child: Container(
            width: dialogWidth,
            constraints: BoxConstraints(
              maxHeight: screenHeight * 0.85,
              maxWidth: dialogWidth,
            ),
            padding: EdgeInsets.all(dialogPadding),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(borderRadius),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white,
                  CaciColors.beige.withOpacity(0.3),
                ],
              ),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(getResponsivePadding(0.02, min: 6.0, max: 12.0)),
                        decoration: BoxDecoration(
                          color: CaciColors.teal.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(getResponsiveSize(0.03, min: 8.0, max: 16.0)),
                        ),
                        child: Icon(
                          Icons.info_outline,
                          color: CaciColors.teal,
                          size: iconSize,
                        ),
                      ),
                      SizedBox(width: getResponsivePadding(0.03, min: 8.0, max: 16.0)),
                      Expanded(
                        child: Text(
                          'About CACI',
                          style: TextStyle(
                            fontSize: titleFontSize,
                            fontWeight: FontWeight.bold,
                            color: CaciColors.navyBlue,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          padding: EdgeInsets.all(getResponsivePadding(0.02, min: 6.0, max: 12.0)),
                          decoration: BoxDecoration(
                            color: CaciColors.navyBlue.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(getResponsiveSize(0.02, min: 6.0, max: 12.0)),
                          ),
                          child: Icon(
                            Icons.close,
                            color: CaciColors.navyBlue,
                            size: iconSize * 0.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: spacing),
                  
                  // Content
                  Text(
                    'Welcome to CACI - Your premier destination for mathematical excellence and puzzle mastery.',
                    style: TextStyle(
                      fontSize: bodyFontSize,
                      color: CaciColors.navyBlue.withOpacity(0.8),
                      height: 1.6,
                    ),
                  ),
                  SizedBox(height: spacing),
                  
                  Text(
                    'Our Mission',
                    style: TextStyle(
                      fontSize: headingFontSize,
                      fontWeight: FontWeight.bold,
                      color: CaciColors.teal,
                    ),
                  ),
                  SizedBox(height: smallSpacing),
                  Text(
                    'CACI is dedicated to providing innovative mathematical solutions and engaging puzzle experiences that challenge and inspire learners of all levels.',
                    style: TextStyle(
                      fontSize: bodyFontSize,
                      color: CaciColors.navyBlue.withOpacity(0.8),
                      height: 1.6,
                    ),
                  ),
                  SizedBox(height: spacing),
                  
                  Text(
                    'Features',
                    style: TextStyle(
                      fontSize: headingFontSize,
                      fontWeight: FontWeight.bold,
                      color: CaciColors.teal,
                    ),
                  ),
                  SizedBox(height: smallSpacing),
                  Text(
                    '• Interactive Math Puzzles\n• Step-by-step Solutions\n• Progress Tracking\n• Multiple Difficulty Levels\n• Community Challenges\n• Educational Resources',
                    style: TextStyle(
                      fontSize: bodyFontSize,
                      color: CaciColors.navyBlue.withOpacity(0.8),
                      height: 1.6,
                    ),
                  ),
                  SizedBox(height: spacing),
                  
                  Text(
                    'Get Started',
                    style: TextStyle(
                      fontSize: headingFontSize,
                      fontWeight: FontWeight.bold,
                      color: CaciColors.teal,
                    ),
                  ),
                  SizedBox(height: smallSpacing),
                  Text(
                    'Begin your mathematical journey with CACI. Explore our collection of puzzles, track your progress, and join our community of math enthusiasts.',
                    style: TextStyle(
                      fontSize: bodyFontSize,
                      color: CaciColors.navyBlue.withOpacity(0.8),
                      height: 1.6,
                    ),
                  ),
                  SizedBox(height: spacing),
                  
                  // Close Button
                  SizedBox(
                    width: double.infinity,
                    height: buttonHeight,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: CaciColors.goldBrown,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(getResponsiveSize(0.025, min: 8.0, max: 16.0)),
                        ),
                        elevation: 4,
                      ),
                      child: Text(
                        'Close',
                        style: TextStyle(
                          fontSize: buttonFontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
  
  Widget _buildNotificationOption(
    String title,
    String subtitle,
    IconData icon,
    bool value,
    Function(bool) onChanged,
    StateSetter setDialogState,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CaciColors.beige,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: CaciColors.teal.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: CaciColors.teal,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: CaciColors.navyBlue,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: CaciColors.navyBlue.withOpacity(0.7),
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value && _notificationsEnabled,
            onChanged: _notificationsEnabled ? onChanged : null,
            activeThumbColor: CaciColors.teal,
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsItem(String emoji, String title, String subtitle, [VoidCallback? onTap]) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap ?? () {},
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: CaciColors.beige,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: CaciColors.teal.withOpacity(0.2),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Text(
                emoji,
                style: TextStyle(fontSize: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: CaciColors.navyBlue,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: CaciColors.navyBlue.withOpacity(0.6),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: CaciColors.teal,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, int index) {
    bool isActive = _selectedIndex == index;
    
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedIndex = index;
        });
        // Update stats when switching to stats (4) tab only
        // Home page stats are updated when returning from modes
        if (index == 4) {
          // Use post frame callback to ensure state is updated first
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _updateStatsFromModes();
            }
          });
        }
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isActive ? CaciColors.goldBrown : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              boxShadow: isActive ? [
                BoxShadow(
                  color: CaciColors.goldBrown.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ] : null,
            ),
            child: Icon(
              icon,
              color: isActive ? Colors.white : CaciColors.teal,
              size: 20,
            ),
          ),
          const SizedBox(height: 4),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            style: TextStyle(
              fontSize: 12,
              color: isActive ? CaciColors.goldBrown : CaciColors.teal,
              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
            ),
            child: Text(label),
          ),
        ],
      ),
    );
  }

}
