import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'core/theme.dart';
import 'core/supabase_config.dart';
import 'providers/auth_provider.dart';
import 'providers/theme_provider.dart';
import 'features/dashboard/dashboard_prototype.dart';

/// Prototype Entry Point - Run this to test the new dashboard design
///
/// To run: flutter run -t lib/prototype_main.dart
/// Or temporarily change main.dart to use PrototypeApp instead of TfcCrmApp

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Enable full screen rotation for phones and tablets
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  // Initialize Supabase configuration
  await SupabaseConfig.initialize();

  runApp(
    const ProviderScope(
      child: PrototypeApp(),
    ),
  );
}

class PrototypeApp extends ConsumerWidget {
  const PrototypeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);
    final isModern = themeMode.isModern;

    return MaterialApp(
      title: 'TFC Financial CRM - Prototype',
      debugShowCheckedModeBanner: false,
      theme: isModern ? TfcTheme.modernTheme : TfcTheme.darkTheme,

      // Localization setup for Arabic support
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [
        Locale('ar', 'EG'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],

      // Glass Background
      home: const TfcGlassBackground(child: PrototypeAuthRouter()),
    );
  }
}

class PrototypeAuthRouter extends ConsumerWidget {
  const PrototypeAuthRouter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);

    if (!authState.isAuthenticated) {
      return const _PrototypeLoginScreen();
    } else if (!authState.isConfirmed) {
      return const _PendingConfirmationScreen();
    } else {
      return const DashboardPrototype();
    }
  }
}

/// Simple login screen for prototype
class _PrototypeLoginScreen extends ConsumerStatefulWidget {
  const _PrototypeLoginScreen();

  @override
  ConsumerState<_PrototypeLoginScreen> createState() => _PrototypeLoginScreenState();
}

class _PrototypeLoginScreenState extends ConsumerState<_PrototypeLoginScreen> {
  final _emailController = TextEditingController(text: 'admin@tfc.com');
  final _passwordController = TextEditingController(text: '123456');
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    setState(() => _isLoading = true);
    await Future.delayed(const Duration(seconds: 1)); // Simulate login

    if (mounted) {
      await ref.read(authProvider.notifier).signIn(
        _emailController.text,
        _passwordController.text,
      );
    }
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeProvider);
    final isModern = themeMode.isModern;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: isModern ? const Color(0xFF0F172A) : TfcColors.surfaceDim,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isModern
                    ? const Color(0xFFD4AF37).withValues(alpha: 0.2)
                    : TfcColors.primary.withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Logo
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: isModern
                          ? [const Color(0xFFD4AF37), const Color(0xFF00E5FF)]
                          : [TfcColors.primary, TfcColors.secondary],
                    ),
                  ),
                  child: const Icon(Icons.account_balance, color: Colors.white, size: 40),
                ),
                const SizedBox(height: 24),

                Text(
                  'TFC Financial CRM',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: isModern ? const Color(0xFFD4AF37) : TfcColors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'نسخة تجريبية للوحة التحكم الجديدة',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white54,
                  ),
                ),
                const SizedBox(height: 32),

                // Email
                TextField(
                  controller: _emailController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'البريد الإلكتروني',
                    labelStyle: const TextStyle(color: Colors.white54),
                    prefixIcon: const Icon(Icons.email, color: Colors.white54),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.05),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: isModern ? const Color(0xFFD4AF37) : TfcColors.primary, width: 2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Password
                TextField(
                  controller: _passwordController,
                  obscureText: true,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'كلمة المرور',
                    labelStyle: const TextStyle(color: Colors.white54),
                    prefixIcon: const Icon(Icons.lock, color: Colors.white54),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.05),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: isModern ? const Color(0xFFD4AF37) : TfcColors.primary, width: 2),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Login Button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _login,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isModern ? const Color(0xFFD4AF37) : TfcColors.primary,
                      foregroundColor: isModern ? const Color(0xFF1A1405) : TfcColors.onPrimary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text(
                            'دخول',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                  ),
                ),
                const SizedBox(height: 16),

                // Quick login buttons
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    _buildQuickLogin('مدير', 'manager@tfc.com', '123456', isModern),
                    _buildQuickLogin('موظف', 'employee@tfc.com', '123456', isModern),
                    _buildQuickLogin('بنك', 'bank@tfc.com', '123456', isModern),
                  ],
                ),
                const SizedBox(height: 24),

                // Theme info
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'الثيم الحالي: ${_getThemeName(themeMode)}',
                        style: const TextStyle(fontSize: 11, color: Colors.white70),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'اضغط على أيقونة الثيم في الشريط العلوي للتبديل بين 4 ثيمات',
                        style: TextStyle(fontSize: 10, color: Colors.white54),
                        textAlign: TextAlign.center,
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
  }

  Widget _buildQuickLogin(String label, String email, String password, bool isModern) {
    return TextButton(
      onPressed: () {
        _emailController.text = email;
        _passwordController.text = password;
        _login();
      },
      style: TextButton.styleFrom(
        foregroundColor: isModern ? const Color(0xFFD4AF37) : TfcColors.primary,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: (isModern ? const Color(0xFFD4AF37) : TfcColors.primary).withValues(alpha: 0.3)),
        ),
      ),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
    );
  }

  String _getThemeName(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.defaultTheme: return '1. كلاسيك 🏛️';
      case AppThemeMode.modernTheme: return '2. مودرن ✨';
      case AppThemeMode.prototypeTheme: return '3. ثيم 3 💎';
      case AppThemeMode.obsidianTheme: return '4. أوبسيديان 👑';
    }
  }
}

class _PendingConfirmationScreen extends StatelessWidget {
  const _PendingConfirmationScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
          ),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.mark_email_unread, size: 64, color: Colors.amber),
              SizedBox(height: 16),
              Text(
                'في انتظار تأكيد البريد الإلكتروني',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 8),
              Text(
                'يرجى التحقق من بريدك الإلكتروني وتأكيد الحساب',
                style: TextStyle(color: Colors.white54),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}