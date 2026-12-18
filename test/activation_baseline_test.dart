import 'package:api_scout/app/services/analytics/activation_baseline.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ActivationEvent event({
    required String actor,
    required String name,
    required DateTime at,
    String release = '5.4.0+18',
    bool releaseBuild = true,
    bool app = true,
  }) =>
      ActivationEvent(
        distinctId: actor,
        event: name,
        timestampUtc: at,
        release: release,
        isReleaseBuild: releaseBuild,
        isApp: app,
      );

  test('synthetic cohort computes activation, D1 and D7 by release', () {
    final day0 = DateTime.utc(2026, 1, 1, 12);
    final events = <ActivationEvent>[];

    for (var i = 0; i < 25; i++) {
      final actor = 'release-actor-$i';
      events.add(event(actor: actor, name: 'Application Opened', at: day0));
      if (i < 15) {
        events.add(event(
          actor: actor,
          name: 'api_detail_view',
          at: day0.add(const Duration(minutes: 5)),
        ));
      }
      if (i < 10) {
        events.add(event(
          actor: actor,
          name: '\$screen',
          at: DateTime.utc(2026, 1, 2, 9),
        ));
      }
      if (i < 5) {
        events.add(event(
          actor: actor,
          name: 'api_save',
          at: DateTime.utc(2026, 1, 8, 9),
        ));
      }
    }

    // Debug/test builds and non-app sources never enter the baseline.
    events.add(event(
      actor: 'debug-actor',
      name: 'api_detail_view',
      at: day0,
      releaseBuild: false,
    ));
    events.add(event(
      actor: 'other-app-actor',
      name: 'api_detail_view',
      at: day0,
      app: false,
    ));

    // Latest release starts with 3 users: too small to interpret.
    for (var i = 0; i < 3; i++) {
      events.add(event(
        actor: 'small-actor-$i',
        name: 'Application Opened',
        at: DateTime.utc(2026, 2, 1),
        release: '5.5.0+19',
      ));
    }
    events.add(event(
      actor: 'small-actor-0',
      name: 'api_save',
      at: DateTime.utc(2026, 2, 2),
      release: '5.5.0+19',
    ));

    final baseline = computeActivationBaseline(events);

    final main = baseline['5.4.0+18']!;
    expect(main.firstOpens, 25);
    expect(main.interpretable, isTrue);
    expect(main.activatedUsers, 15);
    expect(main.activationRate, closeTo(0.6, 1e-9));
    expect(main.d1Retained, 10);
    expect(main.d1RetentionRate, closeTo(0.4, 1e-9));
    expect(main.d7Retained, 5);
    expect(main.d7RetentionRate, closeTo(0.2, 1e-9));

    final small = baseline['5.5.0+19']!;
    expect(small.firstOpens, 3);
    expect(small.interpretable, isFalse);
    expect(small.activatedUsers, isNull);
    expect(small.activationRate, isNull);
    expect(small.d1Retained, isNull);
    expect(small.d1RetentionRate, isNull);
    expect(small.d7Retained, isNull);
    expect(small.d7RetentionRate, isNull);

    expect(baseline.keys, ['5.4.0+18', '5.5.0+19']);
  });

  test('cohort stays with first-open release after an upgrade', () {
    final events = [
      event(
        actor: 'upgrader',
        name: 'Application Opened',
        at: DateTime.utc(2026, 1, 1),
      ),
      event(
        actor: 'upgrader',
        name: 'api_detail_view',
        at: DateTime.utc(2026, 1, 2),
        release: '5.5.0+19',
      ),
    ];

    final baseline = computeActivationBaseline(events, minCohortSize: 1);
    expect(baseline.keys, ['5.4.0+18']);
    expect(baseline['5.4.0+18']!.activatedUsers, 1);
    expect(baseline['5.4.0+18']!.d1Retained, 1);
  });
}
