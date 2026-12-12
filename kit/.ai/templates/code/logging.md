# Error Reporting (Sentry) Skeletons — use when Error reporting is ENABLED (R19)

PII-scrubbed crash reporting outside dev. Rules: .ai/standards/errors-logging.md.

- Package required (standards/packages.md): sentry_flutter.
- Wire into lib/app/bootstrap_hooks.dart: const List<BootstrapHook> bootstrapHooks = [sentryBootstrapHook];.
- Guarantees: disabled in dev and whenever SENTRY_DSN is empty; strips user PII (keeps id only), sensitive headers/cookies/body, URL query strings & fragments, and stack-frame bsPath/contextLine/ars (both in normal events and in the fail-closed minimal fallback event).
- Replace my_app with the project's package name in pubspec.yaml.

---
## Sentry bootstrap & PII scrubber — `lib/core/logging/error_reporting.dart`

```dart
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:my_app/core/config/app_config.dart';

const _droppedDataKeys = {
  'body',
  'data',
  'request_body',
  'response_body',
  'query',
};

const _sensitiveHeaders = {
  'authorization',
  'proxy-authorization',
  'cookie',
  'set-cookie',
};

/// Crashes are reported only outside dev, and only when a DSN is configured.
bool shouldReport(AppConfig config) =>
    config.env != AppEnv.dev && config.sentryDsn.isNotEmpty;

/// Strips personal data from [event] before it leaves the device, and returns
/// it. Fails closed: if scrubbing throws, a minimal event with only exception
/// types and stack frames is returned instead, so the crash is still reported.
///
/// The protocol classes have no copyWith, so this mutates [event] in place:
/// - user: email/ip/username/name/geo/data/extras cleared, id kept (the same
///   [SentryUser] object, modified);
/// - request: replaced by a new [SentryRequest] with only the query-free url,
///   method and non-sensitive headers (cookies, body, env dropped);
/// - exception values, message and breadcrumb texts: query strings and
///   fragments removed from every http(s) URL in them (message params are
///   dropped); stack frames rebuilt without `absPath`, `contextLine` or `vars`;
///   breadcrumb data keys in [_droppedDataKeys] are removed and string values
///   scrubbed;
/// - extra: cleared.
///
/// `tags` and `contexts` are left alone (SDK device/os/app info). Projects must
/// never put personal data in tags.
SentryEvent? scrubEvent(SentryEvent event, Hint hint) {
  try {
    _scrub(event);
    return event;
  } on Object {
    return _minimal(event);
  }
}

void _scrub(SentryEvent event) {
  final user = event.user;
  if (user != null) {
    user
      ..email = null
      ..ipAddress = null
      ..username = null
      ..name = null
      ..geo = null
      ..data = null
      // ignore: deprecated_member_use
      ..extras = null;
  }

  final request = event.request;
  if (request != null) {
    event.request = SentryRequest(
      url: request.url == null ? null : _stripQuery(request.url!),
      method: request.method,
      headers: {
        for (final h in request.headers.entries)
          if (!_sensitiveHeaders.contains(h.key.toLowerCase())) h.key: h.value,
      },
    );
  }

  final message = event.message;
  if (message != null) {
    message
      ..formatted = _scrubText(message.formatted)
      ..template = message.template == null
          ? null
          : _scrubText(message.template!)
      ..params = null;
  }

  for (final exception in event.exceptions ?? const <SentryException>[]) {
    final value = exception.value;
    if (value != null) exception.value = _scrubText(value);
    exception.stackTrace = _scrubStackTrace(exception.stackTrace);
  }

  for (final thread in event.threads ?? const <SentryThread>[]) {
    thread.stacktrace = _scrubStackTrace(thread.stacktrace);
  }

  for (final crumb in event.breadcrumbs ?? const <Breadcrumb>[]) {
    final text = crumb.message;
    if (text != null) crumb.message = _scrubText(text);
    final data = crumb.data;
    if (data != null) {
      crumb.data = {
        for (final e in data.entries)
          if (!_droppedDataKeys.contains(e.key))
            e.key: e.value is String ? _scrubText(e.value as String) : e.value,
      };
    }
  }

  // ignore: deprecated_member_use
  event.extra = null;
}

/// Only what is needed to group the crash: exception types and stack frames.
SentryEvent? _minimal(SentryEvent event) {
  try {
    return SentryEvent(
      eventId: event.eventId,
      timestamp: event.timestamp,
      platform: event.platform,
      level: event.level,
      environment: event.environment,
      release: event.release,
      exceptions: [
        for (final e in event.exceptions ?? const <SentryException>[])
          SentryException(
            type: e.type,
            value: null,
            stackTrace: _scrubStackTrace(e.stackTrace),
          ),
      ],
    );
  } on Object {
    return null;
  }
}

/// Starts Sentry around [runApp] when [shouldReport] allows it; otherwise
/// just runs the app. Tracing is left off.
Future<void> sentryBootstrapHook(
  Future<void> Function() runApp,
  AppConfig config,
) async {
  if (!shouldReport(config)) {
    await runApp();
    return;
  }
  await SentryFlutter.init((options) {
    options
      ..dsn = config.sentryDsn
      ..environment = config.env.name
      ..sendDefaultPii = false
      ..beforeSend = scrubEvent;
  }, appRunner: runApp);
}

SentryStackTrace? _scrubStackTrace(SentryStackTrace? trace) {
  if (trace == null) return null;
  return SentryStackTrace(
    frames: [
      for (final f in trace.frames)
        SentryStackFrame(
          function: f.function,
          fileName: f.fileName,
          lineNo: f.lineNo,
          colNo: f.colNo,
          package: f.package,
          module: f.module,
          inApp: f.inApp,
        ),
    ],
    lang: trace.lang,
    snapshot: trace.snapshot,
  );
}

final _urlPattern = RegExp('https?://[^\\s\'"<>)\\]]+');

/// Strips query strings and fragments from every http(s) URL inside [text].
String _scrubText(String text) =>
    text.replaceAllMapped(_urlPattern, (m) => _stripQuery(m[0]!));

String _stripQuery(String url) {
  final cut = url.indexOf(RegExp('[?#]'));
  return cut < 0 ? url : url.substring(0, cut);
}
```

