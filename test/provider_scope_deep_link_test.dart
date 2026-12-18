import 'package:api_scout/app/blocs/auth/auth_cubit.dart';
import 'package:api_scout/app/blocs/auth/auth_state.dart';
import 'package:api_scout/app/modules/views/auth/widgets/onboarding_scaffold.dart';
import 'package:api_scout/config/routes.dart';
import 'package:api_scout/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('deep-link redirect resolves AuthCubit from root scope',
      (tester) async {
    final auth = _FakeAuthCubit();
    addTearDown(auth.close);

    // Same ordering as main.dart: providers sit above MaterialApp.router.
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [BlocProvider<AuthCubit>.value(value: auth)],
        child: MaterialApp.router(
          routerConfig: AppRouter.router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Cold deep link and a later route change both run the redirect under
    // the same provider scope without ProviderNotFoundException.
    AppRouter.router.go('/apis/resend?source=test');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(OnboardingScaffold), findsOneWidget);
  });
}

class _FakeAuthCubit extends Cubit<AuthState> implements AuthCubit {
  _FakeAuthCubit() : super(const Unauthenticated());

  @override
  bool get hasActiveSession => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
