import 'dart:convert';

import 'package:api_scout/app/data/models/api_detail.dart';

/// Builds the whitelist payload stored by POST /v1/passports. Bounded to
/// the backend 4000-char cap: warning texts are truncated, factor keys
/// and unknown-factor strings are clipped.
Map<String, dynamic> buildPassportPayload(ApiDetail detail,
    {DateTime? now}) {
  final at = now ?? DateTime.now().toUtc();
  final unknowns = <String>[
    if (detail.health.checkedAt == null) 'No probe observation yet',
    if (detail.trustScore?.score == null) 'No trust score computed',
  ];
  final warnings = detail.warnings
      .take(5)
      .map((w) => w.message.length > 200
          ? '${w.message.substring(0, 200)}…'
          : w.message)
      .toList();
  final payload = <String, dynamic>{
    'format': 'reqistry-decision/v1',
    'generatedAt': at.toIso8601String(),
    'apiId': detail.id,
    'slug': detail.slug,
    'name': detail.name,
    'health': {
      'status': detail.health.status.name,
      'checkedAt': detail.health.checkedAt?.toIso8601String(),
      'responseTimeMs': detail.health.responseTimeMs,
      'uptime30d': detail.health.uptime30d,
    },
    'confidence': {
      'score': detail.trustScore?.score,
      'level': detail.trustScore?.grade,
    },
    'unknownFactors': unknowns,
    'warnings': warnings,
  };
  // Final safety net for the server cap.
  while (jsonEncode(payload).length > 4000 &&
      (payload['warnings'] as List).isNotEmpty) {
    (payload['warnings'] as List).removeLast();
  }
  return payload;
}
