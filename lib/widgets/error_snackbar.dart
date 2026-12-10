import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mpibrasil/generated/l10n.dart';
import 'package:mpibrasil/providers/auth_provider.dart';
import 'package:mpibrasil/providers/auth_state.dart';

void showErrorSnackBar(
  BuildContext context,
  WidgetRef ref, {
  String? message,
  VoidCallback? onRetry,
}) {
  if (!context.mounted) return;
  if (ref.read(authNotifierProvider).valueOrNull is! Authenticated) return;

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message ?? S.current.loadingErrorGeneric),
      persist: false,
      action: onRetry == null
          ? null
          : SnackBarAction(
              label: S.current.tryAgain,
              textColor: Colors.white,
              onPressed: () {
                if (context.mounted) onRetry();
              },
            ),
    ),
  );
}