## PII scrubbing test contract — `test/core/logging/error_reporting_test.dart`

```dart
// ignore_for_file: deprecated_member_use
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:my_app/core/config/app_config.dart';
import 'package:my_app/core/logging/error_reporting.dart';

AppConfig _config(String flavor, String dsn) => AppConfig.fromValues({
  'FLAVOR': flavor,
  'APP_SCHEME': 'https',
  'APP_DOMAIN': 'site1.com',
  'SENTRY_DSN': dsn,
});

class _ThrowingBreadcrumb extends Breadcrumb {
  _ThrowingBreadcrumb() : super(message: 'x');

  @override
  Map<String, dynamic>? get data => throw StateError('boom');
}

void main() {
  group('shouldReport', () {
    const dsn = 'https://key@o0.ingest.sentry.io/1';

    test('false in dev, with or without a DSN', () {
      expect(shouldReport(_config('dev', dsn)), isFalse);
      expect(shouldReport(_config('dev', '')), isFalse);
    });

    test('false without a DSN in staging and prod', () {
      expect(shouldReport(_config('staging', '')), isFalse);
      expect(shouldReport(_config('prod', '')), isFalse);
    });

    test('true with a DSN in staging and prod', () {
      expect(shouldReport(_config('staging', dsn)), isTrue);
      expect(shouldReport(_config('prod', dsn)), isTrue);
    });
  });

  group('scrubEvent', () {
    SentryEvent scrub(SentryEvent e) => scrubEvent(e, Hint())!;

    test('drops email, ip, username and name but keeps the user id', () {
      final out = scrub(
        SentryEvent(
          user: SentryUser(
            id: 'u1',
            email: 'a@b.c',
            ipAddress: '1.2.3.4',
            username: 'bob',
            name: 'Bob',
          ),
        ),
      );
      expect(out.user?.id, 'u1');
      expect(out.user?.email, isNull);
      expect(out.user?.ipAddress, isNull);
      expect(out.user?.username, isNull);
      expect(out.user?.name, isNull);
    });

    test('strips Authorization and Cookie headers, cookies and body', () {
      final out = scrub(
        SentryEvent(
          request: SentryRequest(
            headers: {
              'Authorization': 'Bearer t',
              'cookie': 'a=b',
              'Accept': 'application/json',
            },
            cookies: 'a=b',
            data: {'password': 'x'},
          ),
        ),
      );
      expect(out.request?.headers, {'Accept': 'application/json'});
      expect(out.request?.cookies, isNull);
      expect(out.request?.data, isNull);
    });

    test('removes the query string from the request URL', () {
      final out = scrub(
        SentryEvent(
          request: SentryRequest(url: 'https://site1.com/api/x?token=abc'),
        ),
      );
      expect(out.request?.url, 'https://site1.com/api/x');
      expect(out.request?.queryString, isNull);
    });

    test('removes query strings from breadcrumb URLs', () {
      final out = scrub(
        SentryEvent(
          breadcrumbs: [
            Breadcrumb(
              type: 'http',
              data: {
                'url': 'https://site1.com/api/x?token=abc',
                'method': 'GET',
              },
            ),
            Breadcrumb(message: 'https://site1.com/api/y?token=abc'),
            Breadcrumb(message: 'tapped ? button'),
          ],
        ),
      );
      final crumbs = out.breadcrumbs!;
      expect(crumbs[0].data, {
        'url': 'https://site1.com/api/x',
        'method': 'GET',
      });
      expect(crumbs[1].message, 'https://site1.com/api/y');
      expect(crumbs[2].message, 'tapped ? button');
    });

    test('leaves an event without user, request or breadcrumbs alone', () {
      final out = scrub(SentryEvent(message: SentryMessage('boom')));
      expect(out.message?.formatted, 'boom');
      expect(out.user, isNull);
      expect(out.request, isNull);
    });

    test('scrubs URLs inside exception values and the event message', () {
      final out = scrub(
        SentryEvent(
          message: SentryMessage(
            'failed https://site1.com/a?token=abc#frag now',
            template: 'failed %s',
            params: ['https://site1.com/a?token=abc'],
          ),
          exceptions: [
            SentryException(
              type: 'DioException',
              value:
                  'DioException [bad response]: uri: '
                  'https://site1.com/api/x?token=abc, status 500',
            ),
          ],
        ),
      );
      final value = out.exceptions!.single.value!;
      expect(value, contains('https://site1.com/api/x'));
      expect(value, isNot(contains('token=abc')));
      expect(out.message!.formatted, 'failed https://site1.com/a now');
      expect(out.message!.params, isNull);
    });

    test('scrubs URLs embedded in breadcrumb text and data values', () {
      final out = scrub(
        SentryEvent(
          breadcrumbs: [
            Breadcrumb(
              message: 'GET https://site1.com/x?token=abc ok',
              data: {
                'note': 'see https://site1.com/y?token=abc',
                'status': 200,
              },
            ),
          ],
        ),
      );
      final crumb = out.breadcrumbs!.single;
      expect(crumb.message, 'GET https://site1.com/x ok');
      expect(crumb.data, {'note': 'see https://site1.com/y', 'status': 200});
    });

    test('drops body-like breadcrumb data keys and clears extra', () {
      final out = scrub(
        SentryEvent(
          extra: {'k': 'v'},
          breadcrumbs: [
            Breadcrumb(
              data: {
                'body': 'secret',
                'data': 'secret',
                'request_body': 'secret',
                'response_body': 'secret',
                'query': 'secret',
                'method': 'POST',
              },
            ),
          ],
        ),
      );
      expect(out.breadcrumbs!.single.data, {'method': 'POST'});
      expect(out.extra, isNull);
    });

    test('fails closed: a throwing scrub still reports a PII-free event', () {
      final out = scrubEvent(
        SentryEvent(
          message: SentryMessage('leak https://site1.com/x?token=abc'),
          user: SentryUser(id: 'u1', email: 'a@b.c'),
          request: SentryRequest(url: 'https://site1.com/x?token=abc'),
          exceptions: [
            SentryException(
              type: 'StateError',
              value: 'bad https://site1.com/x?token=abc',
              stackTrace: SentryStackTrace(
                frames: [
                  SentryStackFrame(
                    absPath: 'C:/Users/someone/app/lib/x.dart',
                    fileName: 'x.dart',
                    function: 'run',
                    vars: {'secret': 'someone'},
                  ),
                ],
              ),
            ),
          ],
          breadcrumbs: [_ThrowingBreadcrumb()],
        ),
        Hint(),
      );
      expect(out, isNotNull);
      expect(out!.exceptions!.single.type, 'StateError');
      expect(out.exceptions!.single.value, isNull);
      expect(out.exceptions!.single.stackTrace!.frames, hasLength(1));
      expect(out.user, isNull);
      expect(out.request, isNull);
      expect(out.message, isNull);
      expect(out.breadcrumbs, isNull);
      expect(out.toJson().toString(), isNot(contains('token=abc')));
      expect(out.toJson().toString(), isNot(contains('someone')));
    });

    test('strips absPath, contextLine and vars from stack frames', () {
      final frame = SentryStackFrame(
        absPath: 'C:/Users/someone/app/lib/x.dart',
        fileName: 'x.dart',
        function: 'loadUser',
        module: 'x',
        package: 'my_app',
        lineNo: 42,
        colNo: 7,
        inApp: true,
        contextLine: 'const owner = "someone";',
        preContext: ['// someone'],
        postContext: ['// someone'],
        vars: {'user': 'someone'},
      );
      final out = scrub(
        SentryEvent(
          exceptions: [
            SentryException(
              type: 'StateError',
              value: 'boom',
              stackTrace: SentryStackTrace(frames: [frame]),
            ),
          ],
          threads: [
            SentryThread(id: 1, stacktrace: SentryStackTrace(frames: [frame])),
          ],
        ),
      );
      final jsonText = out.toJson().toString();
      expect(jsonText, isNot(contains('someone')));
      final scrubbedFrame = out.exceptions!.single.stackTrace!.frames.single;
      expect(scrubbedFrame.absPath, isNull);
      expect(scrubbedFrame.contextLine, isNull);
      expect(scrubbedFrame.vars, isEmpty);
      expect(scrubbedFrame.fileName, 'x.dart');
      expect(scrubbedFrame.function, 'loadUser');
      expect(scrubbedFrame.module, 'x');
      expect(scrubbedFrame.package, 'my_app');
      expect(scrubbedFrame.lineNo, 42);
      expect(scrubbedFrame.colNo, 7);
      expect(scrubbedFrame.inApp, isTrue);
    });
  });
}
```
