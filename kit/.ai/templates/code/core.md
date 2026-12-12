# Core Code Skeletons — Base Architecture (R2, R3, R8, R11, R12, R13, R17, R18, R27)

Reference implementation for the project's shared foundation (lib/app/**, lib/core/**, nalysis_options.yaml, l10n.yaml).
Used by /setup-project (prompts/08-setup-project.md) and /reconcile-kit (prompts/09-reconcile-kit.md).

- Replace my_app with the Dart 
ame: in pubspec.yaml, and adapt APIs if needed to the installed package versions in PROJECT.md §3 (R1).
- Ensure pubspec.yaml sets generate: true under lutter: before running lutter gen-l10n, and add *.dart text eol=lf, *.json text eol=lf, *.yaml text eol=lf, *.arb text eol=lf to .gitattributes.
- Mandatory base packages (standards/packages.md): lutter_riverpod, iverpod_annotation, go_router, dio, reezed_annotation, json_annotation, intl, lutter_localizations (SDK), and dev dependencies uild_runner, iverpod_generator, reezed, json_serializable, mocktail, yaml.

---
## Strict analyzer — `analysis_options.yaml`

```yaml
include: package:flutter_lints/flutter.yaml

analyzer:
  language:
    strict-casts: true
    strict-inference: true
    strict-raw-types: true
  exclude:
    - .ai/**
    - "**/*.g.dart"
    - "**/*.freezed.dart"
    - lib/core/l10n/generated/**
```

## Localization config — `l10n.yaml`

```yaml
arb-dir: lib/core/l10n/arb
template-arb-file: app_en.arb
output-dir: lib/core/l10n/generated
output-localization-file: app_localizations.dart
output-class: AppLocalizations
nullable-getter: false
```

## Entry point — `lib/main.dart`

```dart
import 'package:my_app/app/bootstrap.dart';

Future<void> main() => bootstrap();
```

## Bootstrap — `lib/app/bootstrap.dart`

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:my_app/app/app.dart';
import 'package:my_app/app/bootstrap_hooks.dart';
import 'package:my_app/app/module_overrides.dart';
import 'package:my_app/core/config/app_config.dart';

/// Wraps app start-up. [runApp] starts the app; the hook may run it inside a
/// guarded zone, after its own setup, and so on.
typedef BootstrapHook =
    Future<void> Function(Future<void> Function() runApp, AppConfig config);

Future<void> bootstrap({List<Override> overrides = const []}) async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment();

  Future<void> next() async {
    runApp(
      ProviderScope(
        overrides: [...moduleOverrides(), ...overrides],
        child: const App(),
      ),
    );
  }

  // bootstrapHooks[0] ends up outermost.
  var run = next;
  for (final hook in bootstrapHooks.reversed) {
    final inner = run;
    run = () => hook(inner, config);
  }
  await run();
}
```

## Module wiring — lib/app/module_overrides.dart & lib/app/bootstrap_hooks.dart

Spread enabled module overrides (uthOverrides() from 	emplates/code/auth.md, pinningOverrides() from 	emplates/code/security.md) and bootstrap hooks (sentryBootstrapHook from 	emplates/code/logging.md):

```dart
// lib/app/module_overrides.dart
import 'package:flutter_riverpod/misc.dart' show Override;

List<Override> moduleOverrides() => [];
```

```dart
// lib/app/bootstrap_hooks.dart
import 'package:my_app/app/bootstrap.dart';

const List<BootstrapHook> bootstrapHooks = [];
```
## App widget — `lib/app/app.dart`

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_app/app/router.dart';
import 'package:my_app/core/l10n/generated/app_localizations.dart';
import 'package:my_app/core/l10n/locale_controller.dart';

class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      routerConfig: ref.watch(routerProvider),
      locale: ref.watch(appLocaleProvider),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    );
  }
}
```

## Router — `lib/app/router.dart`

