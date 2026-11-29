import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:venera_next/foundation/adaptive_detail.dart';
import 'package:venera_next/foundation/adaptive_layout.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/app_profile.dart';
import 'package:venera_next/routing/app_navigation.dart';
import 'package:venera_next/foundation/app_page_route.dart';
import 'package:venera_next/foundation/consts.dart';
import 'package:venera_next/foundation/context.dart';
import 'package:venera_next/foundation/edge_back_gesture.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/foundation/widget_utils.dart';

import 'consts.dart';
import 'gesture.dart';
import 'tv_navigation.dart';
import 'two_pane.dart';

class PaneItemEntry {
  String label;

  IconData icon;

  IconData activeIcon;

  PaneItemEntry({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}

class PaneActionEntry {
  String label;

  IconData icon;

  VoidCallback onTap;

  PaneActionEntry({
    required this.label,
    required this.icon,
    required this.onTap,
  });
}

class NaviPane extends StatefulWidget {
  const NaviPane({
    required this.paneItems,
    required this.paneActions,
    required this.pageBuilder,
    this.initialPage = 0,
    this.onPageChanged,
    required this.observer,
    required this.navigatorKey,
    super.key,
  });

  final List<PaneItemEntry> paneItems;

  final List<PaneActionEntry> paneActions;

  final Widget Function(int page) pageBuilder;

  final void Function(int index)? onPageChanged;

  final int initialPage;

  final NaviObserver observer;

  final GlobalKey<NavigatorState> navigatorKey;

  @override
  State<NaviPane> createState() => NaviPaneState();

  static NaviPaneState of(BuildContext context) {
    return context.findAncestorStateOfType<NaviPaneState>()!;
  }
}

typedef NaviItemTapListener = void Function(int);

class NaviPaneState extends State<NaviPane>
    with SingleTickerProviderStateMixin {
  bool _canPop = true;

  late int _currentPage = widget.initialPage;

  int get currentPage => _currentPage;

  set currentPage(int value) {
    if (value == _currentPage) return;
    _currentPage = value;
    widget.onPageChanged?.call(value);
  }

  void Function()? mainViewUpdateHandler;

  late AnimationController controller;

  final _naviItemTapListeners = <NaviItemTapListener>[];

  /// Right-hand pane used by the list-detail layout.
  final _detailNavigatorKey = GlobalKey<NavigatorState>();

  late final _detailObserver = _AdaptiveDetailObserver(_syncDetailActive);

  bool _detailActive = false;

  bool _expanded = false;

  /// Width available to the shell after landscape system-gesture insets.
  double _contentWidth = 0;

  double get _railWidth =>
      _contentWidth >= changePoint2 ? _kSideBarWidth : _kFoldedSideBarWidth;

  /// Splits the main area so the gutter is centred on the physical fold.
  ///
  /// The navigation rail belongs to the left book panel, so the detail pane
  /// starts exactly one hinge-half past the window centre instead of at the
  /// centre of the area that remains after the rail.
  double get _detailSplit {
    if (_contentWidth <= 0) return 0.5;
    final mainWidth = _contentWidth - _railWidth;
    final available = mainWidth - kFoldHingeGap;
    if (available <= 0) return 0.5;
    final first = _contentWidth / 2 - kFoldHingeGap / 2 - _railWidth;
    return (first / available).clamp(0.0, 1.0);
  }

  /// A comic detail that was pushed while the window was compact already owns
  /// the whole window. Keep it that way until it is popped; splitting the
  /// window at that moment would show a detail page inside the list pane.
  bool _mainRouteOwnsWholeWindow() {
    final routes = widget.observer.routes;
    if (routes.isEmpty) return false;
    final top = routes.last;
    return top is AppPageRoute && top.label == 'ComicPage';
  }

  bool _openDetail(AdaptiveDetailBuilder builder) {
    if (!mounted || !_expanded) return false;
    final navigator = _detailNavigatorKey.currentState;
    if (navigator == null) return false;
    navigator.push(
      AppPageRoute(builder: (_) => builder(), preventRebuild: false),
    );
    return true;
  }

  void _syncDetailActive() {
    final active = _detailNavigatorKey.currentState?.canPop() ?? false;
    if (!mounted || active == _detailActive) return;
    setState(() => _detailActive = active);
  }

  void _popDetail() {
    final navigator = _detailNavigatorKey.currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.maybePop();
    }
  }

  void addNaviItemTapListener(NaviItemTapListener listener) {
    _naviItemTapListeners.add(listener);
  }

  void removeNaviItemTapListener(NaviItemTapListener listener) {
    _naviItemTapListeners.remove(listener);
  }

  static const _kBottomBarHeight = 58.0;

  static const _kFoldedSideBarWidth = 72.0;

  static const _kSideBarWidth = 224.0;

  static const _kTopBarHeight = 48.0;

  void onNavigatorStateChange() {
    onRebuild(context);
  }

  void updatePage(int index) {
    for (var listener in _naviItemTapListeners) {
      listener(index);
    }
    if (widget.observer.routes.length > 1) {
      widget.navigatorKey.currentState!.popUntil((route) => route.isFirst);
    }
    if (currentPage == index) {
      return;
    }
    setState(() {
      currentPage = index;
    });
    mainViewUpdateHandler?.call();
  }

  @override
  void initState() {
    controller = AnimationController(
      duration: const Duration(milliseconds: 250),
      lowerBound: 0,
      upperBound: 3,
      vsync: this,
    );
    widget.observer.addListener(onNavigatorStateChange);
    super.initState();
  }

  @override
  void didUpdateWidget(covariant NaviPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.observer, widget.observer)) {
      oldWidget.observer.removeListener(onNavigatorStateChange);
      if (oldWidget.navigatorKey == widget.navigatorKey) {
        widget.observer._adoptRoutes(
          oldWidget.observer,
          widget.navigatorKey.currentState,
        );
      }
      widget.observer.addListener(onNavigatorStateChange);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    widget.observer.removeListener(onNavigatorStateChange);
    widget.observer._releaseDetachedNavigator();
    mainViewUpdateHandler = null;
    _naviItemTapListeners.clear();
    super.dispose();
  }

