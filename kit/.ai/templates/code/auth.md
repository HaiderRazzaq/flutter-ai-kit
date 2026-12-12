# Authentication Module Skeletons — use when Auth is ENABLED (R16)

Reference implementation for token storage (lutter_secure_storage), session state, same-origin bearer interceptor with generation-safe 401 sign-out, router redirect hook, and the laravel-kit Sanctum auth repository.

- Package required (standards/packages.md): lutter_secure_storage.
- Wire into lib/app/module_overrides.dart by returning [...authOverrides()] from moduleOverrides().
- Replace my_app with the project's package name in pubspec.yaml.
- Login/register/2FA screens are built per project via /plan-feature.

---
## Secure token store — `lib/core/auth/token_store.dart`

```dart
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'token_store.g.dart';

/// Where the signed-in user's API token is kept between app starts.
///
/// Implementations never log or print the token.
abstract interface class TokenStore {
  /// The stored token, or `null` when signed out.
  Future<String?> read();

  Future<void> write(String token);

  /// Removes the token. Safe to call when nothing is stored.
  Future<void> clear();
}

/// Keeps the token in the platform keychain / keystore.
final class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const key = 'ai_kit.auth.token';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: key);

  @override
  Future<void> write(String token) => _storage.write(key: key, value: token);

  @override
  Future<void> clear() => _storage.delete(key: key);
}

/// Keeps the token in memory only. For tests and previews.
final class InMemoryTokenStore implements TokenStore {
  InMemoryTokenStore([this._token]);

  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}

@Riverpod(keepAlive: true)
TokenStore tokenStore(Ref ref) => SecureTokenStore();
```

## Session notifier — `lib/core/auth/session.dart`

```dart
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:my_app/core/auth/token_store.dart';

part 'session.g.dart';

/// Whether the app has a signed-in user. The token is never part of
/// `toString`.
sealed class SessionState {
  const SessionState();
}

final class Authenticated extends SessionState {
  const Authenticated(this.token);

  final String token;
}

final class Unauthenticated extends SessionState {
  const Unauthenticated();
}

/// The current session, loaded from the [TokenStore] at start-up.
///
/// - While the stored token is being read the state is `AsyncLoading`; a
///   store that fails to read starts signed out (and is cleared, best effort)
///   rather than staying in an error state.
/// - [signIn], [signOut] and [signOutIf] run one at a time, in call order, so
///   a sign-out for an old token can never undo a newer sign-in.
/// - Signing out always ends `Unauthenticated`, even when the store fails to
///   clear.
///
/// The router is told to re-run its redirects on every change by
/// `authOverrides()` (which listens to this provider), not here, so the
/// session stays free of routing.
@Riverpod(keepAlive: true)
class Session extends _$Session {
  Future<void> _last = Future<void>.value();

  @override
  Future<SessionState> build() async {
    final store = ref.watch(tokenStoreProvider);
    try {
      final token = await store.read();
      return token == null || token.isEmpty
          ? const Unauthenticated()
          : Authenticated(token);
    } on Object {
      await _clearQuietly(store);
      return const Unauthenticated();
    }
  }

  /// Stores [token] and marks the session signed in.
  Future<void> signIn(String token) => _serialized(() async {
    await ref.read(tokenStoreProvider).write(token);
    state = AsyncData(Authenticated(token));
  });

  /// Marks the session signed out and clears the stored token. Idempotent.
  Future<void> signOut() => _serialized(_signOutNow);

  /// Signs out only while [token] is still the signed-in token. Used when the
  /// server rejects a token, so a late rejection of an old token is ignored.
  Future<void> signOutIf(String token) => _serialized(() async {
    final current = state.value;
    if (current is Authenticated && current.token == token) {
      await _signOutNow();
    }
  });

  Future<void> _signOutNow() async {
    state = const AsyncData(Unauthenticated());
    await _clearQuietly(ref.read(tokenStoreProvider));
  }

  /// Runs [op] after the initial load and every earlier mutation.
  Future<void> _serialized(Future<void> Function() op) {
    final result = _last.then((_) async {
      await _loaded();
      await op();
    });
    _last = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<void> _loaded() async {
    try {
      await future;
    } on Object {
      // A failed load is replaced by the state set next.
    }
  }

  static Future<void> _clearQuietly(TokenStore store) async {
    try {
      await store.clear();
    } on Object {
      // Best effort: the session is signed out either way, and a token left
      // behind is rejected by the server and cleared on the next 401.
    }
  }
}
```

