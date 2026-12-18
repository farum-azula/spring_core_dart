import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:spring_boot_starter_flutter/src/magnifier/pinch_gestures.dart';

/// Magnifies [child] as a browser magnifies a page: a pinch on a
/// trackpad, or Ctrl and the wheel, enlarges it about the pointer, up to
/// [maxScale] times, and pinching back to its size ends it. While it is
/// magnified, two fingers (or the wheel) pan the magnified part first and
/// scroll the page once that reaches its edge, so the page is read where
/// it is enlarged; taps and the pointer land where they show.
///
/// The app is not laid out again: it is painted larger, so its text stays
/// sharp. At its own size nothing is in between (no layer, no transform).
/// A widget inside that takes the pinch through Flutter's pointer signal
/// resolver keeps it; one that listens to it directly (an
/// `InteractiveViewer`, a map) goes in an [ExcludePageMagnifier], over
/// which the magnifier neither magnifies nor pans.
///
/// On the web, a browser cannot magnify a Flutter page by itself: Flutter
/// takes the pinch, and one it let through would shrink its view into a
/// corner of the zoomed page. Safari sends its pinch as gesture events of
/// its own; the magnifier takes those on macOS too.
///
/// Every notification of [resetOn] shows the page at its own size again:
/// with a `PageChanges`, each page starts at its own size, as a browser
/// shows a new page.
/// `spring.flutter.magnifier.enabled: true` puts it around the app
/// (`PageMagnifierCustomizer`); without the starter's app, wrap the app's
/// root:
///
/// ```dart
/// MaterialApp(
///   builder: (context, child) => PageMagnifier(child: child),
///   home: const Home(),
/// );
/// ```
class PageMagnifier extends SingleChildRenderObjectWidget {
  /// Magnifies [child] up to [maxScale] times, back to its own size on
  /// every notification of [resetOn].
  const PageMagnifier({
    this.maxScale = 4,
    this.resetOn,
    super.child,
    super.key,
  }) : assert(maxScale >= 1, 'maxScale is 1 or more');

  /// How many times the magnifier enlarges [child] at most.
  final double maxScale;

  /// Shows [child] at its own size again on each of its notifications,
  /// such as a `PageChanges`'; `null` keeps the enlargement until the
  /// pinch ends it.
  final Listenable? resetOn;

  @override
  RenderPageMagnifier createRenderObject(BuildContext context) =>
      RenderPageMagnifier(maxScale: maxScale, resetOn: resetOn);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPageMagnifier renderObject,
  ) {
    renderObject
      ..maxScale = maxScale
      ..resetOn = resetOn;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('maxScale', maxScale))
      ..add(DiagnosticsProperty<Listenable>('resetOn', resetOn));
  }
}

/// The render object of [PageMagnifier]: its [scale], the [origin] of
/// what shows, and the [zoom] and [pan] the pointer drives.
class RenderPageMagnifier extends RenderProxyBox {
  /// A magnifier up to [maxScale] times, back to its own size on every
  /// notification of [resetOn].
  RenderPageMagnifier({
    this._maxScale = 4,
    this._resetOn,
    RenderBox? child,
  }) : super(child);

  double _maxScale;
  Listenable? _resetOn;
  double _scale = 1;
  Offset _origin = Offset.zero;
  void Function()? _stopGestures;
  bool _gesturing = false;

  /// How many times the magnifier enlarges the child at most.
  double get maxScale => _maxScale;

  set maxScale(double value) {
    if (value == _maxScale) {
      return;
    }
    _maxScale = value;
    if (_scale > value && hasSize) {
      zoom(value / _scale, Offset.zero);
    }
  }

  /// Shows the child at its own size again on each of its notifications.
  Listenable? get resetOn => _resetOn;

  set resetOn(Listenable? value) {
    if (value == _resetOn) {
      return;
    }
    if (attached) {
      _resetOn?.removeListener(reset);
      value?.addListener(reset);
    }
    _resetOn = value;
  }

  /// How many times the child shows enlarged; 1 at its own size.
  double get scale => _scale;

  /// The child's point at the top left corner of the box.
  Offset get origin => _origin;

  /// Enlarges the child [factor] times more, keeping the child's point
  /// under [focal] (a point of this box) where it is; within 1 and
  /// [maxScale].
  void zoom(double factor, Offset focal) {
    final scale = math.min(math.max(_scale * factor, 1.0), _maxScale);
    if (scale == _scale) {
      return;
    }
    final under = _origin + focal / _scale;
    _scale = scale;
    _origin = scale == 1 ? Offset.zero : _clamped(under - focal / scale);
    markNeedsPaint();
  }

  /// Moves what shows by [delta], points of this box, as far as the
  /// child's edges let it; returns the part it could not move.
  Offset pan(Offset delta) {
    if (_scale == 1) {
      return delta;
    }
    final to = _clamped(_origin + delta / _scale);
    final moved = (to - _origin) * _scale;
    if (moved != Offset.zero) {
      _origin = to;
      markNeedsPaint();
    }
    return delta - moved;
  }

