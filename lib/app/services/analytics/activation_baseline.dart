/// Pure app-only activation/retention cohort math for Android analytics.
///
/// Consumes already-collected event rows (for example PostHog exports) and
/// returns aggregate counts only. Raw distinct ids, sessions and replay links
/// never appear in the output.
class ActivationEvent {
  /// Opaque join key (PostHog person/distinct id). Used only for grouping.
  final String distinctId;
  final String event;

  /// Event time; normalized to UTC for cohort day boundaries.
  final DateTime timestampUtc;

  /// Release label from app version + build number, e.g. `5.4.0+18`.
  final String release;

  /// True only for store-published release builds (debug/profile/test builds
  /// and unknown builds must be false).
  final bool isReleaseBuild;

  /// True for events emitted by the mobile app (`source: mobile`).
  final bool isApp;

  const ActivationEvent({
    required this.distinctId,
    required this.event,
    required this.timestampUtc,
    required this.release,
    required this.isReleaseBuild,
    required this.isApp,
  });
}

class ActivationDefinitions {
  ActivationDefinitions._();

  /// Minimum eligible first opens a release cohort needs before numerators and
  /// percentages are interpretable.
  static const int minCohortSize = 20;

  /// Build-mode values attached by [PostHogService].
  static const String releaseBuildMode = 'release';
  static const String profileBuildMode = 'profile';
  static const String debugBuildMode = 'debug';

  /// First catalog value action that counts as activation. Searching alone is
  /// discovery, not activation; opening a detail or taking a value action is.
  static const Set<String> catalogActionEvents = {
    'api_detail_view',
    'api_save',
    'api_project_add',
    'api_outbound_doc',
    'api_detail_agent_handoff',
  };

  /// Native PostHog lifecycle event that marks an app open.
  static const String appOpenedEvent = 'Application Opened';
}

class ReleaseActivationBaseline {
  final String release;

  /// Eligible first-open users in this release cohort (always an aggregate).
  final int firstOpens;

  /// Whether the cohort meets [ActivationDefinitions.minCohortSize].
  final bool interpretable;

  /// Null when [interpretable] is false to avoid small-count over-reading.
  final int? activatedUsers;
  final double? activationRate;
  final int? d1Retained;
  final double? d1RetentionRate;
  final int? d7Retained;
  final double? d7RetentionRate;

  const ReleaseActivationBaseline({
    required this.release,
    required this.firstOpens,
    required this.interpretable,
    this.activatedUsers,
    this.activationRate,
    this.d1Retained,
    this.d1RetentionRate,
    this.d7Retained,
    this.d7RetentionRate,
  });
}

/// Groups eligible release-build app events into first-open release cohorts.
///
/// Definitions:
/// - First open: earliest eligible app event per distinct id. The native
///   `Application Opened` lifecycle event is eligible like any other app event,
///   so delegates without lifecycle events still get a first session for free.
/// - Release cohort: release recorded on the first open. Later upgrades keep
///   the user in their original install-release cohort.
/// - Activation: any [ActivationDefinitions.catalogActionEvents] event at or
///   after first open.
/// - D1/D7 return: any eligible app event on UTC calendar day +1 / +7 from the
///   first-open UTC day (D0).
///
/// Warm/uninstalled accounts cannot be separated from a fresh install in
/// app-only telemetry, so this is a first-open cohort, not a store install
/// cohort.
Map<String, ReleaseActivationBaseline> computeActivationBaseline(
  Iterable<ActivationEvent> events, {
  int minCohortSize = ActivationDefinitions.minCohortSize,
}) {
  final byActor = <String, List<ActivationEvent>>{};
  for (final event in events) {
    if (!event.isApp || !event.isReleaseBuild) continue;
    if (event.distinctId.trim().isEmpty) continue;
    if (event.release.trim().isEmpty) continue;
    byActor.putIfAbsent(event.distinctId, () => []).add(event);
  }

  final totals = <String, _CohortAccumulator>{};
  for (final actorEvents in byActor.values) {
    actorEvents.sort(
      (a, b) => a.timestampUtc.toUtc().compareTo(b.timestampUtc.toUtc()),
    );
    final first = actorEvents.first;
    final firstDay = _utcDay(first.timestampUtc);
    final release = first.release.trim();
    final cohort = totals.putIfAbsent(release, _CohortAccumulator.new);
    cohort.firstOpens++;

    var activated = false;
    var d1 = false;
    var d7 = false;
    for (final event in actorEvents) {
      if (ActivationDefinitions.catalogActionEvents.contains(event.event)) {
        activated = true;
      }
      final dayDelta = _utcDay(event.timestampUtc).difference(firstDay).inDays;
      if (dayDelta == 1) d1 = true;
      if (dayDelta == 7) d7 = true;
    }
    if (activated) cohort.activated++;
    if (d1) cohort.d1++;
    if (d7) cohort.d7++;
  }

  final releases = totals.keys.toList()..sort();
  final result = <String, ReleaseActivationBaseline>{};
  for (final release in releases) {
    final c = totals[release]!;
    final interpretable = c.firstOpens >= minCohortSize;
    result[release] = ReleaseActivationBaseline(
      release: release,
      firstOpens: c.firstOpens,
      interpretable: interpretable,
      activatedUsers: interpretable ? c.activated : null,
      activationRate: interpretable ? c.activated / c.firstOpens : null,
      d1Retained: interpretable ? c.d1 : null,
      d1RetentionRate: interpretable ? c.d1 / c.firstOpens : null,
      d7Retained: interpretable ? c.d7 : null,
      d7RetentionRate: interpretable ? c.d7 / c.firstOpens : null,
    );
  }
  return result;
}

DateTime _utcDay(DateTime timestamp) {
  final utc = timestamp.toUtc();
  return DateTime.utc(utc.year, utc.month, utc.day);
}

class _CohortAccumulator {
  int firstOpens = 0;
  int activated = 0;
  int d1 = 0;
  int d7 = 0;
}