```dart
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:my_app/app/home_placeholder_screen.dart';

part 'router.g.dart';

/// Returns a location to redirect to, or `null` to let the route through.
typedef RedirectHook = String? Function(Ref ref, GoRouterState state);

/// Redirect hooks, tried in order; the first non-null result wins. Empty in
/// base; the auth module overrides it.
@Riverpod(keepAlive: true)
List<RedirectHook> routerRedirects(Ref ref) => const <RedirectHook>[];

/// App routes. Features append here by overriding this provider.
@Riverpod(keepAlive: true)
List<RouteBase> appRoutes(Ref ref) => [
  GoRoute(
    path: '/',
    builder: (context, state) => const HomePlaceholderScreen(),
  ),
];

/// Tells the router to re-run its redirects. A redirect hook that depends on
/// state (for example the signed-in user) calls [refresh] when it changes.
final class RouterRefresh extends ChangeNotifier {
  void refresh() => notifyListeners();
}

@Riverpod(keepAlive: true)
RouterRefresh routerRefresh(Ref ref) {
  final refresh = RouterRefresh();
  ref.onDispose(refresh.dispose);
  return refresh;
}

@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  final redirects = ref.watch(routerRedirectsProvider);
  final router = GoRouter(
    routes: ref.watch(appRoutesProvider),
    refreshListenable: ref.watch(routerRefreshProvider),
    redirect: (context, state) {
      for (final hook in redirects) {
        final location = hook(ref, state);
        if (location != null) return location;
      }
      return null;
    },
  );
  ref.onDispose(router.dispose);
  return router;
}
```

## Home placeholder — `lib/app/home_placeholder_screen.dart`

```dart
import 'package:flutter/material.dart';
import 'package:my_app/core/l10n/generated/app_localizations.dart';

/// Placeholder home screen. Features replace it as the `/` route.
class HomePlaceholderScreen extends StatelessWidget {
  const HomePlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final title = AppLocalizations.of(context).appTitle;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(child: Text(title)),
    );
  }
}
```

## Domain & environment config — `lib/core/config/app_config.dart` (R13)

```dart
import 'package:my_app/core/config/external_urls.dart';

enum AppEnv { dev, staging, prod }

/// The single place where the app domain lives. Every URL is derived from
/// [scheme] and [domain] through the URL patterns below.
final class AppConfig {
  const AppConfig({
    required this.env,
    required this.scheme,
    required this.domain,
    this.sentryDsn = '',
    this.certPins = const <String>{},
    this.externalUrls = const <String, String>{},
  });

  /// Reads the compile-time `--dart-define(-from-file)` values.
  factory AppConfig.fromEnvironment() => fromValues(<String, String>{
    ...externalUrlValues,
    'FLAVOR': const String.fromEnvironment('FLAVOR'),
    'APP_SCHEME': const String.fromEnvironment('APP_SCHEME'),
    'APP_DOMAIN': const String.fromEnvironment('APP_DOMAIN'),
    'SENTRY_DSN': const String.fromEnvironment('SENTRY_DSN'),
    'CERT_PINS': const String.fromEnvironment('CERT_PINS'),
  });

  /// Validates [values] and builds a config. Keys other than the reserved
  /// ones are treated as external URLs.
  static AppConfig fromValues(Map<String, String> values) {
    final flavor = (values['FLAVOR'] ?? '').trim().toLowerCase();
    final env = AppEnv.values.where((e) => e.name == flavor).firstOrNull;
    if (env == null) {
      throw ArgumentError.value(
        values['FLAVOR'],
        'FLAVOR',
        'must be one of ${AppEnv.values.map((e) => e.name).join(', ')}',
      );
    }

    final scheme = (values['APP_SCHEME'] ?? '').trim().toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      throw ArgumentError.value(
        values['APP_SCHEME'],
        'APP_SCHEME',
        'must be http or https',
      );
    }

    final domain = (values['APP_DOMAIN'] ?? '').trim().toLowerCase();
    if (domain.isEmpty) {
      throw ArgumentError.value(
        values['APP_DOMAIN'],
        'APP_DOMAIN',
        'must not be empty',
      );
    }
    if (!_isValidDomain(domain)) {
      throw ArgumentError.value(
        values['APP_DOMAIN'],
        'APP_DOMAIN',
        'must be a bare host such as example.com or localhost:8000, '
            'without scheme or path',
      );
    }

    final pins = (values['CERT_PINS'] ?? '')
        .split(',')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toSet();

    final externals = <String, String>{
      for (final e in values.entries)
        if (!_reservedKeys.contains(e.key)) e.key: e.value,
    };

    return AppConfig(
      env: env,
      scheme: scheme,
      domain: domain,
      sentryDsn: (values['SENTRY_DSN'] ?? '').trim(),
      certPins: pins,
      externalUrls: externals,
    );
  }

  static const websiteUrlPattern = '{scheme}://{domain}';
  static const apiUrlPattern = '{scheme}://{domain}/api';
  static const storageUrlPattern = '{scheme}://{domain}/storage';

  static const _reservedKeys = <String>{
    'FLAVOR',
    'APP_SCHEME',
    'APP_DOMAIN',
    'SENTRY_DSN',
    'CERT_PINS',
  };
  static final _labelPattern = RegExp(r'^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$');
  static final _portPattern = RegExp(r'^[1-9][0-9]{0,4}$');

  static bool _isValidDomain(String value) {
    if (value.isEmpty || value.contains('/')) return false;
    final colon = value.indexOf(':');
    final host = colon < 0 ? value : value.substring(0, colon);
    if (colon >= 0) {
      final portText = value.substring(colon + 1);
      if (!_portPattern.hasMatch(portText)) return false;
      final port = int.parse(portText);
      if (port < 1 || port > 65535) return false;
    }
    if (host.isEmpty || host.length > 253) return false;
    return host.split('.').every(_labelPattern.hasMatch);
  }

  final AppEnv env;
  final String scheme;
  final String domain;
  final String sentryDsn;
  final Set<String> certPins;
  final Map<String, String> externalUrls;

  Uri get websiteUrl => _fromPattern(websiteUrlPattern);
  Uri get apiBaseUrl => _fromPattern(apiUrlPattern);
  Uri get storageUrl => _fromPattern(storageUrlPattern);

  /// Absolute URLs are returned as is; relative paths join [storageUrl].
  Uri resolveStorage(String pathOrUrl) {
    final parsed = Uri.parse(pathOrUrl);
    if (parsed.hasScheme) return parsed;
    final relative = pathOrUrl.replaceFirst(RegExp(r'^/+'), '');
    return Uri.parse('$storageUrl/$relative');
  }

  Uri external(String key) {
    final value = externalUrls[key];
    if (value == null || value.isEmpty) {
      throw StateError('Missing external URL $key in config/${env.name}.json');
    }
    return Uri.parse(value);
  }

  Uri _fromPattern(String pattern) => Uri.parse(
    pattern.replaceAll('{scheme}', scheme).replaceAll('{domain}', domain),
  );
}
```

