import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:venera_next/foundation/consts.dart';

/// Width of the dead band reserved for the fold / hinge.
///
/// Flutter on iOS does not expose [MediaQueryData.displayFeatures], so the
/// hinge is modelled as a symmetric gap between two equal panes. The native
/// crease is narrower than this on most devices; keeping the gap slightly
/// larger guarantees that artwork never sits on the fold itself.
const double kFoldHingeGap = 16;

/// Geometry derived from the current [LayoutBuilder] constraints.
///
/// This is deliberately pure Dart. It never reads platform display features,
/// which are unavailable to Flutter on iOS foldables.
@immutable
class FoldMetrics {
  const FoldMetrics({required this.size, this.hingeGap = kFoldHingeGap});

  factory FoldMetrics.fromSize(Size size, {double hingeGap = kFoldHingeGap}) {
    return FoldMetrics(
      size: Size(math.max(0, size.width), math.max(0, size.height)),
      hingeGap: hingeGap,
    );
  }

  final Size size;
  final double hingeGap;

  /// Compact (< 600dp): phone / folded outer display.
  bool get isCompact => size.width < changePoint;

  /// Expanded (>= 600dp): unfolded inner display or a tablet window.
  bool get isExpanded => !isCompact;

  /// Very wide (>= 1300dp): fully expanded sidebar / desktop window.
  bool get isWide => size.width >= changePoint2;

  bool get isLandscape => size.width > size.height;

  bool get isPortrait => !isLandscape;

  /// The unfolded window is the only supported fold posture. The device is
  /// treated as a book-style fold: two panels of roughly equal size.
  bool get hasFold => isExpanded;

  /// A book-style fold is modelled with a vertical hinge in both postures:
  /// the two equal panels sit side by side. Gallery spreads can therefore
  /// align one page to each panel whenever the window is expanded.
  bool get supportsReaderSpread => isExpanded;

  /// Direction used by a generic two-pane layout.
  ///
  /// A landscape window has a vertical fold line, so panes are side by side.
  /// A portrait window has a horizontal fold line, so panes are stacked.
  Axis get paneAxis => isLandscape ? Axis.horizontal : Axis.vertical;

  /// Extent available to one pane after removing the hinge gap.
  double paneExtent(Axis axis) {
    final total = axis == Axis.horizontal ? size.width : size.height;
    return math.max(0, (total - hingeGap) / 2);
  }

  /// Width of one side of the book fold.
  double get paneWidth => paneExtent(Axis.horizontal);

  @override
  bool operator ==(Object other) =>
      other is FoldMetrics && other.size == size && other.hingeGap == hingeGap;

  @override
  int get hashCode => Object.hash(size, hingeGap);

  @override
  String toString() => 'FoldMetrics(size: $size, hingeGap: $hingeGap)';
}

/// Provides [FoldMetrics] to descendants.
///
/// Readers should usually use `context.foldMetrics` instead of looking this up
/// directly, so a missing scope degrades to [MediaQuery.sizeOf].
class AdaptiveLayoutScope extends InheritedWidget {
  const AdaptiveLayoutScope({
    required this.metrics,
    required super.child,
    super.key,
  });

  final FoldMetrics metrics;

  static FoldMetrics? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AdaptiveLayoutScope>()
        ?.metrics;
  }

  @override
  bool updateShouldNotify(AdaptiveLayoutScope oldWidget) {
    return metrics != oldWidget.metrics;
  }
}

/// Re-computes [FoldMetrics] from the incoming constraints.
///
/// Wrap the application root (inside `MaterialApp.builder`) and each split
/// pane. Wrapping a pane is important: a 280dp detail pane must see compact
/// metrics even when the whole window is expanded.
class AdaptiveLayout extends StatelessWidget {
  const AdaptiveLayout({
    required this.child,
    this.hingeGap = kFoldHingeGap,
    super.key,
  });

  final Widget child;
  final double hingeGap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fallback = MediaQuery.maybeOf(context)?.size ?? Size.zero;
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : fallback.width;
        final height = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : fallback.height;
        return AdaptiveLayoutScope(
          metrics: FoldMetrics.fromSize(
            Size(width, height),
            hingeGap: hingeGap,
          ),
          child: child,
        );
      },
    );
  }
}

/// Makes a split pane look like a standalone window to its descendants.
///
/// Besides publishing pane-sized [FoldMetrics], it replaces
/// [MediaQueryData.size]. Existing width checks (`context.width`, dialogs,
/// inline breakpoints in feature pages) therefore keep working instead of
/// believing they still own the full unfolded screen.
class PaneViewport extends StatelessWidget {
  const PaneViewport({
    required this.child,
    this.hingeGap = kFoldHingeGap,
    super.key,
  });

  final Widget child;
  final double hingeGap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final media = MediaQuery.of(context);
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : media.size.width;
        final height = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : media.size.height;
        final size = Size(width, height);
        return MediaQuery(
          data: media.copyWith(size: size),
          child: AdaptiveLayoutScope(
            metrics: FoldMetrics.fromSize(size, hingeGap: hingeGap),
            child: child,
          ),
        );
      },
    );
  }
}

extension FoldableBuildContext on BuildContext {
  /// Nearest layout metrics, falling back to the media query when no
  /// [AdaptiveLayout] is above this context.
  FoldMetrics get foldMetrics {
    return AdaptiveLayoutScope.maybeOf(this) ??
        FoldMetrics.fromSize(MediaQuery.maybeOf(this)?.size ?? Size.zero);
  }

  /// Expanded (unfolded) window per the project's 600dp breakpoint.
  bool get isExpanded => foldMetrics.isExpanded;

  bool get isCompactWindow => foldMetrics.isCompact;
}
