import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/navigation_bar.dart';
import 'package:venera_next/components/two_pane.dart';
import 'package:venera_next/foundation/adaptive_detail.dart';
import 'package:venera_next/foundation/adaptive_layout.dart';
import 'package:venera_next/foundation/harmonyos.dart';

void main() {
  setUp(() => HarmonyOS.debugIsCurrent = true);
  tearDown(() => HarmonyOS.debugIsCurrent = null);

  testWidgets('details open in the fold pane and back closes the pane', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final navigatorKey = GlobalKey<NavigatorState>();
    final observer = NaviObserver();

    await tester.pumpWidget(
      MaterialApp(
        home: NaviPane(
          paneItems: [
            PaneItemEntry(
              label: 'List',
              icon: Icons.home_outlined,
              activeIcon: Icons.home,
            ),
          ],
          paneActions: const [],
          pageBuilder: (_) => Builder(
            builder: (context) => TextButton(
              onPressed: () => openAdaptiveDetail(
                context,
                () => const Center(child: Text('comic detail')),
              ),
              child: const Text('list'),
            ),
          ),
          observer: observer,
          navigatorKey: navigatorKey,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('comic detail'), findsNothing);
    expect(find.byType(PaneViewport), findsNWidgets(2));
    expect(find.byType(FoldGutter), findsOneWidget);

    await tester.tap(find.text('list'));
    await tester.pumpAndSettle();

    expect(find.text('list'), findsOneWidget);
    expect(find.text('comic detail'), findsOneWidget);
    // The detail lives to the right of the physical fold at x = 400.
    expect(tester.getCenter(find.text('comic detail')).dx, greaterThan(400));
    // The gutter itself is centred on the fold.
    expect(tester.getCenter(find.byType(FoldGutter)).dx, closeTo(400, 1));

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('comic detail'), findsNothing);
    expect(find.text('list'), findsOneWidget);
  });
}
