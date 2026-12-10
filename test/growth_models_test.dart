import 'dart:convert';

import 'package:api_scout/app/data/models/api_detail.dart';
import 'package:api_scout/app/data/models/category_apis.dart';
import 'package:api_scout/app/data/models/feature_models.dart';
import 'package:api_scout/app/data/models/passport_payload.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AgentUsage.fromJson', () {
    test('parses totals and keys, honours unlimited', () {
      final u = AgentUsage.fromJson({
        'data': {
          'activeKeys': 2,
          'totalKeys': 3,
          'usedToday': 7,
          'quotaTotal': null,
          'unlimited': true,
          'lastUsedAt': '2026-12-10T10:00:00.000Z',
          'day': '2026-12-10',
          'keys': [
            {'id': 'k1', 'name': 'prod', 'prefix': 'req_abc', 'usedToday': 7, 'dailyQuota': null, 'isActive': true},
          ],
        }
      });
      expect(u.activeKeys, 2);
      expect(u.usedToday, 7);
      expect(u.quotaTotal, isNull);
      expect(u.unlimited, isTrue);
      expect(u.keys.single.name, 'prod');
      expect(u.keys.single.dailyQuota, isNull);
    });

    test('finite quota sum', () {
      final u = AgentUsage.fromJson({
        'data': {'activeKeys': 1, 'usedToday': 3, 'quotaTotal': 100, 'unlimited': false, 'keys': []}
      });
      expect(u.quotaTotal, 100);
      expect(u.unlimited, isFalse);
    });

    test('garbage tolerant', () {
      final u = AgentUsage.fromJson({'data': 'x'});
      expect(u.activeKeys, 0);
      expect(u.keys, isEmpty);
    });
  });

  group('CatalogStats.fromJson', () {
    test('parses counts', () {
      final s = CatalogStats.fromJson({
        'data': {'publishedApis': 4249, 'aliveApis': 3090, 'deadApis': 163, 'unknownApis': 996, 'categories': 86}
      });
      expect(s.publishedApis, 4249);
      expect(s.aliveApis, 3090);
      expect(s.categories, 86);
    });
  });

  group('UserAlert.fromJson', () {
    test('parses reason + api slug', () {
      final a = UserAlert.fromJson({
        'id': 'e1',
        'eventType': 'health_changed',
        'title': 'Open-Meteo recovered',
        'createdAt': '2026-12-10T09:00:00.000Z',
        'reason': 'saved',
        'api': {'id': 'a1', 'slug': 'open-meteo-api', 'name': 'Open-Meteo'},
      });
      expect(a.reason, 'saved');
      expect(a.apiSlug, 'open-meteo-api');
      expect(a.title, 'Open-Meteo recovered');
    });

    test('unknown reason defaults to watch', () {
      final a = UserAlert.fromJson({'id': 'e2', 'title': 't', 'createdAt': '2026-12-10T09:00:00.000Z', 'reason': 'bogus'});
      expect(a.reason, 'watch');
    });
  });

  group('buildPassportPayload', () {
    ApiDetail detail() {
      final base = ApiDetail.fromApi(ApiItem(
        id: '11111111-1111-4111-8111-111111111111',
        slug: 'open-meteo-api',
        name: 'Open-Meteo',
        description: 'Weather',
        auth: '',
        https: 'Unknown',
        cors: 'Unknown',
        link: 'https://example.com',
        category: 'Weather',
        apiType: 'REST',
        pricing: 'Unknown',
        rateLimit: 'Unknown',
        documentation: '',
        isAlive: true,
        responseTime: 120,
        lastChecked: '2026-12-10T00:00:00.000Z',
      ));
      return base.copyWith(
        health: ApiHealthSummary(
            status: ApiHealthStatus.operational,
            checkedAt: DateTime.utc(2026, 12, 10),
            responseTimeMs: 120,
            uptime30d: 99.5),
        trustScore: const ApiTrustScore(score: 80, grade: 'B'),
        warnings: [ApiWarning('x' * 5000)],
      );
    }

    test('whitelist keys + bounded size', () {
      final p = buildPassportPayload(detail(), now: DateTime.utc(2026, 12, 10, 12));
      expect(p['format'], 'reqistry-decision/v1');
      expect(p['apiId'], '11111111-1111-4111-8111-111111111111');
      expect(p['slug'], 'open-meteo-api');
      expect((p['health'] as Map)['status'], 'operational');
      expect((p['confidence'] as Map)['score'], 80);
      expect(jsonEncode(p).length, lessThanOrEqualTo(4000));
    });

    test('unknowns listed when no probe or trust', () {
      final base = ApiDetail.fromApi(ApiItem(
        id: '11111111-1111-4111-8111-111111111111',
        slug: 'x',
        name: 'X',
        description: 'd',
        auth: '',
        https: 'Unknown',
        cors: 'Unknown',
        link: '',
        category: 'Dev',
        apiType: 'REST',
        pricing: 'Unknown',
        rateLimit: 'Unknown',
        documentation: '',
        isAlive: false,
        responseTime: 0,
        lastChecked: '',
      ));
      final d = base.copyWith(
          health: const ApiHealthSummary(status: ApiHealthStatus.unknown));
      final p = buildPassportPayload(d, now: DateTime.utc(2026, 12, 10));
      final unknowns = (p['unknownFactors'] as List).join(' ');
      expect(unknowns, contains('No probe observation'));
      expect(unknowns, contains('No trust score'));
    });
  });
}