  /// Shows the child at its own size again.
  void reset() {
    if (_scale != 1) {
      _scale = 1;
      _origin = Offset.zero;
      markNeedsPaint();
    }
  }

  bool _pans(Offset delta) =>
      _scale != 1 && _clamped(_origin + delta / _scale) != _origin;

  Offset _clamped(Offset origin) {
    final width = size.width - size.width / _scale;
    final height = size.height - size.height / _scale;
    return Offset(
      origin.dx.clamp(0.0, math.max(0.0, width)),
      origin.dy.clamp(0.0, math.max(0.0, height)),
    );
  }

  Matrix4 get _transform =>
      Matrix4.diagonal3Values(_scale, _scale, 1)
        ..setTranslationRaw(-_origin.dx * _scale, -_origin.dy * _scale, 0);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _resetOn?.addListener(reset);
    _stopGestures = listenToPinchGestures(
      start: () => _gesturing = true,
      change: (factor, x, y) => zoom(factor, globalToLocal(Offset(x, y))),
      end: () => _gesturing = false,
    );
  }

  @override
  void detach() {
    _stopGestures?.call();
    _stopGestures = null;
    _resetOn?.removeListener(reset);
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    if (_scale != 1) {
      _origin = _clamped(_origin);
    }
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) {
      return false;
    }
    final pan = _scale == 1
        ? null
        : _MagnifierEntry(this, position, result, first: true);
    if (pan != null) {
      result.add(pan);
    }
    final from = result.path.length;
    final hit = hitTestChildren(result, position: position);
    final children = result.path.length - from;
    pan?.children(from, children);
    result.add(
      _MagnifierEntry(this, position, result, first: false)
        ..children(from, children),
    );
    return hit;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_scale == 1) {
      return super.hitTestChildren(result, position: position);
    }
    return result.addWithPaintTransform(
      transform: _transform,
      position: position,
      hitTest: (result, position) =>
          super.hitTestChildren(result, position: position),
    );
  }

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    if (event is! PointerSignalEvent ||
        entry is! _MagnifierEntry ||
        entry.excluded) {
      return;
    }
    final resolver = GestureBinding.instance.pointerSignalResolver;
    final first = entry.first;
    if (first && event is PointerScrollEvent && _pans(event.scrollDelta)) {
      resolver.register(event, (event) {
        pan((event as PointerScrollEvent).scrollDelta);
      });
    } else if (!first && event is PointerScaleEvent && !_gesturing) {
      resolver.register(event, (event) {
        zoom((event as PointerScaleEvent).scale, event.localPosition);
      });
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    super.applyPaintTransform(child, transform);
    if (_scale != 1) {
      transform.multiply(_transform);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) {
      return;
    }
    if (_scale == 1) {
      layer = null;
      context.paintChild(child, offset);
      return;
    }
    layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      (context, offset) => context.pushTransform(
        needsCompositing,
        offset,
        _transform,
        super.paint,
      ),
      oldLayer: layer is ClipRectLayer ? layer! as ClipRectLayer : null,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('scale', _scale))
      ..add(DiagnosticsProperty<Offset>('origin', _origin));
  }
}

/// Leaves the pinch over [child] to it: a [PageMagnifier] around neither
/// magnifies nor pans over it, for a widget that zooms and pans by itself
/// and listens to the pointer directly, such as an `InteractiveViewer`.
///
/// ```dart
/// ExcludePageMagnifier(child: InteractiveViewer(child: map))
/// ```
class ExcludePageMagnifier extends SingleChildRenderObjectWidget {
  /// Leaves the pinch over [child] to it.
  const ExcludePageMagnifier({required super.child, super.key});

  @override
  RenderExcludePageMagnifier createRenderObject(BuildContext context) =>
      RenderExcludePageMagnifier();
}

/// The render object of [ExcludePageMagnifier]: a mark in the hit test
/// the magnifier looks for.
class RenderExcludePageMagnifier extends RenderProxyBox {}

// The magnifier's two places in a hit test: before its child (the first,
// while it is magnified), so a scroll pans the magnified page before a
// scrollable inside takes it, and after it, so a pinch a widget inside
// takes stays with that widget. Each knows where the child's entries are,
// to look for an ExcludePageMagnifier among them only when a signal comes.
final class _MagnifierEntry extends BoxHitTestEntry {
  _MagnifierEntry(
    super.target,
    super.localPosition,
    this._result, {
    required this.first,
  });

  final HitTestResult _result;
  final bool first;
  int _from = 0;
  int _count = 0;

  void children(int from, int count) {
    _from = from;
    _count = count;
  }

  bool get excluded => _result.path
      .skip(_from)
      .take(_count)
      .any((entry) => entry.target is RenderExcludePageMagnifier);
}