## Device name helper — `lib/core/auth/device_name.dart`

```dart
import 'dart:io';

import 'package:flutter/foundation.dart';

/// The `device_name` sent with token requests: the platform only (`android`,
/// `ios`, `windows`, `macos`, `linux`, `web`). Never a model, owner or other
/// personal data.
String deviceName() => kIsWeb ? 'web' : Platform.operatingSystem;
```

## Bearer & 401 interceptor — `lib/core/auth/auth_interceptor.dart`

```dart
import 'package:dio/dio.dart';

/// Adds `Authorization: Bearer <token>` to requests for the Dio's own base
/// url, and reports a 401 through `onUnauthorized` at most once per
/// signed-in token.
///
/// - The token is sent only when the request's scheme, host and port match
///   `baseUrl`; an absolute url to any other origin (or a Dio without a base
///   url) never gets it.
/// - Each distinct token read gets a generation number; a request remembers
///   only that number (never the token) in its `extra`.
/// - A 401 is reported only for the current generation, once, and only while
///   that token is still the one [readToken] returns. `onUnauthorized`
///   receives the token so the session can sign out only if it is still
///   current. Concurrent 401s, or a late 401 for a replaced token, report
///   once or not at all.
/// - The 401 itself is passed on unchanged; the API client turns it into an
///   `UnauthorizedFailure`. The app's Dio accepts every status, so a 401
///   arrives in [onResponse]; [onError] handles it too for a Dio that rejects
///   non-2xx statuses.
final class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({required this._readToken, required this._onUnauthorized});

  static const _generationKey = 'ai_kit.auth.generation';

  final Future<String?> Function() _readToken;
  final Future<void> Function(String token) _onUnauthorized;

  String? _token;
  int _generation = 0;
  int? _reported;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _readToken();
    if (token == null || token.isEmpty) {
      _token = null;
    } else if (_sameOrigin(options)) {
      if (token != _token) {
        _token = token;
        _generation++;
      }
      options.headers['Authorization'] = 'Bearer $token';
      options.extra[_generationKey] = _generation;
    }
    handler.next(options);
  }

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    if (response.statusCode == 401) await _report(response.requestOptions);
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode == 401) await _report(err.requestOptions);
    handler.next(err);
  }

  Future<void> _report(RequestOptions options) async {
    final sent = options.extra[_generationKey];
    if (sent is! int || sent != _generation || sent == _reported) return;
    final token = _token;
    if (token == null) return;
    try {
      if (await _readToken() != token || sent != _generation) return;
      if (sent == _reported) return;
      _reported = sent;
      await _onUnauthorized(token);
      final after = await _readToken();
      if ((after == null || after.isEmpty) && _token == token) {
        _token = null;
      }
    } on Object {
      // Signing out must never hide the 401 from the caller.
    }
  }

  static bool _sameOrigin(RequestOptions options) {
    if (options.baseUrl.isEmpty) return false;
    final base = Uri.tryParse(options.baseUrl);
    final target = options.uri;
    return base != null &&
        base.hasScheme &&
        base.host.isNotEmpty &&
        target.scheme == base.scheme &&
        target.host == base.host &&
        target.port == base.port;
  }
}
```

## Safe route redirect — `lib/core/auth/auth_redirect.dart`

```dart
import 'package:my_app/core/auth/session.dart';

/// Where the router should send a user, or `null` to stay.
///
/// - Signed out on a private path: `loginPath?from=<location>`.
/// - Signed in on a public path: back to `from` when it is a safe in-app
///   private path (see [_safeFrom]), otherwise `/`.
/// - [session] is `null` while the session is still loading: never redirects,
///   so the app does not flash the login page before the token is read.
///
/// [loginPath] is always public, listed or not.
String? authRedirect({
  required SessionState? session,
  required String location,
  String loginPath = '/login',
  Set<String> publicPaths = const {
    '/login',
    '/register',
    '/forgot-password',
    '/two-factor',
  },
}) {
  if (session == null) return null;
  final uri = Uri.parse(location);
  bool isPublic(String path) => path == loginPath || publicPaths.contains(path);
  return switch (session) {
    Authenticated() =>
      isPublic(uri.path)
          ? _safeFrom(uri.queryParameters['from'], isPublic) ?? '/'
          : null,
    Unauthenticated() =>
      isPublic(uri.path)
          ? null
          : Uri(
              path: loginPath,
              queryParameters: {'from': location},
            ).toString(),
  };
}

/// [from] when it is an in-app path: starts with a single `/`, has no scheme,
/// host or backslash, and is not itself public. Otherwise `null`, so a crafted
/// link can never send a signed-in user off the app.
String? _safeFrom(String? from, bool Function(String path) isPublic) {
  if (from == null ||
      !from.startsWith('/') ||
      from.startsWith('//') ||
      from.contains(r'\')) {
    return null;
  }
  final uri = Uri.tryParse(from);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  return isPublic(uri.path) ? null : from;
}
```

