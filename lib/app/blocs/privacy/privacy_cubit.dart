import 'package:dio/dio.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:api_scout/app/services/auth/dio_client.dart';
import 'package:api_scout/app/services/connectivity/connectivity_service.dart';
import 'package:api_scout/app/services/local_db/hive/privacy_cache_db.dart';
import 'package:api_scout/app/utils/snackbar_helper.dart';
import 'package:api_scout/app/utils/dio_connectivity_ext.dart';
import 'package:api_scout/config/env.dart';
import 'package:api_scout/l10n/app_localizations.dart';

part 'privacy_state.dart';

class PrivacyCubit extends Cubit<PrivacyState> {
  PrivacyCubit() : super(const PrivacyState()) {
    ConnectivityService.instance.isOnline.addListener(_onOnlineChanged);
  }

  Future<void> loadPrivacyContent({bool forceRefresh = false, AppLocalizations? l10n}) async {
    if (!forceRefresh) {
      final cached = PrivacyCacheDB.instance.content;
      if (cached != null && cached.isNotEmpty) {
        emit(state.copyWith(isLoading: false, content: cached));
      }
    }

    if (state.content.isEmpty) {
      emit(state.copyWith(isLoading: true, errorMessage: ''));
    }

    await _fetchRemoteContent(l10n: l10n);
  }

  Future<void> _fetchRemoteContent({AppLocalizations? l10n}) async {
    try {
      final response = await DioClient().unauthDio.get(
            Env.privacyMdUrl,
            options: Options(
              responseType: ResponseType.plain,
              headers: {
                'User-Agent': Env.metadataUserAgent,
              },
            ),
          );
      final content = response.data?.toString().trim() ?? '';
      if (content.isNotEmpty) {
        await PrivacyCacheDB.instance.saveContent(content);
        if (!isClosed) {
          emit(state.copyWith(
            isLoading: false,
            content: content,
            errorMessage: '',
          ));
        }
        return;
      }
      if (state.content.isEmpty && !isClosed) {
        await _loadBundledFallback(l10n: l10n);
      }
    } on DioException catch (e) {
      if (state.content.isEmpty && !isClosed) {
        await _loadBundledFallback(l10n: l10n, error: e);
      }
    } catch (_) {
      if (state.content.isEmpty && !isClosed) {
        await _loadBundledFallback(l10n: l10n);
      }
    }
  }

  Future<void> _loadBundledFallback({DioException? error, AppLocalizations? l10n}) async {
    try {
      final content =
          await rootBundle.loadString('assets/md_content/privacy.md');
      if (isClosed) return;
      if (content.trim().isNotEmpty) {
        await PrivacyCacheDB.instance.saveContent(content);
        emit(state.copyWith(
          isLoading: false,
          content: content,
          errorMessage: '',
        ));
        return;
      }
      emit(state.copyWith(
        isLoading: false,
        errorMessage: l10n?.privacyFailedToLoadContent ??
            'Failed to load privacy content',
      ));
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(
        isLoading: false,
        errorMessage: error != null && error.isConnectivityError
            ? (l10n?.privacyNoInternetConnection ?? 'No internet connection')
            : (l10n?.privacyFailedToLoadContent ?? 'Failed to load privacy content'),
      ));
    }
  }

  void _onOnlineChanged() {
    if (ConnectivityService.instance.isOnline.value) {
      loadPrivacyContent(forceRefresh: true);
    }
  }

  Future<void> navigateToPrivacyPage({AppLocalizations? l10n}) async {
    try {
      final uri = Uri.parse(Env.privacyPolicyUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else if (!isClosed) {
        emit(state.copyWith(shouldNavigateToPage: true));
      }
    } catch (e) {
      if (isClosed) return;
      AppSnackBarHelper.show(
        title: l10n?.stateError ?? 'Error',
        message: l10n?.snackbarUnableToOpenPrivacy ?? 'Unable to open privacy policy',
        isError: true,
      );
      emit(state.copyWith(shouldNavigateToPage: true));
    }
  }

  void resetNavigationFlag() {
    emit(state.copyWith(shouldNavigateToPage: false));
  }

  @override
  Future<void> close() {
    ConnectivityService.instance.isOnline.removeListener(_onOnlineChanged);
    return super.close();
  }
}
