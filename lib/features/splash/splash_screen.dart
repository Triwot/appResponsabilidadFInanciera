import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_logo.dart';
import '../../data/sync/sync_service.dart';
import '../../main.dart';
import '../auth/data/auth_service.dart';
import '../auth/presentation/login_screen.dart';

/// Pantalla de bienvenida animada que garantiza base local lista antes de abrir [HomeShell].
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({
    super.key,
    this.displayDuration = const Duration(milliseconds: 1600),
  });

  final Duration displayDuration;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    );
    _scaleAnimation = Tween<double>(
      begin: 0.86,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

    _controller.forward();
    unawaited(_waitAndNavigate());
  }

  Future<void> _waitAndNavigate() async {
    await Future.wait([
      Future<void>.delayed(widget.displayDuration),
      ref.read(appDatabaseProvider).database,
    ]);
    if (!mounted) return;

    final authService = ref.read(authServiceProvider);
    final Widget destination;
    if (!authService.isAuthRequired || authService.hasActiveSession) {
      if (authService.hasActiveSession) {
        ref.read(syncServiceProvider).syncInBackground();
      }
      destination = const HomeShell();
    } else {
      destination = const LoginScreen();
    }

    await Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 360),
        pageBuilder: (_, _, _) => destination,
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            Center(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: const AppLogo(size: 136),
                ),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(bottom: 28),
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: Text(
                  'by Triwot',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