## External provider URLs — `lib/core/config/external_urls.dart` (R13, R15)

```dart
/// External URLs read from `--dart-define-from-file` config. This file and
/// `app_config.dart` are the only places that read the environment; setup
/// adds one line per key.
const Map<String, String> externalUrlValues = <String, String>{};
```

## Dio factory — `lib/core/network/dio_factory.dart`

```dart
import 'package:dio/dio.dart';

/// Builds the app's [Dio].
///
/// Every status is passed through (`validateStatus` accepts all) because the
/// envelope adapter classifies responses, not Dio. The base url gets a
/// trailing slash so relative request paths resolve under it.
Dio createDio({
  required Uri baseUrl,
  List<Interceptor> interceptors = const [],
  Duration connectTimeout = const Duration(seconds: 15),
  Duration receiveTimeout = const Duration(seconds: 30),
}) {
  final base = baseUrl.toString();
  final dio = Dio(
    BaseOptions(
      baseUrl: base.endsWith('/') ? base : '$base/',
      connectTimeout: connectTimeout,
      receiveTimeout: receiveTimeout,
      responseType: ResponseType.json,
      headers: <String, Object?>{Headers.acceptHeader: Headers.jsonContentType},
      validateStatus: (_) => true,
    ),
  );
  dio.interceptors.addAll(interceptors);
  return dio;
}
```

## Accept-Language interceptor — `lib/core/network/locale_interceptor.dart`

```dart
import 'package:dio/dio.dart';

/// Sends the current UI language as `Accept-Language` on every request.
final class LocaleInterceptor extends Interceptor {
  LocaleInterceptor(this._languageCode);

  final String Function() _languageCode;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers['Accept-Language'] = _languageCode();
    handler.next(options);
  }
}
```

## Sealed API failures — `lib/core/api/api_failure.dart` (R12)

