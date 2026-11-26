import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:motor/motor.dart';

/// An animated number display where each digit "rolls" vertically like an
/// odometer whenever [value] changes.
///
/// Features:
/// * Per-digit rolling animation driven by a [Motion] (spring by default).
/// * Digits are added / removed with a width + fade transition when the
///   number of integer digits changes (e.g. 99 -> 100).
/// * Optional thousands separator, decimal places, zero padding,
///   prefix and suffix.
/// * Roll direction follows the change: increasing values roll up,
///   decreasing values roll down.
/// * Uses tabular figures so every digit has the same width.
/// * Always laid out left-to-right, even under an RTL [Directionality].
///
/// Example:
/// ```dart
/// SpringCounter(
///   value: 1234.5,
///   fractionDigits: 2,
///   prefix: '\$',
///   style: const TextStyle(fontSize: 32),
/// )
/// ```
class SpringCounter extends StatefulWidget {
  /// Creates an animated number counter.
  ///
  /// [fractionDigits] must be between 0 and 20 (the range supported by
  /// [double.toStringAsFixed]) and [minIntegerDigits] must not be negative.
  const SpringCounter({
    super.key,
    required this.value,
    this.fractionDigits = 0,
    this.minIntegerDigits = 0,
    this.style,
    this.motion,
    this.groupSeparator = ',',
    this.decimalSeparator = '.',
    this.prefix,
    this.suffix,
    this.fade = true,
    this.respectDisableAnimations = true,
  }) : assert(fractionDigits >= 0 && fractionDigits <= 20),
       assert(minIntegerDigits >= 0);

  /// The number to display. Changing this value triggers the animation.
  ///
  /// Must be finite and have an absolute value below `1e21`. This is checked
  /// with an assert in debug mode; in release mode an invalid value is
  /// displayed as `0`.
  ///
  /// Negative values are shown with a leading minus sign (U+2212).
  final double value;

  /// Number of digits shown after the decimal point.
  /// `0` (default) shows an integer only.
  final int fractionDigits;

  /// Minimum number of integer digits. The integer part is left-padded with
  /// zeros up to this length (e.g. `minIntegerDigits: 2` shows `5` as `05`
  /// and `5.25` as `05.25`). Useful for clocks and timers.
  final int minIntegerDigits;

  /// Text style for all parts of the counter (digits, separators, prefix and
  /// suffix). Merged on top of the ambient [DefaultTextStyle].
  /// Tabular figures are always enabled so digit widths stay constant.
  final TextStyle? style;

  /// The motion (spring / curve) used for rolling and for digit
  /// enter / exit transitions. Can be changed at runtime.
  /// Defaults to [MaterialSpringMotion.expressiveSpatialDefault].
  final Motion? motion;

  /// Separator inserted between every group of three integer digits.
  /// Set to `null` to disable grouping. Defaults to `','`.
  final String? groupSeparator;

  /// Separator between the integer and fractional parts. Only shown when
  /// [fractionDigits] is greater than 0. Defaults to `'.'`.
  final String decimalSeparator;

  /// Optional static text displayed before the number (e.g. `'\$'`).
  /// Not animated.
  final String? prefix;

  /// Optional static text displayed after the number (e.g. `'%'`, `' pts'`).
  /// Not animated.
  final String? suffix;

  /// Whether digits fade in / out while rolling.
  /// When `false`, digits stay fully opaque and are only clipped.
  final bool fade;

  /// Whether to skip the rolling animation and show the number as plain text
  /// when the platform asks to disable animations
  /// (see [MediaQuery.disableAnimationsOf]). Defaults to `true`.
  final bool respectDisableAnimations;

  @override
  State<SpringCounter> createState() => _SpringCounterState();
}

class _SpringCounterState extends State<SpringCounter> {
  /// Integer digits keyed by place value (0 = ones, 1 = tens, 2 = hundreds...).
  final Map<int, int> _intDigits = {};

  /// Integer part as a zero-padded string (used for the semantics label).
  String _intStr = '0';

  /// Fractional part as a string (used for the semantics label).
  String _fracStr = '';

