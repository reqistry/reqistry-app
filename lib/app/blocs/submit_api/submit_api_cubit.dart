import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:api_scout/app/blocs/submit_api/submit_api_state.dart';
import 'package:api_scout/app/services/fetch_api/remote_service.dart';
import 'package:api_scout/app/utils/snackbar_helper.dart';
import 'package:api_scout/l10n/app_localizations.dart';

typedef SubmitApiRunner = Future<void> Function({
  required String name,
  required String link,
  required AppLocalizations l10n,
});

class SubmitApiCubit extends Cubit<SubmitApiState> {
  SubmitApiCubit({SubmitApiRunner? submit})
      : _submit = submit ?? RemoteService.submitApi,
        super(const SubmitApiState());

  final SubmitApiRunner _submit;

  Future<void> submit({
    required String name,
    required String link,
    required AppLocalizations l10n,
  }) async {
    if (state.isSubmitting) return;
    emit(state.copyWith(isSubmitting: true));

    try {
      await _submit(name: name, link: link, l10n: l10n);
      if (isClosed) return;
      emit(state.copyWith(isSubmitting: false, submitted: true));
      AppSnackBarHelper.show(
        title: l10n.snackbarSubmissionReceivedTitle,
        message: l10n.snackbarSubmissionReceivedMessage,
      );
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(isSubmitting: false));
      AppSnackBarHelper.show(
        title: l10n.snackbarSubmissionFailedTitle,
        message: l10n.snackbarSubmissionFailedMessage,
        isError: true,
      );
    }
  }
}
