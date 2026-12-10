import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpibrasil/config/app_config.dart';
import 'package:mpibrasil/constants.dart';
import 'package:mpibrasil/generated/l10n.dart';
import 'package:mpibrasil/screens/login/login_page.dart';
import 'package:mpibrasil/widgets/drawer.dart';
import 'package:mpibrasil/widgets/env_badge.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'MPI Brasil',
      packageName: 'br.org.socialtech.mpibrasil',
      version: '2.3.5',
      buildNumber: '1',
      buildSignature: '',
    );
  });

  group('AppConfig.isNonProductionEnvValue', () {
    test('returns false for empty, whitespace, and production values', () {
      expect(AppConfig.isNonProductionEnvValue(''), isFalse);
      expect(AppConfig.isNonProductionEnvValue('   '), isFalse);
      expect(AppConfig.isNonProductionEnvValue('prod'), isFalse);
      expect(AppConfig.isNonProductionEnvValue('PROD'), isFalse);
      expect(AppConfig.isNonProductionEnvValue('production'), isFalse);
      expect(AppConfig.isNonProductionEnvValue(' Production '), isFalse);
    });

    test('returns true for non-production environment labels', () {
      expect(AppConfig.isNonProductionEnvValue('dev'), isTrue);
      expect(AppConfig.isNonProductionEnvValue('staging'), isTrue);
      expect(AppConfig.isNonProductionEnvValue('preview'), isTrue);
      expect(AppConfig.isNonProductionEnvValue('pr-42'), isTrue);
    });
  });

  group('EnvBadge', () {
    testWidgets('renders nothing when env is empty or production', (
      tester,
    ) async {
      for (final env in ['', '   ', 'prod', 'production']) {
        await tester.pumpWidget(
          MaterialApp(home: Scaffold(body: EnvBadge(env: env))),
        );
        expect(find.byType(Text), findsNothing);
      }
    });

    testWidgets('renders uppercase label with expected color per environment', (
      tester,
    ) async {
      final cases = <String, Color>{
        'dev': kColorMPIBlue,
        'staging': const Color(0xFFD97706),
        'pr-42': const Color(0xFF7C3AED),
        'preview': const Color(0xFF7C3AED),
      };

      for (final entry in cases.entries) {
        await tester.pumpWidget(
          MaterialApp(home: Scaffold(body: EnvBadge(env: entry.key))),
        );

        expect(find.text(entry.key.toUpperCase()), findsOneWidget);

        final container = tester.widget<Container>(find.byType(Container));
        final decoration = container.decoration! as BoxDecoration;
        expect(decoration.color, entry.value);
      }
    });

    testWidgets('AppDrawer reflects compile-time APP_ENV setting', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: const [
              S.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: S.delegate.supportedLocales,
            home: Scaffold(body: AppDrawer()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      if (AppConfig.isNonProductionEnv) {
        expect(find.byType(EnvBadge), findsOneWidget);
        expect(find.text(AppConfig.appEnv.toUpperCase()), findsOneWidget);
        expect(find.text('v2.3.5'), findsOneWidget);
      } else {
        expect(find.byType(EnvBadge), findsNothing);
        expect(find.text('v2.3.5'), findsNothing);
      }
    });

    testWidgets('LoginPage reflects compile-time APP_ENV setting', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: const [
              S.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: S.delegate.supportedLocales,
            home: LoginPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('v2.3.5'), findsOneWidget);
      if (AppConfig.isNonProductionEnv) {
        expect(find.byType(EnvBadge), findsOneWidget);
        expect(find.text(AppConfig.appEnv.toUpperCase()), findsOneWidget);
      } else {
        expect(find.byType(EnvBadge), findsNothing);
      }
    });
  });
}
