import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'screens/phone_entry_screen.dart';
import 'screens/home_screen.dart';
import 'screens/profile_setup_screen.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';
import 'utils/biometric_utils.dart';

// Background message handler (must be top-level function)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print("📨 Background notification: ${message.notification?.title}");
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  
  // Enable offline persistence for cross-app-restart caching
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );
  
  // Register background message handler
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  
  // Initialize notification service
  await NotificationService().initialize();
  
  runApp(const DigiKararApp());
}

class DigiKararApp extends StatelessWidget {
  const DigiKararApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DigiKarar',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
          primary: const Color(0xFF2563EB),
        ),
        useMaterial3: true,
      ),
      home: const AuthCheckScreen(),
    );
  }
}

class AuthCheckScreen extends StatefulWidget {
  const AuthCheckScreen({super.key});

  @override
  State<AuthCheckScreen> createState() => _AuthCheckScreenState();
}

class _AuthCheckScreenState extends State<AuthCheckScreen> {
  bool _showRetry = false;

  @override
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  Future<void> _checkLoginStatus() async {
    setState(() => _showRetry = false);

    // Check if user is logged in
    final isLoggedIn = await AuthService.isLoggedIn();
    
    if (!mounted) return;

    if (isLoggedIn) {
      // User is logged in -> Access Control Check
      final bool allowed = await BiometricUtils.authenticate(
        reason: 'Unlock DigiKarar to continue',
      );

      if (!mounted) return;

      if (allowed) {
        // Auth Success (or Bypass) -> Check profile completion
        final phoneNumber = await AuthService.getSavedPhoneNumber();
        
        if (phoneNumber != null && mounted) {
          // Check if profile is completed
          final userDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(phoneNumber)
              .get();
          
          if (!mounted) return;
          
          final profileCompleted = userDoc.data()?['profileCompleted'] ?? false;
          
          if (profileCompleted) {
            // Profile complete -> Go to Home
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => HomeScreen(phoneNumber: phoneNumber),
              ),
            );
          } else {
            // Profile incomplete -> Go to Profile Setup
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => ProfileSetupScreen(
                  phoneNumber: phoneNumber,
                  onComplete: () async {
                    // Profile setup complete
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (context) => HomeScreen(phoneNumber: phoneNumber),
                      ),
                    );
                  },
                ),
              ),
            );
          }
        } else {
          // Edge case: Logged in but no phone number saved? Go to phone entry.
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => const PhoneEntryScreen(),
            ),
          );
        }
      } else {
        // Auth Failed/Cancelled -> Show Retry Button
        setState(() {
          _showRetry = true;
        });
      }
    } else {
      // User not logged in -> Go to Phone Entry
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const PhoneEntryScreen(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Prevent back button from bypassing authentication
    return PopScope(
      canPop: false, // Disable back button when auth is required
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _showRetry ? Icons.lock_person_outlined : Icons.article_outlined,
                  size: 64,
                  color: const Color(0xFF2563EB),
                ),
              ),
              const SizedBox(height: 32),
              
              if (_showRetry) ...[
                const Text(
                  'App Locked',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Please authenticate to continue',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: 200,
                  child: ElevatedButton.icon(
                    onPressed: _checkLoginStatus,
                    icon: const Icon(Icons.fingerprint),
                    label: const Text('Unlock'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ] else ...[
                const CircularProgressIndicator(
                  color: Color(0xFF2563EB),
                ),
                const SizedBox(height: 16),
                Text(
                  'DigiKarar',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
