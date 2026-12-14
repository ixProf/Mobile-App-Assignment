import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week12_performance/main.dart';
import 'package:week12_performance/models/run_options.dart';

void main() {
  testWidgets('presets and individual switches agree', (tester) async {
    await tester.pumpWidget(const PerformanceLabApp());

    expect(find.text('Performance Lab'), findsOneWidget);
    expect(find.text('Server traffic'), findsOneWidget);
    expect(find.text('Pending likes: 0'), findsOneWidget);

    Set<Preset> selected() => tester
        .widget<SegmentedButton<Preset>>(find.byType(SegmentedButton<Preset>))
        .selected;
    bool enabled(String label) => tester
        .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, label))
        .value;

    expect(selected(), {Preset.naive});
    expect(enabled('Fields'), isFalse);
    await tester.tap(find.text('Optimized'));
    await tester.pumpAndSettle();
    expect(selected(), {Preset.optimized});
    expect(enabled('Gzip'), isTrue);

    await tester.tap(find.widgetWithText(SwitchListTile, 'Gzip'));
    await tester.pumpAndSettle();
    expect(selected(), {Preset.custom});
    expect(enabled('Gzip'), isFalse);
    expect(enabled('Fields'), isTrue);
    expect(find.text('Server traffic'), findsOneWidget);
  });
}
