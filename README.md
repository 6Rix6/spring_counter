# spring_counter

An odometer-style animated number counter for Flutter.
Each digit rolls up or down when the value changes.

![Demo](https://raw.githubusercontent.com/6Rix6/spring_counter/main/doc/demo.gif)

## Features

- Rolling digits driven by springs (or any [motor](https://pub.dev/packages/motor) `Motion`)
- Roll direction follows the change (up when increasing, down when decreasing)
- Digits are added / removed smoothly (e.g. `99` → `100`)
- Thousands separator, decimals, zero padding, prefix and suffix
- Tabular figures, so digits never jitter
- Always laid out left-to-right, even in RTL locales

## Getting started

```sh
flutter pub add spring_counter
```

## Usage

```dart
SpringCounter(
  value: 1234.5,
  fractionDigits: 2,
  prefix: '\$',
  style: const TextStyle(fontSize: 32),
)
```

Zero-padded timer:

```dart
SpringCounter(value: seconds.toDouble(), minIntegerDigits: 2)
```

Custom motion (requires `motor` in your own `pubspec.yaml`):

```dart
import 'package:motor/motor.dart';

SpringCounter(
  value: score.toDouble(),
  motion: CupertinoMotion.bouncy(),
)
```

See the [API reference](https://pub.dev/documentation/spring_counter/latest/) for all options.

## Notes

- `value` must be finite and below `1e21` in absolute value.
  Invalid values trigger an assert in debug mode and show `0` in release mode.
- The default motion is `MaterialSpringMotion.expressiveSpatialDefault()`.

## License

MIT
