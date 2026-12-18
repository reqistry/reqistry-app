import 'dart:async';
import 'dart:io';

import 'package:api_scout/app/blocs/app_settings/app_settings_cubit.dart';
import 'package:api_scout/app/blocs/submit_api/submit_api_cubit.dart';
import 'package:api_scout/app/services/local_db/hive/constants/boxes.dart';
import 'package:api_scout/l10n/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory hiveDirectory;

  setUpAll(() async {
    hiveDirectory = await Directory.systemTemp.createTemp('reqistry-route-test');
    Hive.init(hiveDirectory.path);
    await Hive.openBox(BoxesConstants.locals);
  });

  tearDownAll(() async {
    await Hive.close();
    await hiveDirectory.delete(recursive: true);
  });

  final l10n = AppLocalizationsEn();

  group('SubmitApiCubit async completion after route close', () {
    test('late success does not emit after close', () async {
      final release = Completer<void>();
      final cubit = SubmitApiCubit(
        submit: ({required name, required link, required l10n}) =>
            release.future,
      );
      final submit = cubit.submit(
        name: 'Example',
        link: 'https://example.com',
        l10n: l10n,
      );
      expect(cubit.state.isSubmitting, isTrue);

      await cubit.close();
      release.complete();
      await expectLater(submit, completes);

      expect(cubit.isClosed, isTrue);
      expect(cubit.state.submitted, isFalse);
    });

    test('late failure does not emit after close', () async {
      final release = Completer<void>();
      final cubit = SubmitApiCubit(
        submit: ({required name, required link, required l10n}) =>
            release.future,
      );
      final submit = cubit.submit(
        name: 'Example',
        link: 'https://example.com',
        l10n: l10n,
      );

      await cubit.close();
      release.completeError(StateError('offline'));
      await expectLater(submit, completes);

      expect(cubit.isClosed, isTrue);
      expect(cubit.state.isSubmitting, isTrue);
    });

    test('success while mounted marks the submission complete', () async {
      final cubit = SubmitApiCubit(
        submit: ({required name, required link, required l10n}) async {},
      );
      addTearDown(cubit.close);

      await cubit.submit(
        name: 'Example',
        link: 'https://example.com',
        l10n: l10n,
      );

      expect(cubit.state.isSubmitting, isFalse);
      expect(cubit.state.submitted, isTrue);
    });
  });

  test('AppSettingsCubit ignores a late persist after route close', () async {
    final cubit = AppSettingsCubit();
    final initial = cubit.state.initialTabIndex;

    await cubit.close();
    await expectLater(cubit.setInitialTab(1, l10n: l10n), completes);

    expect(cubit.isClosed, isTrue);
    expect(cubit.state.initialTabIndex, initial);
  });
}