## Laravel Sanctum auth repository — `lib/core/auth/laravel_auth_repository.dart`

```dart
import 'package:my_app/core/api/api_client.dart';
import 'package:my_app/core/api/api_failure.dart';

/// The result of a password login.
sealed class LoginResult {
  const LoginResult();
}

final class LoggedIn extends LoginResult {
  const LoggedIn({required this.token, required this.user});

  final String token;
  final Map<String, Object?> user;
}

/// The account has two-factor auth; finish with
/// [LaravelAuthRepository.twoFactor] and this [challenge].
final class TwoFactorRequired extends LoginResult {
  const TwoFactorRequired(this.challenge);

  final String challenge;
}

/// The Laravel React AI Kit's Sanctum mobile-auth endpoints (`v1/auth/*`).
///
/// Throws [ApiFailure] like every API call; wrong credentials return a
/// [ValidationFailure] on [usernameField] (defaults to `'email'`, matching
/// `Fortify::username()` in `config/fortify.php`). It does not touch the
/// session: the caller signs in with the returned token.
final class LaravelAuthRepository {
  LaravelAuthRepository(
    this._client, {
    required this._deviceName,
    this.usernameField = 'email',
    this.emailField = 'email',
  });

  final ApiClient _client;
  final String _deviceName;

  /// Matches `Fortify::username()` (`config/fortify.php`, default `'email'`).
  final String usernameField;

  /// Matches `Fortify::email()` (`config/fortify.php`, default `'email'`).
  final String emailField;

  Future<LoginResult> login({
    required String identifier,
    required String password,
  }) => _client.post(
    'v1/auth/login',
    body: {
      usernameField: identifier,
      'password': password,
      'device_name': _deviceName,
    },
    decode: _loginResult,
  );

  Future<LoggedIn> twoFactor({
    required String challenge,
    String? code,
    String? recoveryCode,
  }) => _client.post(
    'v1/auth/two-factor',
    body: {
      'challenge': challenge,
      'code': ?code,
      'recovery_code': ?recoveryCode,
      'device_name': _deviceName,
    },
    decode: _loggedIn,
  );

  Future<LoggedIn> register(Map<String, Object?> fields) => _client.post(
    'v1/auth/register',
    body: {...fields, 'device_name': _deviceName},
    decode: _loggedIn,
  );

  Future<void> forgotPassword({required String email}) => _client.post(
    'v1/auth/forgot-password',
    body: {emailField: email},
    decode: _ignore,
  );

  Future<void> resendVerification() =>
      _client.post('v1/auth/email/verification-notification', decode: _ignore);

  Future<Map<String, Object?>> currentUser() =>
      _client.get('v1/auth/user', decode: _user);

  /// Revokes this device's token on the server. Sign out locally as well.
  Future<void> logout() => _client.post('v1/auth/logout', decode: _ignore);

  static LoginResult _loginResult(Object? data) {
    if (data is Map<String, Object?> && data['two_factor'] == true) {
      final challenge = data['challenge'];
      if (challenge is String && challenge.isNotEmpty) {
        return TwoFactorRequired(challenge);
      }
    }
    return _loggedIn(data);
  }

  static LoggedIn _loggedIn(Object? data) {
    if (data is Map<String, Object?>) {
      final token = data['token'];
      final user = data['user'];
      if (token is String && token.isNotEmpty && user is Map<String, Object?>) {
        return LoggedIn(token: token, user: user);
      }
    }
    throw const UnknownFailure(message: 'Unexpected auth response');
  }

  static Map<String, Object?> _user(Object? data) {
    if (data is Map<String, Object?>) return data;
    throw const UnknownFailure(message: 'Unexpected user response');
  }

  static void _ignore(Object? _) {}
}
```

## Auth repository provider — `lib/core/auth/auth_repository_provider.dart`

```dart
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:my_app/core/api/api_providers.dart';
import 'package:my_app/core/auth/device_name.dart';
import 'package:my_app/core/auth/laravel_auth_repository.dart';

part 'auth_repository_provider.g.dart';

/// The auth endpoints on the main API client, sending this platform's
/// [deviceName].
@Riverpod(keepAlive: true)
LaravelAuthRepository laravelAuthRepository(Ref ref) => LaravelAuthRepository(
  ref.watch(mainApiClientProvider),
  deviceName: deviceName(),
);
```

## Module overrides — `lib/core/auth/auth_overrides.dart`

```dart
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:my_app/app/router.dart';
import 'package:my_app/core/api/api_providers.dart';
import 'package:my_app/core/auth/auth_interceptor.dart';
import 'package:my_app/core/auth/auth_redirect.dart';
import 'package:my_app/core/auth/session.dart';

/// Wires the auth module into the core; spread into `moduleOverrides()` in `lib/app/module_overrides.dart`.
///
/// This module owns `routerRedirectsProvider`: it replaces the base list with
/// the auth hook and listens to the session to refresh the router. Another
/// module that needs a redirect must be composed here, not override it again.
///
/// - The main Dio gets [AuthInterceptor] after the base interceptors; a 401
///   signs the session out if the rejected token is still the current one.
/// - The router gets the [authRedirect] hook, and re-runs its redirects
///   whenever the session changes (initial load, sign-in, sign-out). This is
///   the one place that calls `routerRefreshProvider`.
List<Override> authOverrides() => [
  mainInterceptorsProvider.overrideWith(
    (ref) => [
      ...baseInterceptors(ref),
      AuthInterceptor(
        readToken: () async => switch (await ref.read(sessionProvider.future)) {
          Authenticated(:final token) => token,
          Unauthenticated() => null,
        },
        onUnauthorized: (token) =>
            ref.read(sessionProvider.notifier).signOutIf(token),
      ),
    ],
  ),
  routerRedirectsProvider.overrideWith(_authRedirects),
];

List<RedirectHook> _authRedirects(Ref ref) {
  ref.listen(
    sessionProvider,
    (_, _) => ref.read(routerRefreshProvider).refresh(),
  );
  return [_authHook];
}

String? _authHook(Ref ref, GoRouterState state) => authRedirect(
  session: ref.read(sessionProvider).value,
  location: state.uri.toString(),
);
```

## Interceptor behavior tests — `test/core/auth/auth_interceptor_test.dart`

```dart
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app/router.dart';
import 'package:my_app/core/api/api_client.dart';
import 'package:my_app/core/api/api_failure.dart';
import 'package:my_app/core/api/api_providers.dart';
import 'package:my_app/core/api/envelope_adapter.dart';
import 'package:my_app/core/api/envelope_spec.dart';
import 'package:my_app/core/auth/auth_interceptor.dart';
import 'package:my_app/core/auth/auth_overrides.dart';
import 'package:my_app/core/auth/session.dart';
import 'package:my_app/core/auth/token_store.dart';
import 'package:my_app/core/config/app_config.dart';
import 'package:my_app/core/network/dio_factory.dart';

/// Answers every request with [status]; [gate] (when set) holds all answers
/// back until it completes, so requests are in flight together.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter({this.status = 200, this.gate});

  final int status;
  final Future<void>? gate;
  final List<RequestOptions> captured = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    captured.add(options);
    await gate;
    return ResponseBody.fromString(
      jsonEncode({
        'status': status < 300,
        'code': status,
        'msg': status == 401 ? 'Unauthenticated.' : 'ok',
        'data': null,
      }),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _DynamicFakeAdapter implements HttpClientAdapter {
  _DynamicFakeAdapter(this._status);

  final int Function() _status;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => _FakeAdapter(
    status: _status(),
  ).fetch(options, requestStream, cancelFuture);

  @override
  void close({bool force = false}) {}
}

Object? _identity(Object? d) => d;

ApiClient _client(_FakeAdapter fake, AuthInterceptor interceptor) {
  final dio = createDio(
    baseUrl: Uri.parse('https://site1.com/api'),
    interceptors: [interceptor],
  )..httpClientAdapter = fake;
  return ApiClient(
    dio: dio,
    adapter: const EnvelopeAdapter(EnvelopeSpec.laravelKit),
  );
}

void main() {
  group('AuthInterceptor', () {
    test('adds the bearer token', () async {
      final fake = _FakeAdapter();
      final client = _client(
        fake,
        AuthInterceptor(
          readToken: () async => 'abc',
          onUnauthorized: (_) async {},
        ),
      );
      await client.get<Object?>('x', decode: _identity);
      expect(fake.captured.single.headers['Authorization'], 'Bearer abc');
    });

    test('sends no Authorization header when signed out', () async {
      final fake = _FakeAdapter();
      final client = _client(
        fake,
        AuthInterceptor(
          readToken: () async => null,
          onUnauthorized: (_) async {},
        ),
      );
      await client.get<Object?>('x', decode: _identity);
      expect(
        fake.captured.single.headers.containsKey('Authorization'),
        isFalse,
      );
    });

    test('a 401 still reaches the caller as UnauthorizedFailure', () async {
      final client = _client(
        _FakeAdapter(status: 401),
        AuthInterceptor(
          readToken: () async => 'abc',
          onUnauthorized: (_) async {},
        ),
      );
      await expectLater(
        client.get<Object?>('x', decode: _identity),
        throwsA(isA<UnauthorizedFailure>()),
      );
    });

    test('three concurrent 401s call onUnauthorized exactly once', () async {
      final gate = Completer<void>();
      String? token = 'abc';
      var calls = 0;
      final client = _client(
        _FakeAdapter(status: 401, gate: gate.future),
        AuthInterceptor(
          readToken: () async => token,
          onUnauthorized: (_) async {
            calls++;
            token = null;
          },
        ),
      );
      final results = [
        for (var i = 0; i < 3; i++)
          expectLater(
            client.get<Object?>('x$i', decode: _identity),
            throwsA(isA<UnauthorizedFailure>()),
          ),
      ];
      gate.complete();
      await Future.wait(results);
      expect(calls, 1);
    });

    test('a 401 without a token does not call onUnauthorized', () async {
      var calls = 0;
      final client = _client(
        _FakeAdapter(status: 401),
        AuthInterceptor(
          readToken: () async => null,
          onUnauthorized: (_) async => calls++,
        ),
      );
      await expectLater(
        client.get<Object?>('x', decode: _identity),
        throwsA(isA<UnauthorizedFailure>()),
      );
      expect(calls, 0);
    });

    test('a 401 for a token that was already replaced is ignored', () async {
      var token = 'old';
      var calls = 0;
      final gate = Completer<void>();
      final fake = _FakeAdapter(status: 401, gate: gate.future);
      final client = _client(
        fake,
        AuthInterceptor(
          readToken: () async => token,
          onUnauthorized: (_) async => calls++,
        ),
      );
      final pending = expectLater(
        client.get<Object?>('x', decode: _identity),
        throwsA(isA<UnauthorizedFailure>()),
      );
      await pumpEventQueue();
      expect(fake.captured.single.headers['Authorization'], 'Bearer old');
      token = 'new';
      gate.complete();
      await pending;
      expect(calls, 0);
    });

    test('each signed-in token is reported once', () async {
      var token = 't1';
      var calls = 0;
      final client = _client(
        _FakeAdapter(status: 401),
        AuthInterceptor(
          readToken: () async => token,
          onUnauthorized: (_) async => calls++,
        ),
      );
      Future<void> call() => expectLater(
        client.get<Object?>('x', decode: _identity),
        throwsA(isA<UnauthorizedFailure>()),
      );
      await call();
      await call();
      expect(calls, 1);
      token = 't2';
      await call();
      expect(calls, 2);
    });

    test(
      'signing out and signing back in with the same token reports 401 again',
      () async {
        String? token = 'abc';
        var calls = 0;
        var status = 401;
        final dio = createDio(
          baseUrl: Uri.parse('https://site1.com/api'),
          interceptors: [
            AuthInterceptor(
              readToken: () async => token,
              onUnauthorized: (_) async {
                calls++;
                token = null;
              },
            ),
          ],
        );
        dio.httpClientAdapter = _DynamicFakeAdapter(() => status);
        final client = ApiClient(
          dio: dio,
          adapter: const EnvelopeAdapter(EnvelopeSpec.laravelKit),
        );

        // First sign-in with 'abc' -> 401 signs out.
        await expectLater(
          client.get<Object?>('x', decode: _identity),
          throwsA(isA<UnauthorizedFailure>()),
        );
        expect(calls, 1);
        expect(token, isNull);

        // Unauthenticated call while signed out (e.g. login), then re-sign-in
        // with the exact same 'abc' token, followed by another 401.
        status = 200;
        await client.get<Object?>('login', decode: _identity);
        token = 'abc';
        status = 401;
        await expectLater(
          client.get<Object?>('x', decode: _identity),
          throwsA(isA<UnauthorizedFailure>()),
        );
        expect(calls, 2);

        // Also works even without any unauthenticated request in between.
        token = 'abc';
        await expectLater(
          client.get<Object?>('x', decode: _identity),
          throwsA(isA<UnauthorizedFailure>()),
        );
        expect(calls, 3);
      },
    );

    test('a 401 delivered as a DioException is handled too', () async {
      var calls = 0;
      final dio = Dio(BaseOptions(baseUrl: 'https://site1.com/api/'))
        ..httpClientAdapter = _FakeAdapter(status: 401)
        ..interceptors.add(
          AuthInterceptor(
            readToken: () async => 'abc',
            onUnauthorized: (_) async => calls++,
          ),
        );
      await expectLater(
        dio.get<Object?>('x'),
        throwsA(
          isA<DioException>().having(
            (e) => e.response?.statusCode,
            'status',
            401,
          ),
        ),
      );
      expect(calls, 1);
    });

    test(
      'onUnauthorized receives the token the request was sent with',
      () async {
        final reported = <String>[];
        final client = _client(
          _FakeAdapter(status: 401),
          AuthInterceptor(
            readToken: () async => 'abc',
            onUnauthorized: (token) async => reported.add(token),
          ),
        );
        await expectLater(
          client.get<Object?>('x', decode: _identity),
          throwsA(isA<UnauthorizedFailure>()),
        );
        expect(reported, ['abc']);
      },
    );

    test('the token is never stored in the request extras', () async {
      final fake = _FakeAdapter(status: 401);
      final client = _client(
        fake,
        AuthInterceptor(
          readToken: () async => 'abc',
          onUnauthorized: (_) async {},
        ),
      );
      await expectLater(
        client.get<Object?>('x', decode: _identity),
        throwsA(isA<UnauthorizedFailure>()),
      );
      final extras = fake.captured.single.extra.values;
      expect(extras.any((v) => '$v'.contains('abc')), isFalse);
    });

    test('no token is sent to a host other than the base url', () async {
      final fake = _FakeAdapter();
      final client = _client(
        fake,
        AuthInterceptor(
          readToken: () async => 'abc',
          onUnauthorized: (_) async {},
        ),
      );
      await client.get<Object?>('https://other.com/x', decode: _identity);
      await client.get<Object?>('http://site1.com/api/x', decode: _identity);
      await client.get<Object?>(
        'https://site1.com:8443/api/x',
        decode: _identity,
      );
      expect(fake.captured.map((o) => o.uri.host), [
        'other.com',
        'site1.com',
        'site1.com',
      ]);
      for (final o in fake.captured) {
        expect(
          o.headers.containsKey('Authorization'),
          isFalse,
          reason: '${o.uri}',
        );
      }
    });

    test('a Dio without a base url never sends the token', () async {
      final fake = _FakeAdapter();
      final dio = Dio()
        ..httpClientAdapter = fake
        ..interceptors.add(
          AuthInterceptor(
            readToken: () async => 'abc',
            onUnauthorized: (_) async {},
          ),
        );
      await dio.get<Object?>('https://site1.com/api/x');
      expect(
        fake.captured.single.headers.containsKey('Authorization'),
        isFalse,
      );
    });
  });

  group('with authOverrides', () {
    test('concurrent 401s sign the session out once', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final gate = Completer<void>();
      final fake = _FakeAdapter(status: 401, gate: gate.future);
      final store = _CountingStore('abc');
      final container = ProviderContainer(
        overrides: [
          ...authOverrides(),
          appConfigProvider.overrideWithValue(
            AppConfig.fromValues(const {
              'FLAVOR': 'dev',
              'APP_SCHEME': 'https',
              'APP_DOMAIN': 'site1.com',
            }),
          ),
          tokenStoreProvider.overrideWithValue(store),
          mainDioProvider.overrideWith(
            (ref) => buildMainDio(ref)..httpClientAdapter = fake,
          ),
        ],
      );
      addTearDown(container.dispose);
      // Building the redirects starts the session listener that refreshes
      // the router, as the router itself would.
      container.read(routerRedirectsProvider);
      await container.read(sessionProvider.future);
      await pumpEventQueue();
      var refreshes = 0;
      container.read(routerRefreshProvider).addListener(() => refreshes++);
      final client = container.read(mainApiClientProvider);

      final results = [
        for (var i = 0; i < 3; i++)
          expectLater(
            client.get<Object?>('v1/x$i', decode: _identity),
            throwsA(isA<UnauthorizedFailure>()),
          ),
      ];
      gate.complete();
      await Future.wait(results);

      expect(
        fake.captured.map((o) => o.headers['Authorization']),
        everyElement('Bearer abc'),
      );
      expect(store.clears, 1);
      expect(await store.read(), isNull);
      expect(container.read(sessionProvider).value, isA<Unauthenticated>());
      expect(refreshes, 1);
    });

    test(
      'a late 401 for the old token never signs out a new sign-in',
      () async {
        TestWidgetsFlutterBinding.ensureInitialized();
        final responseGate = Completer<void>();
        final fake = _FakeAdapter(status: 401, gate: responseGate.future);
        final store = _GatedStore('old');
        final container = _container(fake, store);
        addTearDown(container.dispose);
        await container.read(sessionProvider.future);
        final client = container.read(mainApiClientProvider);

        final request = expectLater(
          client.get<Object?>('v1/x', decode: _identity),
          throwsA(isA<UnauthorizedFailure>()),
        );
        await pumpEventQueue();
        expect(fake.captured.single.headers['Authorization'], 'Bearer old');

        store.writeGate = Completer<void>();
        final signIn = container.read(sessionProvider.notifier).signIn('new');
        await pumpEventQueue();
        responseGate.complete(); // the 401 for 'old' lands mid sign-in
        await pumpEventQueue();
        store.writeGate!.complete();
        await Future.wait([request, signIn]);
        await pumpEventQueue();

        expect(
          container.read(sessionProvider).value,
          isA<Authenticated>().having((s) => s.token, 'token', 'new'),
        );
        expect(await store.read(), 'new');
      },
    );
  });
}

ProviderContainer _container(_FakeAdapter fake, TokenStore store) =>
    ProviderContainer(
      overrides: [
        ...authOverrides(),
        appConfigProvider.overrideWithValue(
          AppConfig.fromValues(const {
            'FLAVOR': 'dev',
            'APP_SCHEME': 'https',
            'APP_DOMAIN': 'site1.com',
          }),
        ),
        tokenStoreProvider.overrideWithValue(store),
        mainDioProvider.overrideWith(
          (ref) => buildMainDio(ref)..httpClientAdapter = fake,
        ),
      ],
    );

/// Runs its operations one at a time, like platform secure storage; a write
/// waits on [writeGate] when set.
class _GatedStore implements TokenStore {
  _GatedStore(this._token);

  String? _token;
  Completer<void>? writeGate;
  Future<void> _last = Future<void>.value();

  Future<T> _queue<T>(Future<T> Function() op) {
    final result = _last.then((_) => op());
    _last = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  Future<String?> read() => _queue(() async => _token);

  @override
  Future<void> write(String token) => _queue(() async {
    await writeGate?.future;
    _token = token;
  });

  @override
  Future<void> clear() => _queue(() async => _token = null);
}

class _CountingStore implements TokenStore {
  _CountingStore(String token) : _inner = InMemoryTokenStore(token);

  final InMemoryTokenStore _inner;
  int clears = 0;

  @override
  Future<String?> read() => _inner.read();

  @override
  Future<void> write(String token) => _inner.write(token);

  @override
  Future<void> clear() {
    clears++;
    return _inner.clear();
  }
}
```