```dart
/// Every way an API call can fail, as a closed set so callers can `switch`
/// exhaustively.
sealed class ApiFailure implements Exception {
  const ApiFailure({this.message, this.statusCode, this.cause});

  final String? message;
  final int? statusCode;

  /// The underlying error, kept for debugging. Never part of [toString].
  final Object? cause;

  @override
  String toString() {
    final status = statusCode == null ? '' : '($statusCode)';
    final text = message == null ? '' : ': $message';
    return '$runtimeType$status$text';
  }
}

final class NetworkFailure extends ApiFailure {
  const NetworkFailure({super.message, super.statusCode, super.cause});
}

final class TimeoutFailure extends ApiFailure {
  const TimeoutFailure({super.message, super.statusCode, super.cause});
}

final class UnauthorizedFailure extends ApiFailure {
  const UnauthorizedFailure({super.message, super.statusCode, super.cause});
}

final class ForbiddenFailure extends ApiFailure {
  const ForbiddenFailure({super.message, super.statusCode, super.cause});
}

final class NotFoundFailure extends ApiFailure {
  const NotFoundFailure({super.message, super.statusCode, super.cause});
}

final class ServerFailure extends ApiFailure {
  const ServerFailure({super.message, super.statusCode, super.cause});
}

final class UnknownFailure extends ApiFailure {
  const UnknownFailure({super.message, super.statusCode, super.cause});
}

final class ValidationFailure extends ApiFailure {
  ValidationFailure({
    required Map<String, List<String>> fieldErrors,
    super.message,
    super.statusCode,
    super.cause,
  }) : fieldErrors = Map<String, List<String>>.unmodifiable(
         <String, List<String>>{
           for (final e in fieldErrors.entries)
             e.key: List<String>.unmodifiable(e.value),
         },
       );

  /// Errors keyed by field. Dotted keys (`items.0.qty`) are kept verbatim.
  final Map<String, List<String>> fieldErrors;

  List<String> errorsFor(String field) =>
      fieldErrors[field] ?? const <String>[];
}

final class RateLimitedFailure extends ApiFailure {
  const RateLimitedFailure({
    this.retryAfter,
    super.message,
    super.statusCode,
    super.cause,
  });

  final Duration? retryAfter;
}
```

## JSON dot-path reader — `lib/core/api/json_path.dart`

```dart
/// Reads a dotted [path] (e.g. `data.errors.name.0`) from decoded JSON.
///
/// A null or empty [path] returns [json] itself. Segments walk map keys and
/// list indexes. Anything missing or of the wrong shape yields null; this
/// function never throws.
Object? readPath(Object? json, String? path) {
  if (path == null || path.isEmpty) return json;
  Object? current = json;
  for (final segment in path.split('.')) {
    if (current is Map) {
      current = current[segment];
    } else if (current is List) {
      final index = int.tryParse(segment);
      if (index == null || index < 0 || index >= current.length) return null;
      current = current[index];
    } else {
      return null;
    }
  }
  return current;
}
```

## Envelope specification — `lib/core/api/envelope_spec.dart` (R11)

```dart
/// How a response decides between success and failure.
enum SuccessRule {
  /// Success is any HTTP 2xx.
  httpStatus,

  /// Success is HTTP 2xx and the field at `successFieldPath` is exactly `true`.
  booleanField,
}

/// JSON paths (relative to the unwrapped data) of a paginated list response.
final class PaginationKeys {
  const PaginationKeys({
    required this.itemsPath,
    required this.currentPagePath,
    required this.lastPagePath,
    required this.perPagePath,
    required this.totalPath,
  });

  final String itemsPath;
  final String currentPagePath;
  final String lastPagePath;
  final String perPagePath;
  final String totalPath;
}

/// Declares the shape of a server's response envelope as JSON paths.
///
/// Projects only declare a spec; `EnvelopeAdapter` does the reading.
final class EnvelopeSpec {
  const EnvelopeSpec({
    this.dataPath,
    this.messagePath,
    this.fieldErrorsPath,
    this.codePath,
    this.successRule = SuccessRule.httpStatus,
    this.successFieldPath,
    this.pagination,
  });

  /// Where the payload lives. Null means the whole body is the payload.
  final String? dataPath;

  /// Where a human-readable message lives, when the server sends one.
  final String? messagePath;

  /// Where validation errors (`field -> messages`) live.
  final String? fieldErrorsPath;

  /// Where an integer status code lives inside the body.
  final String? codePath;

  final SuccessRule successRule;

  /// The boolean success flag, used when [successRule] is `booleanField`.
  final String? successFieldPath;

  /// Paths for paginated lists. Null when the API has no paginated lists.
  final PaginationKeys? pagination;

  /// The laravel-kit envelope: `{status, code, msg, data}`.
  static const laravelKit = EnvelopeSpec(
    dataPath: 'data',
    messagePath: 'msg',
    fieldErrorsPath: 'data.errors',
    codePath: 'code',
    successRule: SuccessRule.booleanField,
    successFieldPath: 'status',
    pagination: PaginationKeys(
      itemsPath: 'items',
      currentPagePath: 'pagination.current_page',
      lastPagePath: 'pagination.last_page',
      perPagePath: 'pagination.per_page',
      totalPath: 'pagination.total',
    ),
  );

  /// No envelope: the body is the data and HTTP status decides everything.
  static const none = EnvelopeSpec();
}
```

