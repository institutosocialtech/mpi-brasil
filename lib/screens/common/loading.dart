import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:mpibrasil/constants.dart';
import 'package:mpibrasil/generated/l10n.dart';
import 'package:mpibrasil/models/api_exception.dart';
import 'package:mpibrasil/providers/auth_provider.dart';
import 'package:mpibrasil/providers/auth_state.dart';
import 'package:mpibrasil/providers/user_preferences_provider.dart';
import 'package:mpibrasil/screens/common/splashscreen.dart';

class LoadingScreen extends ConsumerStatefulWidget {
  const LoadingScreen({super.key});

  @override
  ConsumerState<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends ConsumerState<LoadingScreen> {
  final _secureStorage = const FlutterSecureStorage();
  String? _errorMessage;

  Future<void> _checkFirstBoot() async {
    if (mounted && _errorMessage != null) {
      setState(() => _errorMessage = null);
    }

    try {
      final firstBootString =
          await _secureStorage.read(key: 'firstBoot') ?? "true";
      final isFirstBoot = bool.parse(firstBootString);

      if (!mounted) return;
      await ref.read(userPreferencesNotifierProvider.notifier).fetchUserData();
      if (!mounted) return;
      final user = ref.read(userPreferencesNotifierProvider);

      if (!user.isProfileComplete) {
        await _secureStorage.write(key: 'firstBoot', value: "false");
        if (!mounted) return;
        Navigator.pushReplacementNamed(context, '/profile_setup');
      } else if (isFirstBoot) {
        await _secureStorage.write(key: 'firstBoot', value: "false");
        if (!mounted) return;
        Navigator.pushReplacementNamed(context, '/onboarding');
      } else {
        Navigator.pushReplacementNamed(context, '/search');
      }
    } on UnauthorizedException {
      if (!mounted) return;
      if (ref.read(authNotifierProvider).valueOrNull is! Authenticated) return;
      setState(() => _errorMessage = S.current.loadingErrorUnauthorized);
    } catch (_) {
      if (!mounted) return;
      if (ref.read(authNotifierProvider).valueOrNull is! Authenticated) return;
      setState(() => _errorMessage = S.current.loadingErrorGeneric);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkFirstBoot();
    });
  }

  @override
  Widget build(BuildContext context) {
    final errorMessage = _errorMessage;
    if (errorMessage == null) {
      return SplashScreen();
    }

    return Scaffold(
      backgroundColor: kColorMPIGreen,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: kColorMPIWhite,
                    size: 56,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    S.current.error,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: kColorMPIWhite,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    errorMessage,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: kColorMPIWhite,
                        ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _checkFirstBoot,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kColorMPIWhite,
                      foregroundColor: kColorMPIGreen,
                    ),
                    child: Text(S.current.tryAgain),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () =>
                        ref.read(authNotifierProvider.notifier).logout(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: kColorMPIWhite,
                      side: const BorderSide(color: kColorMPIWhite),
                    ),
                    child: Text(S.current.logout),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
