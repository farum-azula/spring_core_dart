import 'package:flutter/widgets.dart';

/// Tells its listeners when the app shows another page, so what belongs
/// to the page shown, such as a `PageMagnifier`'s enlargement, starts
/// over on the next one (`PageMagnifier(resetOn: changes)`).
///
/// A page is a [PageRoute] of the navigator it observes, pushed, replaced,
/// removed or popped; a dialog, a menu or a sheet (a [PopupRoute]) is
/// none. With a router, a page is also an address of the router with
/// another path: its delegate tells of every page of the app, those of
/// nested navigators (a shell's branches) too, which an observer of the
/// root navigator does not see. The router is read when the first
/// listener comes, so it may be made after this.
///
/// ```dart
/// final changes = PageChanges(router: () => routerConfig);
/// MaterialApp.router(
///   routerConfig: routerConfig,
///   builder: (context, child) =>
///       PageMagnifier(resetOn: changes, child: child),
/// );
/// ```
///
/// A `NavigatorObserver` belongs to one navigator: an app with a `home`
/// passes it in `navigatorObservers`.
final class PageChanges extends NavigatorObserver with ChangeNotifier {
  /// Page changes of the observed navigator and of the addresses of the
  /// router `router` returns.
  PageChanges({this._router});

  final RouterConfig<Object>? Function()? _router;
  RouterConfig<Object>? _watched;
  Object? _page;

  @override
  void addListener(VoidCallback listener) {
    final watch = !hasListeners;
    super.addListener(listener);
    if (watch) {
      _watch();
    }
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners) {
      _stop();
    }
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _changed(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _changed(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _changed(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _changed(newRoute ?? oldRoute);

  void _changed(Route<dynamic>? route) {
    if (route is PageRoute && hasListeners) {
      notifyListeners();
    }
  }

  void _watch() {
    final router = _router?.call();
    if (router == null) {
      return;
    }
    _watched = router;
    _page = _pageOf(router);
    router.routerDelegate.addListener(_routed);
  }

  void _stop() {
    _watched?.routerDelegate.removeListener(_routed);
    _watched = null;
  }

  void _routed() {
    final router = _watched;
    if (router == null) {
      return;
    }
    final page = _pageOf(router);
    if (page != _page) {
      _page = page;
      notifyListeners();
    }
  }

  static Object? _pageOf(RouterConfig<Object> router) {
    final configuration = router.routerDelegate.currentConfiguration;
    if (configuration == null) {
      return null;
    }
    final parser = router.routeInformationParser;
    if (parser == null) {
      return configuration;
    }
    return parser.restoreRouteInformation(configuration)?.uri.path;
  }
}
