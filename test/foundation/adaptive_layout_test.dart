import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/two_pane.dart';
import 'package:venera_next/foundation/adaptive_layout.dart';

void main() {
  test('window size classes use the 600dp breakpoint', () {
    expect(FoldMetrics.fromSize(const Size(599, 800)).isCompact, isTrue);
    expect(FoldMetrics.fromSize(const Size(600, 800)).isExpanded, isTrue);
    expect(
      FoldMetrics.fromSize(const Size(1878 / 3, 2670 / 3)).isExpanded,
      isTrue,
    );
  });

  test('reader spreads use the two book panels in either posture', () {
    const landscape = FoldMetrics(size: Size(890, 626));
    const portrait = FoldMetrics(size: Size(626, 890));
    expect(landscape.supportsReaderSpread, isTrue);
    expect(portrait.supportsReaderSpread, isTrue);
    expect(portrait.isLandscape, isFalse);
  });

  test('panes reserve the hinge from the available width', () {
    const metrics = FoldMetrics(size: Size(890, 626), hingeGap: 16);
    expect(metrics.paneWidth, (890 - 16) / 2);
    expect(metrics.paneExtent(Axis.vertical), (626 - 16) / 2);
  });

  testWidgets('TwoPane renders equal panes around a gutter when expanded', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AdaptiveLayout(
          child: TwoPane(
            axis: Axis.horizontal,
            hingeGap: 16,
            primary: Text('list'),
            secondary: Text('detail'),
            gutter: FoldGutter(axis: Axis.horizontal, thickness: 16),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('list'), findsOneWidget);
    expect(find.text('detail'), findsOneWidget);
    expect(find.byType(FoldGutter), findsOneWidget);

    final panes = find.byType(PaneViewport);
    expect(panes, findsNWidgets(2));
    final first = tester.getSize(panes.at(0));
    final second = tester.getSize(panes.at(1));
    expect(first.width, (800 - 16) / 2);
    expect(second.width, (800 - 16) / 2);
  });

  testWidgets('TwoPane collapses to the primary pane below 600dp', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(
            width: 500,
            height: 700,
            child: TwoPane(primary: Text('list'), secondary: Text('detail')),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('list'), findsOneWidget);
    expect(find.text('detail'), findsNothing);
    expect(find.byType(PaneViewport), findsNothing);
  });

  testWidgets('PaneViewport exposes pane-sized media queries', (tester) async {
    late Size inner;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 320,
            height: 700,
            child: PaneViewport(
              child: Builder(
                builder: (context) {
                  inner = MediaQuery.sizeOf(context);
                  return Text('${context.foldMetrics.isExpanded}');
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(inner, tester.getSize(find.byType(PaneViewport)));
    expect(inner.width, 320);
    expect(find.text('false'), findsOneWidget);
  });
}