  /// Fractional digits in display order (first = tenths).
  List<int> _fracDigits = const [];

  /// Number of integer digits required by the current value.
  int _count = 1;

  /// Number of integer digit slots currently rendered. May be larger than
  /// [_count] while removed digits are still animating out.
  int _renderCount = 1;

  /// Whether the minus sign should be visible.
  bool _negative = false;

  /// Direction of the last change: 1 = increased, -1 = decreased, 0 = same.
  int _trend = 0;

  /// False on first build (no intro animation); true after the first update.
  bool _animateIn = false;

  /// Place values whose exit animation has finished but which have not yet
  /// been removed from the tree.
  final Set<int> _exited = {};

  Motion get _motion =>
      widget.motion ?? const MaterialSpringMotion.expressiveSpatialDefault();

  @override
  void initState() {
    super.initState();
    _parse();
  }

  @override
  void didUpdateWidget(SpringCounter old) {
    super.didUpdateWidget(old);
    _animateIn = true;
    _trend = widget.value > old.value
        ? 1
        : widget.value < old.value
        ? -1
        : 0;
    _parse();
    _exited.removeWhere((p) => p < _count);
  }

  /// Splits [SpringCounter.value] into integer / fractional digits and
  /// updates sign, digit count and render count.
  void _parse() {
    assert(
      widget.value.isFinite && widget.value.abs() < 1e21,
      'SpringCounter.value must be finite and below 1e21 in absolute value, '
      'but was ${widget.value}.',
    );
    // Fall back to 0 in release mode so invalid input cannot corrupt layout.
    final valid = widget.value.isFinite && widget.value.abs() < 1e21;
    final v = valid ? widget.value : 0.0;

    final fixed = v.abs().toStringAsFixed(widget.fractionDigits);
    final parts = fixed.split('.');

    // Pad only the integer part, so the decimal point and fraction digits
    // do not count towards [minIntegerDigits].
    final intStr = parts[0].padLeft(widget.minIntegerDigits, '0');
    _intStr = intStr;
    _fracStr = parts.length > 1 ? parts[1] : '';

    _count = intStr.length;
    for (var i = 0; i < intStr.length; i++) {
      _intDigits[intStr.length - 1 - i] = intStr.codeUnitAt(i) - 48;
    }
    _fracDigits = _fracStr.codeUnits.map((c) => c - 48).toList();

    // Hide the minus sign when the rounded value is zero (avoids "-0.00").
    _negative = v < 0 && RegExp('[1-9]').hasMatch(fixed);
    _renderCount = math.max(_renderCount, _count);
  }

  /// Called when a digit slot finishes its exit animation. Shrinks the
  /// rendered slot count once the highest removed digits are fully gone.
  void _onDigitExited(int place) {
    if (!mounted) return;
    _exited.add(place);
    var changed = false;
    while (_renderCount > _count && _exited.contains(_renderCount - 1)) {
      _exited.remove(_renderCount - 1);
      _renderCount--;
      changed = true;
    }
    if (changed) setState(() {});
  }

  /// Plain-text label exposed to screen readers.
  String get _semanticsLabel {
    final sign = _negative ? '-' : '';
    final frac = _fracStr.isEmpty ? '' : '.$_fracStr';
    return '${widget.prefix ?? ''}$sign$_intStr$frac${widget.suffix ?? ''}';
  }

  /// The number formatted as a single string (used when animations are disabled).
  String get _plainText {
    final sb = StringBuffer();
    if (widget.prefix != null) sb.write(widget.prefix);
    if (_negative) sb.write('\u2212');
    final sep = widget.groupSeparator;
    for (var i = 0; i < _intStr.length; i++) {
      // Insert a separator before every group of three digits from the right.
      if (sep != null && i > 0 && (_intStr.length - i) % 3 == 0) sb.write(sep);
      sb.write(_intStr[i]);
    }
    if (widget.fractionDigits > 0) {
      sb.write(widget.decimalSeparator);
      sb.write(_fracStr);
    }
    if (widget.suffix != null) sb.write(widget.suffix);
    return sb.toString();
  }

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style.merge(widget.style);
    final style = base.copyWith(
      fontFeatures: [...?base.fontFeatures, const FontFeature.tabularFigures()],
    );

