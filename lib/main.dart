import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'services/auth_service.dart';
import 'services/firestore_data_scope.dart';
import 'services/firestore_service.dart';
import 'services/mock_data_service.dart';
import 'views/auth/login_screen.dart';
import 'views/auth/signup_screen.dart';
import 'views/auth/splash_screen.dart';
import 'views/parent/parent_shell.dart';
import 'views/teacher/teacher_shell.dart';
import 'views/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var firebaseAvailable = false;
  try {
    await Firebase.initializeApp();
    FirestoreService.instance.configure();
    firebaseAvailable = true;
  } on FirebaseException catch (error, stackTrace) {
    debugPrint('Firebase is unavailable; using local demo data: $error');
    debugPrintStack(stackTrace: stackTrace);
  } on PlatformException catch (error, stackTrace) {
    debugPrint('Firebase is unavailable; using local demo data: $error');
    debugPrintStack(stackTrace: stackTrace);
  } catch (error, stackTrace) {
    debugPrint('Firebase is unavailable; using local demo data: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
  AuthService.configure(firebaseAvailable: firebaseAvailable);
  runApp(const ParentBridgeApp());
}

class ParentBridgeApp extends StatelessWidget {
  const ParentBridgeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ParentBridge',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (context, child) => FirestoreDataScope(
        notifier: MockDataService.dataUpdates,
        child: child ?? const SizedBox.shrink(),
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashScreen(),
        '/login': (context) => const LoginScreen(),
        '/signup': (context) => const SignupScreen(),
        '/parent-home': (context) => const ParentShell(),
        '/teacher-home': (context) => const TeacherShell(),
      },
    );
  }
}
