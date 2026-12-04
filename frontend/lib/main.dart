import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'screens.dart';
import 'dashboard_screen.dart';

const ivory = Color(0xFFFCF8F5);
const forest = Color(0xFF2B8554);
const accent = Color(0xFFD94060);
const ink = Color(0xFF24342B);

void main() {
  runApp(const VmsApp());
}

class VmsApp extends StatefulWidget {
  const VmsApp({super.key});
  @override
  State<VmsApp> createState() => _VmsAppState();
}

class _VmsAppState extends State<VmsApp> {
  final ApiClient api = ApiClient();
  AuthSession? session;
  bool _restoringSession = true;
  String? _restoreError;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final restored = await api.restoreSession();
      if (!mounted) return;
      setState(() {
        session = restored;
        _restoreError = null;
        _restoringSession = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _restoreError = error.toString();
        _restoringSession = false;
      });
    }
  }

  @override
  void dispose() {
    api.close();
    super.dispose();
  }

  Future<void> logout() async {
    try {
      await api.signOut();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to end session: $error')));
      return;
    }
    if (!mounted) return;
    setState(() {
      session = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Stark Group VMS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: ivory,
        colorScheme: ColorScheme.fromSeed(
          seedColor: forest,
          primary: forest,
          secondary: accent,
          surface: ivory,
        ),
        textTheme: ThemeData.light().textTheme.apply(
          bodyColor: ink,
          displayColor: ink,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(
            borderSide: const BorderSide(color: Color(0xFFDBE3DA)),
            borderRadius: BorderRadius.circular(12),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 15,
            vertical: 15,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: ButtonStyle(
            animationDuration: const Duration(milliseconds: 200),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            ),
            elevation: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.hovered) ? 9 : 2,
            ),
            shadowColor: WidgetStatePropertyAll(forest.withValues(alpha: 0.27)),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: ButtonStyle(
            animationDuration: const Duration(milliseconds: 200),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            ),
            elevation: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.hovered) ? 5 : 0,
            ),
            shadowColor: WidgetStatePropertyAll(forest.withValues(alpha: 0.20)),
          ),
        ),
      ),
      home: session != null
          ? FleetDashboardScreen(api: api, session: session!, onLogout: logout)
          : _restoringSession
          ? const _SessionStatusScreen(
              message: 'Restoring your session...',
              loading: true,
            )
          : _restoreError != null
          ? _SessionStatusScreen(
              message: 'Could not restore your session: $_restoreError',
              onRetry: () {
                setState(() => _restoringSession = true);
                _restoreSession();
              },
              onContinue: () => setState(() => _restoreError = null),
            )
          : AuthScreen(
              api: api,
              onAuthenticated: (s) => setState(() => session = s),
            ),
    );
  }
}

class _SessionStatusScreen extends StatelessWidget {
  final String message;
  final bool loading;
  final VoidCallback? onRetry;
  final VoidCallback? onContinue;

  const _SessionStatusScreen({
    required this.message,
    this.loading = false,
    this.onRetry,
    this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (loading) ...[
                  const CircularProgressIndicator(),
                  const SizedBox(height: 20),
                ],
                Text(message, textAlign: TextAlign.center),
                if (onRetry != null || onContinue != null) ...[
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    children: [
                      if (onRetry != null)
                        FilledButton(
                          onPressed: onRetry,
                          child: const Text('Retry'),
                        ),
                      if (onContinue != null)
                        TextButton(
                          onPressed: onContinue,
                          child: const Text('Continue to sign in'),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