    if (widget.respectDisableAnimations &&
        MediaQuery.disableAnimationsOf(context)) {
      // Reset animation bookkeeping so that switching back to the animated
      // mode does not roll every digit from 0 or keep stale slots.
      _renderCount = _count;
      _exited.clear();
      _animateIn = false;

      return Semantics(
        label: _semanticsLabel,
        textDirection: TextDirection.ltr,
        child: ExcludeSemantics(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(_plainText, style: style, maxLines: 1, softWrap: false),
          ),
        ),
      );
    }

    // Measure a single digit so every rolling slot has a fixed size.
    final tp = TextPainter(
      text: TextSpan(text: '0', style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final digitW = tp.width;
    final digitH = tp.height;
    tp.dispose();

    final motion = _motion;
    final animateIn = _animateIn;

    // Helper for non-rolling glyphs (sign, group separators) that
    // appear / disappear with a width + fade transition.
    Widget glyph(Key key, String text, bool present) => _PresenceBox(
      key: key,
      present: present,
      animateIn: animateIn,
      motion: motion,
      child: Text(text, style: style, maxLines: 1, softWrap: false),
    );

    final children = <Widget>[];

    if (widget.prefix != null) {
      children.add(Text(widget.prefix!, style: style));
    }

    // Minus sign (U+2212), animated in / out.
    children.add(glyph(const ValueKey('sign'), '\u2212', _negative));

    // Integer part, most significant digit first.
    for (var p = _renderCount - 1; p >= 0; p--) {
      // Group separator goes before every 3rd digit from the right.
      if (widget.groupSeparator != null && p % 3 == 2 && p + 1 < _renderCount) {
        children.add(
          glyph(ValueKey('s$p'), widget.groupSeparator!, p + 1 < _count),
        );
      }
      children.add(
        _PresenceBox(
          key: ValueKey('d$p'),
          present: p < _count,
          animateIn: animateIn,
          motion: motion,
          onExited: () => _onDigitExited(p),
          child: _RollingDigit(
            digit: _intDigits[p] ?? 0,
            trend: _trend,
            animateIn: animateIn,
            motion: motion,
            width: digitW,
            height: digitH,
            style: style,
            fade: widget.fade,
          ),
        ),
      );
    }

    // Fractional part (fixed length, so no enter / exit animation).
    if (widget.fractionDigits > 0) {
      children.add(Text(widget.decimalSeparator, style: style));
      for (var i = 0; i < _fracDigits.length; i++) {
        children.add(
          _RollingDigit(
            key: ValueKey('f$i'),
            digit: _fracDigits[i],
            trend: _trend,
            animateIn: false,
            motion: motion,
            width: digitW,
            height: digitH,
            style: style,
            fade: widget.fade,
          ),
        );
      }
    }

    if (widget.suffix != null) {
      children.add(Text(widget.suffix!, style: style));
    }

    // Expose a single clean label to screen readers instead of
    // individual rolling digits. Numbers are always laid out LTR, so the
    // digits never get mirrored under an RTL ambient Directionality.
    return Semantics(
      label: _semanticsLabel,
      textDirection: TextDirection.ltr,
      child: ExcludeSemantics(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            height: digitH,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

/// Animates its [child] in / out by scaling its width and opacity
/// between 0 and 1. Used for digits, the minus sign and group separators.
class _PresenceBox extends StatefulWidget {
  const _PresenceBox({
    super.key,
    required this.present,
    required this.animateIn,
    required this.motion,
    required this.child,
    this.onExited,
  });

  /// Whether the child should be visible (animates toward 1) or hidden
  /// (animates toward 0).
  final bool present;

  /// If false, a present child starts fully visible (no intro animation).
  final bool animateIn;

  /// Motion used for the transition.
  final Motion motion;

  /// The widget being shown / hidden.
  final Widget child;

  /// Called once the exit animation completes (only when [present] is false).
  final VoidCallback? onExited;

  @override
  State<_PresenceBox> createState() => _PresenceBoxState();
}

class _PresenceBoxState extends State<_PresenceBox>
    with SingleTickerProviderStateMixin {
  late final SingleMotionController _c;

  @override
  void initState() {
    super.initState();
    _c = SingleMotionController(
      motion: widget.motion,
      vsync: this,
      initialValue: (widget.present && !widget.animateIn) ? 1 : 0,
    );
    _c.addStatusListener((status) {
      if (status == AnimationStatus.completed && !widget.present) {
        widget.onExited?.call();
      }
    });
    if (widget.present && widget.animateIn) _c.animateTo(1);
  }

  @override
  void didUpdateWidget(_PresenceBox old) {
    super.didUpdateWidget(old);
    // Forward motion changes to the running controller.
    if (widget.motion != old.motion) {
      _c.motion = widget.motion;
    }
    if (widget.present != old.present) {
      _c.animateTo(widget.present ? 1 : 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final v = _c.value;
        return ClipRect(
          child: Align(
            alignment: Alignment.center,
            widthFactor: math.max(0.0, v),
            child: Opacity(opacity: v.clamp(0.0, 1.0).toDouble(), child: child),
          ),
        );
      },
    );
  }
}

/// A single digit slot that scrolls vertically between 0-9 (wrapping around).
///
/// The controller value is an unbounded "position" (e.g. 9 -> 10 rolls
/// from 9 to 0) so the digit always keeps rolling in one direction.
class _RollingDigit extends StatefulWidget {
  const _RollingDigit({
    super.key,
    required this.digit,
    required this.trend,
    required this.animateIn,
    required this.motion,
    required this.width,
    required this.height,
    required this.style,
    required this.fade,
  });

  /// Target digit (0-9).
  final int digit;

  /// Roll direction: 1 = up (value increased), -1 = down (value decreased).
  final int trend;

  /// If true, the digit rolls from 0 to [digit] on first build.
  final bool animateIn;

  /// Motion used for rolling.
  final Motion motion;

  /// Width of one digit cell (measured from a '0' glyph).
  final double width;

  /// Height of one digit cell.
  final double height;

  /// Text style used to render the digit.
  final TextStyle style;

  /// Whether the digit fades while it moves out of / into the cell.
  final bool fade;

  @override
  State<_RollingDigit> createState() => _RollingDigitState();
}

class _RollingDigitState extends State<_RollingDigit>
    with SingleTickerProviderStateMixin {
  late final SingleMotionController _c;

  /// Absolute (unwrapped) scroll target; `target % 10` is the shown digit.
  late double _target;

  @override
  void initState() {
    super.initState();
    _target = widget.digit.toDouble();
    _c = SingleMotionController(
      motion: widget.motion,
      vsync: this,
      initialValue: widget.animateIn ? 0 : _target,
    );
    if (widget.animateIn && _target != 0) _c.animateTo(_target);
  }

  @override
  void didUpdateWidget(_RollingDigit old) {
    super.didUpdateWidget(old);
    // Forward motion changes to the running controller.
    if (widget.motion != old.motion) {
      _c.motion = widget.motion;
    }
    final current = _target.round() % 10;
    if (widget.digit != current) {
      // Steps needed to reach the new digit going up / going down.
      final up = (widget.digit - current) % 10;
      final down = (current - widget.digit) % 10;
      _target += widget.trend < 0 ? -down : up;
      _c.animateTo(_target);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width;
    final h = widget.height;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final pos = _c.value;
        final f = pos.floor();
        return ClipRect(
          child: SizedBox(
            width: w,
            height: h,
            child: Stack(
              children: [
                // Only the two digits adjacent to the current position
                // are ever visible, so only those two are built.
                for (var k = f; k <= f + 1; k++)
                  Positioned(
                    left: 0,
                    top: (k - pos) * h,
                    width: w,
                    height: h,
                    child: Center(
                      child: Opacity(
                        opacity: widget.fade
                            ? (1 - (k - pos).abs()).clamp(0.0, 1.0).toDouble()
                            : 1,
                        child: Text(
                          '${k % 10}',
                          style: widget.style,
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