## Envelope adapter — `lib/core/api/envelope_adapter.dart` (R11)

```dart
import 'package:my_app/core/api/api_failure.dart';
import 'package:my_app/core/api/envelope_spec.dart';
import 'package:my_app/core/api/json_path.dart';
import 'package:my_app/core/api/paginated.dart';

/// The only layer that knows the server's response shape.
///
/// Everything above it sees decoded values or a typed [ApiFailure]. It never
/// throws a `TypeError` for odd bodies (HTML error pages, null, wrong types).
final class EnvelopeAdapter {
  const EnvelopeAdapter(this.spec);

  final EnvelopeSpec spec;

  /// Returns `decode` applied to the unwrapped data of a successful response.
  ///
  /// Throws the [ApiFailure] from [failureFrom] when the response is not a
  /// success. Errors thrown by [decode] are NOT caught here; the caller (the
  /// API client) is responsible for wrapping them.
  T unwrap<T>({
    required int? statusCode,
    required Object? body,
    required T Function(Object? data) decode,
    Map<String, List<String>> headers = const {},
  }) {
    return decode(_successData(statusCode, body, headers));
  }

  /// Like [unwrap] for a paginated list, using `spec.pagination`.
  ///
  /// Throws [UnknownFailure] when the pagination shape is not as declared.
  /// Errors thrown by [decodeItem] are NOT caught here.
  Paginated<T> unwrapPage<T>({
    required int? statusCode,
    required Object? body,
    required T Function(Map<String, Object?> item) decodeItem,
    Map<String, List<String>> headers = const {},
  }) {
    final keys = spec.pagination;
    if (keys == null) {
      throw UnknownFailure(
        message: 'EnvelopeSpec has no pagination keys',
        statusCode: statusCode,
      );
    }
    final data = _successData(statusCode, body, headers);
    final rawItems = readPath(data, keys.itemsPath);
    if (rawItems is! List) {
      throw _shape('Expected a list at ${keys.itemsPath}', statusCode);
    }
    final items = <T>[];
    for (final raw in rawItems) {
      if (raw is! Map<String, Object?>) {
        throw _shape(
          'Expected an object item at ${keys.itemsPath}',
          statusCode,
        );
      }
      items.add(decodeItem(raw));
    }
    return Paginated<T>(
      items: items,
      currentPage: _intAt(data, keys.currentPagePath, statusCode),
      lastPage: _intAt(data, keys.lastPagePath, statusCode),
      perPage: _intAt(data, keys.perPagePath, statusCode),
      total: _intAt(data, keys.totalPath, statusCode),
    );
  }

  /// Classifies a non-success response.
  ///
  /// The code comes from `spec.codePath` when it holds an integer of 400 or
  /// more, otherwise from [statusCode]. Header names are matched
  /// case-insensitively.
  ApiFailure failureFrom({
    required int? statusCode,
    required Object? body,
    Map<String, List<String>> headers = const {},
  }) {
    final map = body is Map<String, Object?> ? body : null;
    final message = _message(body);
    final bodyCode = map == null ? null : readPath(body, spec.codePath);
    final code = switch ((bodyCode, statusCode)) {
      (final int c, _) when c >= 400 => c,
      (_, final int s) => s,
      _ => null,
    };
    final status = statusCode ?? code;

    if (code == 422) {
      return ValidationFailure(
        fieldErrors: _fieldErrors(body),
        message: message,
        statusCode: status,
      );
    }
    if (code == 429) {
      return RateLimitedFailure(
        retryAfter: _retryAfter(headers),
        message: message,
        statusCode: status,
      );
    }
    if (code == 401) {
      return UnauthorizedFailure(message: message, statusCode: status);
    }
    if (code == 403) {
      return ForbiddenFailure(message: message, statusCode: status);
    }
    if (code == 404) {
      return NotFoundFailure(message: message, statusCode: status);
    }
    if (code != null && code >= 500 && code < 600) {
      return ServerFailure(message: message, statusCode: status);
    }
    return UnknownFailure(message: message, statusCode: status);
  }

  Object? _successData(
    int? statusCode,
    Object? body,
    Map<String, List<String>> headers,
  ) {
    if (statusCode == null || statusCode < 200 || statusCode >= 300) {
      throw failureFrom(statusCode: statusCode, body: body, headers: headers);
    }
    final needsEnvelope =
        spec.dataPath != null || spec.successRule == SuccessRule.booleanField;
    if (needsEnvelope && body is! Map<String, Object?>) {
      throw _shape('Expected a JSON object response', statusCode);
    }
    if (spec.successRule == SuccessRule.booleanField) {
      final flag = readPath(body, spec.successFieldPath);
      if (flag is! bool) {
        throw _shape(
          'Missing boolean success field at ${spec.successFieldPath}',
          statusCode,
        );
      }
      if (!flag) {
        throw failureFrom(statusCode: statusCode, body: body, headers: headers);
      }
    }
    return readPath(body, spec.dataPath);
  }

  UnknownFailure _shape(String message, int? statusCode) =>
      UnknownFailure(message: message, statusCode: statusCode);

  int _intAt(Object? data, String path, int? statusCode) {
    final value = readPath(data, path);
    if (value is int) return value;
    throw _shape('Expected an integer at $path', statusCode);
  }

  String? _message(Object? body) {
    if (body is! Map<String, Object?>) return null;
    final value = readPath(body, spec.messagePath);
    return value is String && value.isNotEmpty ? value : null;
  }

  Map<String, List<String>> _fieldErrors(Object? body) {
    final raw = body is Map<String, Object?>
        ? readPath(body, spec.fieldErrorsPath)
        : null;
    final result = <String, List<String>>{};
    if (spec.fieldErrorsPath == null || raw is! Map) return result;
    for (final entry in raw.entries) {
      final value = entry.value;
      if (value is List) {
        result['${entry.key}'] = [for (final e in value) e.toString()];
      } else if (value is String) {
        result['${entry.key}'] = [value];
      }
    }
    return result;
  }

  Duration? _retryAfter(Map<String, List<String>> headers) {
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() != 'retry-after') continue;
      if (entry.value.isEmpty) return null;
      final seconds = int.tryParse(entry.value.first.trim());
      return seconds == null || seconds < 0 ? null : Duration(seconds: seconds);
    }
    return null;
  }
}
```

