import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:venera_next/foundation/adaptive_layout.dart';

/// The dead band between two panes of a book-style fold.
///
/// It is intentionally insensitive and paints the surrounding surface so a
/// page never appears to continue underneath the hinge.
class FoldGutter extends StatelessWidget {
  const FoldGutter({
    this.axis = Axis.horizontal,
    this.thickness = kFoldHingeGap,
    this.background,
    this.dividerColor,
    this.showDivider = true,
    super.key,
  });

  /// [Axis.horizontal] creates a vertical band between left/right panes;
  /// [Axis.vertical] creates a horizontal band between top/bottom panes.
  final Axis axis;

  final double thickness;

  final Color? background;

  final Color? dividerColor;

  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bandColor = background ?? scheme.surface;
    final lineColor = dividerColor ?? scheme.outlineVariant;
    Widget? divider;
    if (showDivider) {
      divider = Container(
        width: axis == Axis.horizontal ? 1 : double.infinity,
        height: axis == Axis.vertical ? 1 : double.infinity,
        color: lineColor,
      );
    }
    return ExcludeSemantics(
      child: SizedBox(
        width: axis == Axis.horizontal ? thickness : null,
        height: axis == Axis.vertical ? thickness : null,
        child: ColoredBox(
          color: bandColor,
          child: divider == null
              ? const SizedBox.expand()
              : Center(child: divider),
        ),
      ),
    );
  }
}

/// A hinge-aware List-Detail split.
///
/// * Compact windows render only [primary]; details stay a normal push.
/// * Expanded windows render both panes with a [FoldGutter] between them.
///
/// Each pane is wrapped in [PaneViewport], so descendant width breakpoints see
/// the pane rather than the unfolded window.
class TwoPane extends StatelessWidget {
  const TwoPane({
    required this.primary,
    required this.secondary,
    this.axis,
    this.split = 0.5,
    this.hingeGap = kFoldHingeGap,
    this.secondaryExtent,
    this.gutter,
    super.key,
  });

  /// The list / master pane.
  final Widget primary;

  /// The detail pane.
  final Widget secondary;

  /// Defaults to [FoldMetrics.paneAxis] (side-by-side in landscape).
  final Axis? axis;

  /// Fraction of the available (hinge-excluded) extent given to [primary].
  final double split;

  final double hingeGap;

  /// Optional fixed extent for [secondary] (in logical pixels).
  ///
  /// Ignored when the requested extent cannot fit next to the primary pane.
  final double? secondaryExtent;

  final Widget? gutter;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final mediaSize = MediaQuery.maybeOf(context)?.size ?? Size.zero;
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : mediaSize.width;
        final height = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : mediaSize.height;
        final metrics = FoldMetrics.fromSize(
          Size(width, height),
          hingeGap: hingeGap,
        );
        if (!metrics.isExpanded) return primary;

        final resolvedAxis = axis ?? metrics.paneAxis;
        final total = resolvedAxis == Axis.horizontal
            ? constraints.maxWidth
            : constraints.maxHeight;
        final available = math.max(0.0, total - hingeGap);
        var second = (available * (1 - split)).clamp(0.0, available);
        final requested = secondaryExtent;
        if (requested != null && requested > 0) {
          second = math.min(math.max(requested, available * 0.35), available);
        }
        final first = available - second;

        final firstPane = PaneViewport(child: primary);
        final secondPane = PaneViewport(child: secondary);
        final divider =
            gutter ??
            FoldGutter(
              axis: resolvedAxis,
              thickness: hingeGap,
              background: Theme.of(context).colorScheme.surface,
              showDivider: true,
            );

        if (resolvedAxis == Axis.horizontal) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: first, child: firstPane),
              divider,
              SizedBox(width: second, child: secondPane),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: first, child: firstPane),
            divider,
            SizedBox(height: second, child: secondPane),
          ],
        );
      },
    );
  }
}
