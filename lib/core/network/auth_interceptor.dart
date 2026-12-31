import 'dart:async';

import 'package:commonplant_frontend/core/network/api_exception.dart';
import 'package:commonplant_frontend/core/network/auth_token_store.dart';
import 'package:dio/dio.dart';

const String skipAccessTokenExtraKey = 'commonplant.skipAccessToken';

class AuthInterceptor extends Interceptor {
  AuthInterceptor(
    this._tokenStore, {
    required this.isCurrentSession,
    required this.attachAccessToken,
    this.onSessionExpired,
  });

  final AuthTokenStore _tokenStore;
  final bool Function() isCurrentSession;
  final bool attachAccessToken;
  final Future<void> Function()? onSessionExpired;
  bool _expirationNotified = false;
  Future<String?>? _pendingRead;

  // 인터셉터는 세션별로 생성된다. 읽기가 끝나면 토큰을 보관하지 않는다.
  Future<String?> _readAccessToken() {
    return _pendingRead ??= _tokenStore.readAccessToken().whenComplete(() {
      _pendingRead = null;
    });
  }

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!isCurrentSession()) {
      handler.reject(_sessionChanged(options));
      return;
    }

    try {
      final skipAccessToken = options.extra[skipAccessTokenExtraKey] == true;
      if (skipAccessToken) {
        options.headers.removeWhere(
          (key, value) => key.toLowerCase() == 'authorization',
        );
      }
      final accessToken = attachAccessToken && !skipAccessToken
          ? await _readAccessToken()
          : null;
      if (!isCurrentSession()) {
        handler.reject(_sessionChanged(options));
        return;
      }
      if (accessToken != null && accessToken.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $accessToken';
      }
      handler.next(options);
    } catch (error) {
      handler.reject(
        isCurrentSession()
            ? DioException(requestOptions: options, error: error)
            : _sessionChanged(options),
      );
    }
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (!isCurrentSession()) {
      handler.reject(_sessionChanged(response.requestOptions));
      return;
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (!isCurrentSession()) {
      handler.next(_sessionChanged(err.requestOptions));
      return;
    }

    if (attachAccessToken &&
        err.requestOptions.extra[skipAccessTokenExtraKey] != true &&
        !_expirationNotified &&
        onSessionExpired != null &&
        err.response?.statusCode == 401 &&
        ApiException.fromDio(err).requiresReauthentication) {
      _expirationNotified = true;
      // 정리 실패는 세션 상태에 반영하고 네트워크 요청에는 원래의 401을 전달한다.
      unawaited(onSessionExpired!());
    }

    handler.next(err);
  }
}

DioException _sessionChanged(RequestOptions options) => DioException(
  requestOptions: options,
  type: DioExceptionType.cancel,
  message: '사용자 세션이 변경되어 요청을 취소했습니다.',
);
