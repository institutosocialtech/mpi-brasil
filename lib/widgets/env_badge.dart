import 'package:flutter/material.dart';
import 'package:mpibrasil/config/app_config.dart';
import 'package:mpibrasil/constants.dart';

/// Discreet pill badge identifying non-production builds (dev, staging, PR
/// previews). Renders nothing when [AppConfig.appEnv] is empty or production.
class EnvBadge extends StatelessWidget {
  const EnvBadge({super.key, this.env});

  /// Optional override for testing; defaults to [AppConfig.appEnv].
  final String? env;

  static const Color _stagingColor = Color(0xFFD97706);
  static const Color _previewColor = Color(0xFF7C3AED);

  static Color colorForEnv(String env) {
    final normalized = env.trim().toLowerCase();
    if (normalized == 'dev' ||
        normalized == 'development' ||
        normalized == 'local') {
      return kColorMPIBlue;
    }
    if (normalized == 'preview' ||
        normalized.startsWith('pr-') ||
        normalized.startsWith('pr#') ||
        normalized.startsWith('pr ')) {
      return _previewColor;
    }
    return _stagingColor;
  }

  @override
  Widget build(BuildContext context) {
    final value = (env ?? AppConfig.appEnv).trim();
    if (!AppConfig.isNonProductionEnvValue(value)) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: colorForEnv(value),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        value.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          height: 1.3,
        ),
      ),
    );
  }
}
