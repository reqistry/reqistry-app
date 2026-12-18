# Android activation and retention baseline (app-only)

Status: definitions and executable cohort math only. PostHog and Play Console
are not connected in this workspace, so no live metrics are published here and
none should be inferred from this document. Reconfirm any December 2026 audit
numbers against a fresh release-only export.

## Scope and source of truth

- Source: PostHog events emitted by the Flutter app (`source: mobile`).
- Unit: anonymized PostHog `distinct_id` (the backend device/user id already
  used by `PostHogService.identify`). Never export raw ids, session ids,
  replay URLs, query text, or notification bodies.
- Release label: `app_version` + `build_number` (for example `5.4.0+18`) from
  `PostHogService` event context.
- Test-build exclusion: include only store-published release builds. Prefer
  the `build_mode: release` property added to app events; for historical
  events without `build_mode` (including native `Application Opened`), use a
  published Android build-number allowlist and drop missing/unknown builds.
  Debug/profile builds, emulator test runs and local fixtures are excluded.

Analytics first opens are **not** store-reported installs. Play Console counts
include installs that never opened the app, reinstalls, uninstalled devices,
and install attribution windows that app events cannot see. Keep the two
reported side by side with different labels; never use Play installs as the
denominator for activation or retention and never reconcile one into the other.

## Definitions

Implemented in `lib/app/services/analytics/activation_baseline.dart`.

- **First open**: earliest eligible release-build app event per `distinct_id`.
  Every app event proves a foreground session; the native PostHog
  `Application Opened` event is accepted and no separate open event is added.
- **Release cohort**: the release recorded on that first open. Users who
  upgrade stay in their original first-open release cohort; later release
  events do not move them.
- **First useful catalog action (activation)**: first event in the install
  history that is `api_detail_view`, `api_save`, `api_project_add`,
  `api_outbound_doc`, or `api_detail_agent_handoff`, at or after first open.
  Search (`api_search`) alone is discovery and does not count as activation.
- **D1 return**: any eligible app event on UTC calendar day D0 + 1, where D0 is
  the UTC day of first open. **D7 return**: same for D0 + 7. Day boundaries are
  UTC calendar days, not rolling 24-hour windows.
- **Rates**: activated / D1 retained / D7 retained divided by the cohort's
  eligible first opens.

## Small counts and caveats

- Cohorts with fewer than 20 eligible first opens are marked
  `interpretable: false`; numerator counts and rates are withheld (`null`) so
  a handful of users is not read as a trend. Treat 20–49 as directional only.
- App-only telemetry cannot perfectly separate a fresh install from a warm or
  reinstalled device that shares a stored identity; this is a first-open
  cohort, not a store install cohort.
- Identity merge before/after `PostHogService.identify` can move early events;
  use the PostHog person id from the export and never expose it.
- Offline/background events may arrive late; freeze a cohort window (for
  example 8 completed UTC days after D0) before reading D7.

## Verification

`test/activation_baseline_test.dart` runs a synthetic release cohort covering
activation, D1, D7, excluded debug/non-app events, a below-threshold release,
and an upgrade after first open:

```bash
/tmp/opencode/flutter-sdk/flutter/bin/flutter test test/activation_baseline_test.dart
```