## Paginated value — `lib/core/api/paginated.dart`

```dart
/// One page of a paginated list response.
final class Paginated<T> {
  Paginated({
    required List<T> items,
    required this.currentPage,
    required this.lastPage,
    required this.perPage,
    required this.total,
  }) : items = List<T>.unmodifiable(items);

  final List<T> items;
  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;

  bool get hasMore => currentPage < lastPage;

  Paginated<R> map<R>(R Function(T item) f) => Paginated<R>(
    items: items.map(f).toList(),
    currentPage: currentPage,
    lastPage: lastPage,
    perPage: perPage,
    total: total,
  );
}
```

## Typed API client — `lib/core/api/api_client.dart`

```dart
import 'package:dio/dio.dart';
import 'package:my_app/core/api/api_failure.dart';
import 'package:my_app/core/api/envelope_adapter.dart';
import 'package:my_app/core/api/paginated.dart';

/// The only door to the network. Every call returns a decoded value or throws
/// an [ApiFailure]; nothing else escapes.
final class ApiClient {
  ApiClient({required this._dio, required this._adapter});

  final Dio _dio;
  final EnvelopeAdapter _adapter;

  Future<T> get<T>(
    String path, {
    Map<String, Object?>? query,
    required T Function(Object? data) decode,
  }) => _send('GET', path, query: query, decode: decode);

  Future<Paginated<T>> getPage<T>(
    String path, {
    Map<String, Object?>? query,
    required T Function(Map<String, Object?>) decodeItem,
  }) async {
    final response = await _request('GET', path, query: query);
    return _guard(
      () => _adapter.unwrapPage<T>(
        statusCode: response.statusCode,
        body: response.data,
        headers: response.headers.map,
        decodeItem: decodeItem,
      ),
    );
  }

  Future<T> post<T>(
    String path, {
    Object? body,
    required T Function(Object? data) decode,
  }) => _send('POST', path, body: body, decode: decode);

  Future<T> put<T>(
    String path, {
    Object? body,
    required T Function(Object? data) decode,
  }) => _send('PUT', path, body: body, decode: decode);

  Future<T> patch<T>(
    String path, {
    Object? body,
    required T Function(Object? data) decode,
  }) => _send('PATCH', path, body: body, decode: decode);

  Future<T> delete<T>(
    String path, {
    Object? body,
    required T Function(Object? data) decode,
  }) => _send('DELETE', path, body: body, decode: decode);

  Future<T> _send<T>(
    String method,
    String path, {
    Map<String, Object?>? query,
    Object? body,
    required T Function(Object? data) decode,
  }) async {
    final response = await _request(method, path, query: query, body: body);
    return _guard(
      () => _adapter.unwrap<T>(
        statusCode: response.statusCode,
        body: response.data,
        headers: response.headers.map,
        decode: decode,
      ),
    );
  }

  Future<Response<Object?>> _request(
    String method,
    String path, {
    Map<String, Object?>? query,
    Object? body,
  }) async {
    try {
      return await _dio.request<Object?>(
        // A leading slash would make Dio treat the path as host-absolute.
        path.replaceFirst(RegExp(r'^/+'), ''),
        data: body,
        queryParameters: query,
        options: Options(method: method, responseType: ResponseType.json),
      );
    } on DioException catch (e) {
      throw _fromDio(e);
    }
  }

  /// Lets an [ApiFailure] through and wraps anything else (decode errors).
  T _guard<T>(T Function() run) {
    try {
      return run();
    } on ApiFailure {
      rethrow;
    } on Object catch (e) {
      throw UnknownFailure(message: 'Failed to decode response', cause: e);
    }
  }

  ApiFailure _fromDio(DioException e) {
    final inner = e.error;
    // Interceptors may reject with an ApiFailure; keep it as is.
    if (inner is ApiFailure) return inner;
    return _mapDio(e);
  }

  ApiFailure _mapDio(DioException e) => switch (e.type) {
    DioExceptionType.connectionError => NetworkFailure(cause: e),
    DioExceptionType.connectionTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.transformTimeout => TimeoutFailure(cause: e),
    DioExceptionType.cancel => UnknownFailure(message: 'Cancelled', cause: e),
    DioExceptionType.badCertificate => NetworkFailure(
      message: 'Bad certificate',
      cause: e,
    ),
    DioExceptionType.badResponse ||
    DioExceptionType.unknown => UnknownFailure(cause: e),
  };
}
```

