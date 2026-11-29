import 'package:flutter/widgets.dart';
import 'package:venera_next/foundation/context.dart';

/// Builds a detail page without receiving a context, matching
/// `BuildContext.to`'s builder contract.
typedef AdaptiveDetailBuilder = Widget Function();

/// Registers a list-detail host with the current navigation subtree.
///
/// The host lives in the main shell. When it returns `true` from [open], the
/// detail widget is shown inside the right-hand pane instead of being pushed
/// over the whole window.
class AdaptiveDetailScope extends InheritedWidget {
  const AdaptiveDetailScope({
    required this.open,
    required super.child,
    super.key,
  });

  final bool Function(AdaptiveDetailBuilder builder) open;

  static AdaptiveDetailScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AdaptiveDetailScope>();
  }

  @override
  bool updateShouldNotify(AdaptiveDetailScope oldWidget) {
    // The opener is a method on the host state. Layout changes rebuild the
    // shell itself; dependants only need the scope to stay reachable.
    return false;
  }
}

/// Opens a comic/details page through the adaptive list-detail host.
///
/// Falls back to a normal full-screen push on compact windows, when no host is
/// available, or when [context] is null.
Future<T?> openAdaptiveDetail<T>(
  BuildContext? context,
  AdaptiveDetailBuilder builder,
) {
  if (context == null) return Future<T?>.value();
  final scope = AdaptiveDetailScope.maybeOf(context);
  if (scope != null && scope.open(builder)) {
    return Future<T?>.value();
  }
  return context.to<T>(builder);
}
