import 'package:flutter/material.dart';
import 'package:sevanest_worker_app/app/route_names.dart';

/// Ensures Android system back and app-bar back actions inside secondary
/// modules never terminate the application unexpectedly when no back route
/// exists on the current navigator stack.
class InAppBackGuard extends StatelessWidget {
  const InAppBackGuard({
    super.key,
    required this.child,
    this.fallbackHomeTabIndex = 0,
    this.onFallbackNavigate,
    this.enabled = true,
  });

  final Widget child;
  final int fallbackHomeTabIndex;
  final VoidCallback? onFallbackNavigate;
  final bool enabled;

  static bool _canResolveNamedFallback(BuildContext context) {
    final app = context.findAncestorWidgetOfExactType<MaterialApp>();
    if (app == null) return false;
    if (app.onGenerateRoute != null) return true;
    return app.routes?.containsKey(RouteNames.home) ?? false;
  }

  /// Handles an explicit back action (e.g. AppBar leading button or system back).
  static void handleBack(
    BuildContext context, {
    int fallbackHomeTabIndex = 0,
    VoidCallback? onFallbackNavigate,
  }) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.maybePop();
      return;
    }
    if (onFallbackNavigate != null) {
      if (_canResolveNamedFallback(context)) {
        onFallbackNavigate();
      }
      return;
    }
    if (_canResolveNamedFallback(context)) {
      navigator.pushNamedAndRemoveUntil(
        RouteNames.home,
        (route) => false,
        arguments: fallbackHomeTabIndex,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final canPopRoute = ModalRoute.of(context)?.canPop ?? false;
    return PopScope(
      canPop: canPopRoute,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        handleBack(
          context,
          fallbackHomeTabIndex: fallbackHomeTabIndex,
          onFallbackNavigate: onFallbackNavigate,
        );
      },
      child: child,
    );
  }
}