## Core API providers — `lib/core/api/api_providers.dart`

```dart
import 'dart:ui';

import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:my_app/core/api/api_client.dart';
import 'package:my_app/core/api/envelope_adapter.dart';
import 'package:my_app/core/api/providers/main_spec.dart';
import 'package:my_app/core/config/app_config.dart';
import 'package:my_app/core/l10n/locale_controller.dart';
import 'package:my_app/core/network/dio_factory.dart';
import 'package:my_app/core/network/locale_interceptor.dart';

part 'api_providers.g.dart';

/// Interceptors every build of the main Dio has. Modules that add their own
/// override [mainInterceptors] and spread this list first.
List<Interceptor> baseInterceptors(Ref ref) => [
  LocaleInterceptor(
    () => (ref.read(appLocaleProvider) ?? PlatformDispatcher.instance.locale)
        .languageCode,
  ),
];

/// The main Dio from config and interceptors. Modules that post-process it
/// (for example pinning) override [mainDio] and call this first.
Dio buildMainDio(Ref ref) => createDio(
  baseUrl: ref.watch(appConfigProvider).apiBaseUrl,
  interceptors: ref.watch(mainInterceptorsProvider),
);

@Riverpod(keepAlive: true)
AppConfig appConfig(Ref ref) => AppConfig.fromEnvironment();

@Riverpod(keepAlive: true)
List<Interceptor> mainInterceptors(Ref ref) => baseInterceptors(ref);

@Riverpod(keepAlive: true)
Dio mainDio(Ref ref) => buildMainDio(ref);

@Riverpod(keepAlive: true)
ApiClient mainApiClient(Ref ref) => ApiClient(
  dio: ref.watch(mainDioProvider),
  adapter: const EnvelopeAdapter(mainEnvelopeSpec),
);
```

## Main provider envelope spec — `lib/core/api/providers/main_spec.dart`

```dart
import 'package:my_app/core/api/envelope_spec.dart';

/// The envelope of the project's main API. Setup rewrites this one constant.
const EnvelopeSpec mainEnvelopeSpec = EnvelopeSpec.laravelKit;
```

## Localized failure message — `lib/core/errors/failure_message.dart`

