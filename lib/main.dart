import 'package:boutik_pro/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/auth/login_screen.dart';
import 'screens/main_navigation_screen.dart';

class BoutikColors {
  BoutikColors._();

  static const Color primary = Color(0xFF0F172A);
  static const Color action = Color(0xFF059669);
  static const Color alert = Color(0xFFDC2626);
  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE2E8F0);
  static const Color textMuted = Color(0xFF64748B);
  static const Color infoBg = Color(0xFFEFF6FF);
  static const Color infoBorder = Color(0xFFBFDBFE);
  static const Color infoText = Color(0xFF1E40AF);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: BoutikColors.background,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  await Supabase.initialize(
    url: 'https://zcbmlnrbycyqeothjnwa.supabase.co',
    anonKey: 'sb_publishable_D9bbv3C-iL32PhcN2i26oA_wEEN491y',
  );

  runApp(const BoutikProApp());
}

class BoutikProApp extends StatelessWidget {
  const BoutikProApp({super.key});

  ThemeData _buildTheme() {
    final Typography nativeTypography = Typography.material2021(
      colorScheme: const ColorScheme.light(
        primary: BoutikColors.primary,
        secondary: BoutikColors.action,
        error: BoutikColors.alert,
        surface: BoutikColors.surface,
      ),
    );

    final TextTheme textTheme = nativeTypography.black.apply(
      bodyColor: BoutikColors.primary,
      displayColor: BoutikColors.primary,
    );

    final OutlineInputBorder border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: BoutikColors.border),
    );

    return ThemeData(
      useMaterial3: true,
      typography: nativeTypography,
      textTheme: textTheme,
      scaffoldBackgroundColor: BoutikColors.background,
      colorScheme: const ColorScheme.light(
        primary: BoutikColors.primary,
        onPrimary: Colors.white,
        secondary: BoutikColors.action,
        onSecondary: Colors.white,
        error: BoutikColors.alert,
        onError: Colors.white,
        surface: BoutikColors.surface,
        onSurface: BoutikColors.primary,
        outline: BoutikColors.border,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: BoutikColors.background,
        foregroundColor: BoutikColors.primary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: BoutikColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: BoutikColors.action, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: BoutikColors.alert),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: BoutikColors.alert, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: BoutikColors.action,
          foregroundColor: Colors.white,
          disabledBackgroundColor: BoutikColors.action.withValues(alpha: 0.45),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: BoutikColors.action,
          textStyle: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final User? currentUser = Supabase.instance.client.auth.currentUser;

    return MaterialApp(
      title: 'BoutikPro',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(),
      home: currentUser != null
          ? const MainNavigationScreen()
          : const LoginScreen(),
    );
  }
}

class HomePlaceholderScreen extends StatefulWidget {
  const HomePlaceholderScreen({super.key});

  @override
  State<HomePlaceholderScreen> createState() => _HomePlaceholderScreenState();
}

class _HomePlaceholderScreenState extends State<HomePlaceholderScreen> {
  final AuthService _authService = AuthService();
  late final Future<UserProfile?> _profileFuture;
  bool _isSigningOut = false;

  @override
  void initState() {
    super.initState();
    _profileFuture = _authService.getCurrentProfile();
  }

  Future<void> _signOut() async {
    setState(() => _isSigningOut = true);
    await _authService.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (Route<dynamic> route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: BoutikColors.background,
      appBar: AppBar(
        title: const Text('BoutikPro'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Se déconnecter',
            onPressed: _isSigningOut ? null : _signOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: FutureBuilder<UserProfile?>(
            future: _profileFuture,
            builder: (
              BuildContext context,
              AsyncSnapshot<UserProfile?> snapshot,
            ) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: BoutikColors.action),
                );
              }

              final UserProfile? profile = snapshot.data;
              final bool isGerant = (profile?.role ?? 'gerant') == 'gerant';

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: BoutikColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: BoutikColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          profile?.nomBoutique ?? 'Ma boutique',
                          style: textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: BoutikColors.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Rôle : ${isGerant ? 'Gérant' : 'Caissier'}',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: BoutikColors.action,
                          ),
                        ),
                        if (profile != null &&
                            profile.nomComplet.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 6),
                          Text(
                            profile.nomComplet,
                            style: textTheme.bodyMedium?.copyWith(
                              color: BoutikColors.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Spacer(),
                  ElevatedButton.icon(
                    onPressed: _isSigningOut ? null : _signOut,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: BoutikColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    icon: _isSigningOut
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.logout_rounded, size: 18),
                    label: Text(
                      _isSigningOut ? 'Déconnexion...' : 'Se déconnecter',
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