  double targetFormContext(BuildContext context) {
    final metrics = context.foldMetrics;
    if (TvNavigation.enabledOf(context)) {
      return metrics.size.width >= 960 ? 3 : 2;
    }
    double target = 0;
    if (metrics.isExpanded) {
      target = 2;
    }
    if (metrics.isWide) {
      target = 3;
    }
    return target;
  }

  double? animationTarget;

  void onRebuild(BuildContext context) {
    double target = targetFormContext(context);
    if (controller.value != target || animationTarget != target) {
      if (controller.isAnimating) {
        if (animationTarget == target) {
          return;
        } else {
          controller.stop();
        }
      }
      controller.animateTo(target);
      animationTarget = target;
    }
  }

  @override
  Widget build(BuildContext context) {
    onRebuild(context);
    // Desktop windows keep their existing single-content layout; the
    // list-detail pane is for mobile book-style foldables.
    _expanded =
        context.isExpanded &&
        App.isMobile &&
        !AppProfile.current.isTv &&
        !_mainRouteOwnsWholeWindow();
    final mq = MediaQuery.of(context);
    final sideInsets = (App.isMobile && mq.orientation == Orientation.landscape)
        ? EdgeInsets.only(
            left: math.max(mq.viewPadding.left, mq.systemGestureInsets.left),
            right: math.max(mq.viewPadding.right, mq.systemGestureInsets.right),
          )
        : EdgeInsets.zero;
    _contentWidth = math.max(0, mq.size.width - sideInsets.horizontal);
    return _NaviPopScope(
      action: () {
        if (_detailNavigatorKey.currentState?.canPop() ?? false) {
          _popDetail();
          return;
        }
        if (appNavigation.mainNavigatorKey!.currentState!.canPop()) {
          appNavigation.mainNavigatorKey!.currentState!.maybePop();
        } else {
          SystemNavigator.pop();
        }
      },
      popGesture: App.isIOS && context.isExpanded,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final value = controller.value;
          Widget content = Stack(
            children: [
              Positioned(
                left: _kFoldedSideBarWidth * ((value - 2.0).clamp(-1.0, 0.0)),
                top: 0,
                bottom: 0,
                child: buildLeft(),
              ),
              Positioned.fill(
                left:
                    _kFoldedSideBarWidth * ((value - 1).clamp(0, 1)) +
                    (_kSideBarWidth - _kFoldedSideBarWidth) *
                        ((value - 2).clamp(0, 1)),
                child: buildMainView(),
              ),
            ],
          );
          if (sideInsets != EdgeInsets.zero) {
            content = Padding(padding: sideInsets, child: content);
          }
          return content;
        },
      ),
    );
  }

  Widget buildMainView() {
    final main = _NaviHeroScope(
      key: ValueKey(widget.navigatorKey),
      child: PopScope(
        canPop: _canPop && !_detailActive,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) {
            return;
          }
          if (_detailActive) {
            _popDetail();
            return;
          }
          widget.navigatorKey.currentState?.maybePop(result);
        },
        child: NotificationListener<NavigationNotification>(
          onNotification: (NavigationNotification notification) {
            final bool nextCanPop = !notification.canHandlePop;
            if (nextCanPop != _canPop) {
              setState(() {
                _canPop = nextCanPop;
              });
            }
            return false;
          },
          child: Navigator(
            observers: [widget.observer],
            key: widget.navigatorKey,
            onGenerateRoute: (settings) => AppPageRoute(
              preventRebuild: false,
              builder: (context) {
                return _NaviMainView(state: this);
              },
            ),
          ),
        ),
      ),
    );

    final detail = _buildDetailNavigator();
    return AdaptiveDetailScope(
      open: _openDetail,
      child: _expanded
          ? TwoPane(
              primary: main,
              secondary: detail,
              axis: Axis.horizontal,
              hingeGap: kFoldHingeGap,
              split: _detailSplit,
              gutter: const FoldGutter(
                axis: Axis.horizontal,
                thickness: kFoldHingeGap,
                showDivider: true,
              ),
            )
          : _detailActive
          ? Stack(
              children: [
                main,
                Positioned.fill(
                  child: PaneViewport(child: detail),
                ),
              ],
            )
          : main,
    );
  }

  Widget _buildDetailNavigator() {
    return Navigator(
      key: _detailNavigatorKey,
      observers: [_detailObserver],
      onGenerateRoute: (settings) => AppPageRoute(
        preventRebuild: false,
        builder: (context) => const _AdaptiveDetailPlaceholder(),
      ),
    );
  }

  Widget buildMainViewContent() {
    return widget.pageBuilder(currentPage);
  }

  Widget buildTop() {
    return Material(
      child: Container(
        padding: const EdgeInsets.only(left: 16, right: 16),
        height: _kTopBarHeight,
        width: double.infinity,
        child: Row(
          children: [
            Text(
              widget.paneItems[currentPage].label,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const Spacer(),
            for (var action in widget.paneActions)
              Tooltip(
                message: action.label,
                child: IconButton(
                  icon: Icon(action.icon),
                  onPressed: action.onTap,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget buildBottom() {
    return Material(
      textStyle: Theme.of(context).textTheme.labelSmall,
      elevation: 0,
      child: Container(
        height: _kBottomBarHeight,
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
              width: 1,
            ),
          ),
        ),
        child: Row(
          children: List<Widget>.generate(widget.paneItems.length, (index) {
            return Expanded(
              child: _SingleBottomNaviWidget(
                enabled: currentPage == index,
                entry: widget.paneItems[index],
                onTap: () {
                  updatePage(index);
                },
                key: ValueKey(index),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget buildLeft() {
    final value = controller.value;
    final topPadding = MediaQuery.paddingOf(context).top;
    final dividerColor = Theme.of(context).colorScheme.outlineVariant;
    const paddingHorizontal = 12.0;
    return Material(
      child: SizedBox(
        width:
            _kFoldedSideBarWidth +
            (_kSideBarWidth - _kFoldedSideBarWidth) * ((value - 2).clamp(0, 1)),
        height: double.infinity,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: paddingHorizontal,
              ),
              child: Column(
                children: [
                  const SizedBox(height: 16),
                  SizedBox(height: topPadding),
                  ...List<Widget>.generate(
                    widget.paneItems.length,
                    (index) => _SideNaviWidget(
                      autofocus: TvNavigation.enabledOf(context) && index == 0,
                      enabled: currentPage == index,
                      entry: widget.paneItems[index],
                      showTitle: value == 3,
                      onTap: () {
                        updatePage(index);
                      },
                      key: ValueKey(index),
                    ),
                  ),
                  const Spacer(),
                  ...List<Widget>.generate(
                    widget.paneActions.length,
                    (index) => _PaneActionWidget(
                      entry: widget.paneActions[index],
                      showTitle: value == 3,
                      key: ValueKey(index + widget.paneItems.length),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            Positioned(
              top: topPadding,
              right: 0,
              bottom: 0,
              child: ColoredBox(
                color: dividerColor,
                child: const SizedBox(width: 1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SideNaviWidget extends StatelessWidget {
  const _SideNaviWidget({
    required this.enabled,
    required this.entry,
    required this.onTap,
    required this.showTitle,
    this.autofocus = false,
    super.key,
  });

  final bool enabled;

  final PaneItemEntry entry;

  final VoidCallback onTap;

  final bool showTitle;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final icon = Icon(enabled ? entry.activeIcon : entry.icon);
    return ClickInkWell(
      autofocus: autofocus,
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        height: TvNavigation.enabledOf(context) ? 48 : 38,
        decoration: BoxDecoration(
          color: enabled ? colorScheme.primaryContainer : null,
          borderRadius: BorderRadius.circular(12),
        ),
        child: showTitle
            ? Row(
                children: [icon, const SizedBox(width: 12), Text(entry.label)],
              )
            : Align(alignment: Alignment.centerLeft, child: icon),
      ),
    ).paddingVertical(4);
  }
}

class _PaneActionWidget extends StatelessWidget {
  const _PaneActionWidget({
    required this.entry,
    required this.showTitle,
    super.key,
  });

  final PaneActionEntry entry;

  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(entry.icon);
    return ClickInkWell(
      onTap: entry.onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        height: TvNavigation.enabledOf(context) ? 48 : 38,
        child: showTitle
            ? Row(
                children: [icon, const SizedBox(width: 12), Text(entry.label)],
              )
            : Align(alignment: Alignment.centerLeft, child: icon),
      ),
    ).paddingVertical(4);
  }
}

class _SingleBottomNaviWidget extends StatefulWidget {
  const _SingleBottomNaviWidget({
    required this.enabled,
    required this.entry,
    required this.onTap,
    super.key,
  });

  final bool enabled;

  final PaneItemEntry entry;

  final VoidCallback onTap;

  @override
  State<_SingleBottomNaviWidget> createState() =>
      _SingleBottomNaviWidgetState();
}

class _SingleBottomNaviWidgetState extends State<_SingleBottomNaviWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController controller;

  bool isHovering = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _SingleBottomNaviWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) {
      if (widget.enabled) {
        controller.forward(from: 0);
      } else {
        controller.reverse(from: 1);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    controller = AnimationController(
      value: widget.enabled ? 1 : 0,
      vsync: this,
      duration: fastAnimationDuration,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (details) => setState(() => isHovering = true),
          onExit: (details) => setState(() => isHovering = false),
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: widget.onTap,
            child: buildContent(),
          ),
        );
      },
    );
  }

  Widget buildContent() {
    final value = controller.value;
    final colorScheme = Theme.of(context).colorScheme;
    final icon = Icon(
      widget.enabled ? widget.entry.activeIcon : widget.entry.icon,
    );
    return Center(
      child: Container(
        width: 64,
        height: 28,
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(32)),
          color: isHovering ? colorScheme.surfaceContainer : Colors.transparent,
        ),
        child: Center(
          child: Container(
            width: 32 + value * 32,
            height: 28,
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.all(Radius.circular(32)),
              color: value != 0
                  ? colorScheme.secondaryContainer
                  : Colors.transparent,
            ),
            child: Center(child: icon),
          ),
        ),
      ),
    );
  }
}

class NaviObserver extends NavigatorObserver implements Listenable {
  var routes = Queue<Route>();
  NavigatorState? _owner;

  void _adoptRoutes(NaviObserver previous, NavigatorState? owner) {
    _owner = owner;
    routes
      ..clear()
      ..addAll(previous.routes.where((route) => route.navigator == owner));
    previous._owner = null;
    previous.routes.clear();
  }

  void _releaseDetachedNavigator() {
    if (navigator == null) {
      _owner = null;
      routes.clear();
    }
  }

  void _bindNavigator() {
    if (!identical(_owner, navigator)) {
      _owner = navigator;
      routes.clear();
    }
  }

  int get pageCount {
    int count = 0;
    for (var route in routes) {
      if (route is AppPageRoute) {
        count++;
      }
    }
    return count;
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    _bindNavigator();
    routes.remove(route);
    notifyListeners();
  }

  @override
  void didPush(Route route, Route? previousRoute) {
    _bindNavigator();
    routes.addLast(route);
    notifyListeners();
  }

  @override
  void didRemove(Route route, Route? previousRoute) {
    _bindNavigator();
    routes.remove(route);
    notifyListeners();
  }

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    _bindNavigator();
    final stack = routes.toList();
    final index = oldRoute == null ? -1 : stack.indexOf(oldRoute);
    if (index >= 0) {
      if (newRoute == null) {
        stack.removeAt(index);
      } else {
        stack[index] = newRoute;
      }
      routes
        ..clear()
        ..addAll(stack);
    } else if (newRoute != null) {
      routes.addLast(newRoute);
    }
    notifyListeners();
  }

  List<VoidCallback> listeners = [];

  @override
  void addListener(VoidCallback listener) {
    listeners.add(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    listeners.remove(listener);
  }

  void notifyListeners() {
    for (final listener in List<VoidCallback>.of(listeners)) {
      if (listeners.contains(listener)) listener();
    }
  }
}

class _AdaptiveDetailObserver extends NavigatorObserver {
  _AdaptiveDetailObserver(this.onChanged);

  final VoidCallback onChanged;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    onChanged();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    onChanged();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    onChanged();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    onChanged();
  }
}

/// Empty right-hand pane shown before a comic is selected.
class _AdaptiveDetailPlaceholder extends StatelessWidget {
  const _AdaptiveDetailPlaceholder();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      child: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.auto_stories_outlined,
                size: 48,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                "Details".tl,
                style: TextStyle(fontSize: 16, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NaviPopScope extends StatefulWidget {
  const _NaviPopScope({
    required this.child,
    this.popGesture = false,
    required this.action,
  });

  final Widget child;
  final bool popGesture;
  final VoidCallback action;

  @override
  State<_NaviPopScope> createState() => _NaviPopScopeState();
}

class _NaviPopScopeState extends State<_NaviPopScope> {
  double _progress = 0;

  @override
  Widget build(BuildContext context) {
    return EdgeBackGestureDetector(
      enabled: () => widget.popGesture,
      onStart: () => _progress = 0,
      onUpdate: (delta) => _progress = (_progress + delta).clamp(0, 1),
      onEnd: (velocity) {
        final shouldPop = velocity.abs() >= 1
            ? velocity > 0 && _progress >= 0.1
            : _progress >= 0.5;
        _progress = 0;
        if (shouldPop) widget.action();
      },
      onCancel: () => _progress = 0,
      child: widget.child,
    );
  }
}

class _NaviHeroScope extends StatefulWidget {
  const _NaviHeroScope({required this.child, super.key});

  final Widget child;

  @override
  State<_NaviHeroScope> createState() => _NaviHeroScopeState();
}

class _NaviHeroScopeState extends State<_NaviHeroScope> {
  // A flight must keep its observer through rebuilds and finish with its navigator.
  late final _controller = MaterialApp.createMaterialHeroController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      HeroControllerScope(controller: _controller, child: widget.child);
}

class _NaviMainView extends StatefulWidget {
  const _NaviMainView({required this.state});

  final NaviPaneState state;

  @override
  State<_NaviMainView> createState() => _NaviMainViewState();
}

class _NaviMainViewState extends State<_NaviMainView> {
  NaviPaneState get state => widget.state;

  @override
  void initState() {
    state.mainViewUpdateHandler = _update;
    super.initState();
  }

  void _update() => setState(() {});

  void _detach(NaviPaneState previous) {
    if (previous.mainViewUpdateHandler == _update) {
      previous.mainViewUpdateHandler = null;
    }
  }

  @override
  void didUpdateWidget(covariant _NaviMainView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.state, state)) {
      _detach(oldWidget.state);
      state.mainViewUpdateHandler = _update;
    }
  }

  @override
  void dispose() {
    _detach(state);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var shouldShowAppBar = state.controller.value < 2;
    return Column(
      children: [
        if (shouldShowAppBar) state.buildTop().paddingTop(context.padding.top),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: shouldShowAppBar,
            child: AnimatedSwitcher(
              duration: fastAnimationDuration,
              child: state.buildMainViewContent(),
            ),
          ),
        ),
        if (shouldShowAppBar)
          state.buildBottom().paddingBottom(context.padding.bottom),
      ],
    );
  }
}
