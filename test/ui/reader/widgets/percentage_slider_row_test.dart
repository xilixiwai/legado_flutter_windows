import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/widgets/percentage_slider_row.dart';

void main() {
  testWidgets('supports exact percentage input and one-percent slider steps', (
    tester,
  ) async {
    var value = 0.49;

    Future<void> pumpControl() {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => PercentageSliderRow(
                label: '图片透明',
                value: value,
                min: 0.25,
                max: 0.72,
                inputKey: const ValueKey('opacityInput'),
                onChanged: (nextValue) {
                  value = nextValue;
                  setState(() {});
                },
              ),
            ),
          ),
        ),
      );
    }

    await pumpControl();

    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.divisions, 47);

    await tester.enterText(find.byKey(const ValueKey('opacityInput')), '51');
    await tester.pump();

    expect(value, closeTo(0.51, 0.0001));
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('opacityInput')))
          .controller!
          .text,
      '51',
    );
  });

  testWidgets('clamps manual input when editing is submitted', (tester) async {
    var value = 0.49;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => PercentageSliderRow(
              label: '图片透明',
              value: value,
              min: 0.25,
              max: 0.72,
              inputKey: const ValueKey('opacityInput'),
              onChanged: (nextValue) {
                value = nextValue;
                setState(() {});
              },
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byKey(const ValueKey('opacityInput')), '2');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(value, closeTo(0.25, 0.0001));
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('opacityInput')))
          .controller!
          .text,
      '25',
    );
  });
}
