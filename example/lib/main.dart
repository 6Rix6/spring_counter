import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:spring_counter/spring_counter.dart';

void main() => runApp(const SampleApp());

class SampleApp extends StatelessWidget {
  const SampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SpringCounter sample',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const SamplePage(),
    );
  }
}

class SamplePage extends StatefulWidget {
  const SamplePage({super.key});

  @override
  State<SamplePage> createState() => _SamplePageState();
}

class _SamplePageState extends State<SamplePage> {
  final _random = math.Random();

  double _value = 1234.56;
  int _seconds = 59;
  bool _dinamicMotionValue = false;

  void _add(double delta) => setState(() => _value += delta);

  void _randomize() => setState(() {
    // Random value across a wide range so the digit count changes often.
    final magnitude = math.pow(10, _random.nextInt(7)).toDouble();
    _value = (_random.nextDouble() - 0.3) * magnitude * 10;
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('SpringCounter Example')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          _Section(
            label: 'Basic (integer, grouped)',
            child: SpringCounter(
              value: _value.roundToDouble(),
              style: text.displayMedium,
            ),
          ),

          _Section(
            label: 'Currency (prefix + fractionDigits: 2)',
            child: SpringCounter(
              value: _value,
              fractionDigits: 2,
              prefix: '\$',
              style: text.displaySmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),

          _Section(
            label: 'Custom separators + suffix',
            child: SpringCounter(
              value: _value,
              fractionDigits: 1,
              groupSeparator: '.',
              decimalSeparator: ',',
              suffix: ' €',
              style: text.headlineMedium,
            ),
          ),

          _Section(
            label: 'No separator, fade: false, custom motion',
            child: SpringCounter(
              value: _value.roundToDouble(),
              groupSeparator: null,
              fade: false,
              motion: const MaterialSpringMotion.expressiveSpatialFast(),
              style: text.headlineMedium?.copyWith(color: Colors.teal),
            ),
          ),

          _Section(
            label:
                'No animation'
                '(respect MediaQuery.disableAnimationsOf(context))',
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: SpringCounter(
                value: _value.roundToDouble(),
                groupSeparator: null,
                fade: false,
                motion: const MaterialSpringMotion.expressiveSpatialFast(),
                style: text.headlineMedium?.copyWith(color: Colors.teal),
                respectDisableAnimations: true,
              ),
            ),
          ),

          _Section(
            label:
                'Dinamic motion'
                ' (${_dinamicMotionValue ? "MaterialSpringMotion.expressiveSpatialFast" : "CupertinoMotion.smooth"})',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SpringCounter(
                  value: _value.roundToDouble(),
                  style: text.headlineMedium,
                  motion: _dinamicMotionValue
                      ? const MaterialSpringMotion.expressiveSpatialFast()
                      : const CupertinoMotion.smooth(),
                ),
                const Spacer(),
                Switch(
                  value: _dinamicMotionValue,
                  onChanged: (v) => setState(() => _dinamicMotionValue = v),
                ),
              ],
            ),
          ),

          _Section(
            label: 'Zero padding (minIntegerDigits: 2)',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SpringCounter(
                  value: (_seconds ~/ 60).toDouble(),
                  minIntegerDigits: 2,
                  style: text.headlineMedium,
                ),
                Text(':', style: text.headlineMedium),
                SpringCounter(
                  value: (_seconds % 60).toDouble(),
                  minIntegerDigits: 2,
                  style: text.headlineMedium,
                ),
                const Spacer(),
                IconButton.filledTonal(
                  onPressed: () => setState(() => _seconds++),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Controls that drive the shared [_value].
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(onPressed: () => _add(1), child: const Text('+1')),
              FilledButton(
                onPressed: () => _add(10.5),
                child: const Text('+10.5'),
              ),
              FilledButton(
                onPressed: () => _add(1000),
                child: const Text('+1,000'),
              ),
              OutlinedButton(
                onPressed: () => _add(-1),
                child: const Text('-1'),
              ),
              OutlinedButton(
                onPressed: () => _add(-1000),
                child: const Text('-1,000'),
              ),
              FilledButton.tonal(
                onPressed: _randomize,
                child: const Text('Random'),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _randomize,
        child: const Icon(Icons.shuffle_rounded),
      ),
    );
  }
}

/// Small labeled container used to group each demo.
class _Section extends StatelessWidget {
  const _Section({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: Theme.of(context).colorScheme.outline),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
