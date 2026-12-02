
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens.dart';
import 'chat_screen.dart';
import 'login_screen.dart';
import 'notification_service.dart';

const navy = Color(0xFF1F2A44);
const cream = Color(0xFFF6F4EF);
const goldText = Color(0xFF8A6212);
const line = Color(0xFFE2DDD0);
const muted = Color(0xFF5A6275);
const ink = Color(0xFF1B2336);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase Messaging and local notifications.
  await NotificationService.initialize();

  runApp(const CourtApp());
}

class CourtApp extends StatelessWidget {
  const CourtApp({super.key});

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );

    return MaterialApp(
      title: 'Smart Court Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: navy,
          primary: navy,
        ),
        scaffoldBackgroundColor: cream,
        appBarTheme: const AppBarTheme(
          backgroundColor: navy,
          foregroundColor: Colors.white,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(
              color: Color(0xFFCFC9B8),
            ),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: navy,
            minimumSize: const Size(0, 48),
            shape: shape,
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: navy,
            side: const BorderSide(color: navy),
            minimumSize: const Size(0, 48),
            shape: shape,
          ),
        ),
      ),
      home: const LoginScreen(),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(
        onTab: (n) => setState(() => index = n),
      ),
      const SearchScreen(),
      const TrackedScreen(),
      const GlossaryScreen(),
      const ChatScreen(),
      const NotificationsScreen(),
    ];

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () => setState(() => index = 0),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () => setState(() => index = 1),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () => setState(() => index = 2),
        const SingleActivator(LogicalKeyboardKey.digit4, control: true): () => setState(() => index = 3),
        const SingleActivator(LogicalKeyboardKey.digit5, control: true): () => setState(() => index = 4),
        const SingleActivator(LogicalKeyboardKey.digit6, control: true): () => setState(() => index = 5),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: IndexedStack(
        index: index,
        children: pages,
      ),
          bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (n) {
          setState(() => index = n);
        },
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFF6E7C4),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.search),
            label: 'Search',
          ),
          NavigationDestination(
            icon: Icon(Icons.gavel_outlined),
            selectedIcon: Icon(Icons.gavel),
            label: 'Tracked',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'Glossary',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: 'Assistant',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_none_rounded),
            selectedIcon: Icon(Icons.notifications_rounded),
            label: 'Alerts',
          ),
        ],
      ),
        ), // Scaffold
      ), // Focus
    ); // CallbackShortcuts
  }
}