```dart
import 'package:my_app/core/api/api_failure.dart';
import 'package:my_app/core/l10n/generated/app_localizations.dart';

/// The text to show the user for [error]: the server message when there is
/// one, otherwise the localized text for the failure type.
String failureMessage(Object error, AppLocalizations l10n) {
  if (error is! ApiFailure) return l10n.errorUnknown;
  final message = error.message;
  if (message != null && message.isNotEmpty) return message;
  return switch (error) {
    NetworkFailure() => l10n.errorNetwork,
    TimeoutFailure() => l10n.errorTimeout,
    UnauthorizedFailure() => l10n.errorUnauthorized,
    ForbiddenFailure() => l10n.errorForbidden,
    NotFoundFailure() => l10n.errorNotFound,
    ValidationFailure() => l10n.errorValidation,
    RateLimitedFailure() => l10n.errorRateLimited,
    ServerFailure() => l10n.errorServer,
    UnknownFailure() => l10n.errorUnknown,
  };
}
```

## Locale controller — `lib/core/l10n/locale_controller.dart`

```dart
import 'dart:ui';

import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'locale_controller.g.dart';

/// The user's chosen locale. `null` follows the system locale.
@Riverpod(keepAlive: true)
class AppLocale extends _$AppLocale {
  @override
  Locale? build() => null;

  void set(Locale? locale) => state = locale;
}
```

## English ARB — `lib/core/l10n/arb/app_en.arb`

```json
{
  "@@locale": "en",
  "appTitle": "App",
  "errorNetwork": "Could not reach the server. Check your internet connection.",
  "errorTimeout": "The request timed out. Please try again.",
  "errorUnauthorized": "Your session has expired. Please sign in again.",
  "errorForbidden": "You do not have permission to do this.",
  "errorNotFound": "We could not find what you were looking for.",
  "errorValidation": "Please check the information you entered.",
  "errorRateLimited": "Too many requests. Please wait a moment.",
  "errorServer": "Something went wrong on our side. Please try again later.",
  "errorUnknown": "Something went wrong. Please try again.",
  "retry": "Retry",
  "emptyList": "No items yet."
}
```

## Arabic ARB — `lib/core/l10n/arb/app_ar.arb`

```json
{
  "@@locale": "ar",
  "appTitle": "التطبيق",
  "errorNetwork": "تعذّر الاتصال بالخادم. تحقّق من الإنترنت.",
  "errorTimeout": "انتهت مهلة الطلب. حاول مرة أخرى.",
  "errorUnauthorized": "انتهت جلستك. سجّل الدخول من جديد.",
  "errorForbidden": "ليست لديك صلاحية لتنفيذ هذا الإجراء.",
  "errorNotFound": "لم نعثر على ما تبحث عنه.",
  "errorValidation": "تحقّق من البيانات التي أدخلتها.",
  "errorRateLimited": "طلبات كثيرة. انتظر قليلاً.",
  "errorServer": "حدث خطأ من جانبنا. حاول لاحقاً.",
  "errorUnknown": "حدث خطأ ما. حاول مرة أخرى.",
  "retry": "إعادة المحاولة",
  "emptyList": "لا توجد عناصر بعد."
}
```

## Error view widget — `lib/core/widgets/error_view.dart`

```dart
import 'package:flutter/material.dart';
import 'package:my_app/core/errors/failure_message.dart';
import 'package:my_app/core/l10n/generated/app_localizations.dart';

/// Centered error text for [error] with an optional retry button.
class ErrorView extends StatelessWidget {
  const ErrorView({required this.error, this.onRetry, super.key});

  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(failureMessage(error, l10n), textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: onRetry, child: Text(l10n.retry)),
            ],
          ],
        ),
      ),
    );
  }
}
```

## AsyncValue view widget — `lib/core/widgets/async_value_view.dart`

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_app/core/l10n/generated/app_localizations.dart';
import 'package:my_app/core/widgets/error_view.dart';

/// Renders an [AsyncValue] as loading, error (with retry), empty or data.
class AsyncValueView<T> extends StatelessWidget {
  const AsyncValueView({
    required this.value,
    required this.data,
    this.onRetry,
    this.isEmpty,
    super.key,
  });

  final AsyncValue<T> value;
  final Widget Function(T) data;
  final VoidCallback? onRetry;
  final bool Function(T)? isEmpty;

  @override
  Widget build(BuildContext context) {
    return value.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => ErrorView(error: error, onRetry: onRetry),
      data: (v) {
        if (isEmpty?.call(v) ?? false) {
          return Center(child: Text(AppLocalizations.of(context).emptyList));
        }
        return data(v);
      },
    );
  }
}
```
