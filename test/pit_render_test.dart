import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:volcanodash/pit/pit_offline.dart';
import 'package:volcanodash/pit/pit_slug.dart';

// PitAlert now owns its own navigation and depends on CoalVault /
// CoalPulse / CoalBell instances, so wiring a widget test around
// it requires a full harness. That coverage lives in an
// integration test — here we keep the layout smoke checks for the
// simpler PitOffline surface plus a standalone EmberSlug/SmokeSlug
// sizing assertion.

void main() {
  testWidgets('EmberSlug and SmokeSlug honour explicit dimensions',
      (WidgetTester tester) async {
    const double w = 220;
    const double h = 48;

    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                EmberSlug(
                  caption: 'ACCEPT',
                  width: w,
                  height: h,
                  onTap: () {},
                ),
                const SizedBox(height: 10),
                SmokeSlug(
                  caption: 'SKIP',
                  width: w,
                  height: h,
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final Rect accept = tester.getRect(find.byType(EmberSlug).first);
    final Rect skip = tester.getRect(find.byType(SmokeSlug).first);

    expect(accept.width, closeTo(w, 0.5));
    expect(accept.height, closeTo(h, 0.5));
    expect(skip.width, closeTo(w, 0.5));
    expect(skip.height, closeTo(h, 0.5));
    expect(accept.top, lessThan(skip.top));
  });

  testWidgets('PitOffline shows a single RETRY EmberSlug',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(MaterialApp(
      home: PitOffline.callback(onRetry: () {}),
    ));
    await tester.pump();

    expect(find.text('RETRY'), findsOneWidget);
    expect(find.byType(EmberSlug), findsOneWidget);
    expect(find.byType(SmokeSlug), findsNothing);
  });
}
