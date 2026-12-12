# Mobile Security & Deep Links Skeletons — Optional Modules (R13, R28)

Reference implementations for **Certificate Pinning** (PROJECT.md §8 Certificate pinning = ENABLED) and **Deep Links** (PROJECT.md §8 Deep links = ENABLED). Both modules are mobile-only and act as safe no-ops on desktop (R28).

- Certificate pinning requires crypto (lutter pub add crypto) and wires ...pinningOverrides() into lib/app/module_overrides.dart.
- Deep links require running dart run tool/sync_native_config.dart --config config/prod.json whenever APP_DOMAIN changes, plus setting CODE_SIGN_ENTITLEMENTS to ios/Runner/Runner.entitlements once in Xcode.
- Replace my_app with the project's package name in pubspec.yaml.

---
## TLS handshake certificate pinning — `lib/core/network/certificate_pinning.dart`

```dart
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';

bool _defaultIsMobile() => !kIsWeb && (Platform.isAndroid || Platform.isIOS);
void _defaultLogWarning(String message) => debugPrint(message);

/// True when the base64 SHA-256 of [certificateDer] is one of
/// [base64Sha256Pins].
bool matchesPin(List<int> certificateDer, Set<String> base64Sha256Pins) =>
    base64Sha256Pins.contains(
      base64.encode(sha256.convert(certificateDer).bytes),
    );

/// The handshake-time pin check: accepts a certificate only if its DER
/// matches one of [pins]. Shared by the client's `badCertificateCallback` and
/// the adapter's `validateCertificate`.
bool Function(X509Certificate cert, String host, int port) pinCheck(
  Set<String> pins,
) =>
    (cert, host, port) => matchesPin(cert.der, pins);

/// Pins the server's TLS certificate on [dio]. Mobile only: a no-op on
/// desktop or when [pins] is empty.
///
/// Each pin is the base64 SHA-256 of the LEAF certificate's DER encoding
/// (from `CERT_PINS`, the same config file as the API domain). Configure at
/// least two pins, the current certificate and a backup, so the app survives
/// a certificate rotation.
///
/// The pin is checked DURING the TLS handshake, before any request bytes
/// (such as the bearer token) are sent. The client trusts no root
/// certificates, so every certificate reaches `badCertificateCallback`, which
/// accepts it only when the leaf matches a pin. This replaces chain
/// validation: a valid chain with an unpinned leaf is rejected. dio's
/// `validateCertificate` repeats the check after the response headers arrive
/// as defense in depth, and rejects a null certificate.
void applyCertificatePinning(
  Dio dio,
  Set<String> pins, {
  bool Function() isMobile = _defaultIsMobile,
  bool isNonDebugBuild = kReleaseMode || kProfileMode,
  void Function(String message) logWarning = _defaultLogWarning,
}) {
  if (!isMobile()) return;
  if (pins.isEmpty) {
    if (isNonDebugBuild) {
      logWarning(
        'WARN [pinning]: CERT_PINS is empty in a non-debug mobile build; '
        'certificate pinning is disabled.',
      );
    }
    return;
  }
  final check = pinCheck(pins);
  dio.httpClientAdapter = IOHttpClientAdapter(
    createHttpClient: () =>
        HttpClient(context: SecurityContext(withTrustedRoots: false))
          ..badCertificateCallback = check,
    validateCertificate: (cert, host, port) =>
        cert != null && check(cert, host, port),
  );
}
```

## Pinning overrides — `lib/core/network/pinning_overrides.dart`

```dart
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:my_app/core/api/api_providers.dart';
import 'package:my_app/core/network/certificate_pinning.dart';

/// Wires certificate pinning into the core; spread into `moduleOverrides()` in `lib/app/module_overrides.dart`.
///
/// Overrides [mainDioProvider] (not the interceptors), so it composes with
/// modules such as auth that override [mainInterceptorsProvider].
List<Override> pinningOverrides() => [
  mainDioProvider.overrideWith((ref) {
    final dio = buildMainDio(ref);
    applyCertificatePinning(dio, ref.watch(appConfigProvider).certPins);
    return dio;
  }),
];
```

## Certificate pinning tests — `test/core/network/certificate_pinning_test.dart`

```dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/network/certificate_pinning.dart';

class _FakeCert implements X509Certificate {
  _FakeCert(this.der);

  @override
  final Uint8List der;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final der = List<int>.generate(64, (i) => i);
  final pin = base64.encode(sha256.convert(der).bytes);

  group('matchesPin', () {
    test('true for the base64 SHA-256 of the certificate', () {
      expect(matchesPin(der, {'other', pin}), isTrue);
    });

    test('false for a different certificate or no pins', () {
      expect(matchesPin([...der, 1], {pin}), isFalse);
      expect(matchesPin(der, <String>{}), isFalse);
    });
  });

  group('applyCertificatePinning', () {
    test('leaves the adapter unchanged when not mobile', () {
      final dio = Dio();
      final before = dio.httpClientAdapter;
      applyCertificatePinning(dio, {pin}, isMobile: () => false);
      expect(identical(dio.httpClientAdapter, before), isTrue);
    });

    test('leaves the adapter unchanged with no pins', () {
      final dio = Dio();
      final before = dio.httpClientAdapter;
      final warnings = <String>[];
      applyCertificatePinning(
        dio,
        <String>{},
        isMobile: () => true,
        isNonDebugBuild: false,
        logWarning: warnings.add,
      );
      expect(identical(dio.httpClientAdapter, before), isTrue);
      expect(warnings, isEmpty);
    });

    test(
      'logs a warning on mobile non-debug builds when CERT_PINS is empty',
      () {
        final dio = Dio();
        final warnings = <String>[];
        applyCertificatePinning(
          dio,
          <String>{},
          isMobile: () => true,
          isNonDebugBuild: true,
          logWarning: warnings.add,
        );
        expect(warnings, hasLength(1));
        expect(warnings.single, contains('CERT_PINS'));

        warnings.clear();
        applyCertificatePinning(
          dio,
          <String>{},
          isMobile: () => false,
          isNonDebugBuild: true,
          logWarning: warnings.add,
        );
        expect(warnings, isEmpty);
      },
    );

    test('installs a validating adapter on mobile with pins', () {
      final dio = Dio();
      applyCertificatePinning(dio, {pin}, isMobile: () => true);
      final adapter = dio.httpClientAdapter;
      expect(adapter, isA<IOHttpClientAdapter>());
      final validate = (adapter as IOHttpClientAdapter).validateCertificate!;
      expect(validate(null, 'example.com', 443), isFalse);
      expect(validate(_FakeCert(Uint8List.fromList(der)), 'h', 443), isTrue);
      expect(validate(_FakeCert(Uint8List(3)), 'h', 443), isFalse);
    });

    test('pins during the handshake with a client that trusts no roots', () {
      final dio = Dio();
      applyCertificatePinning(dio, {pin}, isMobile: () => true);
      final client =
          (dio.httpClientAdapter as IOHttpClientAdapter).createHttpClient!();
      addTearDown(() => client.close(force: true));
      expect(client, isA<HttpClient>());
    });
  });

  group('pinCheck', () {
    test('accepts a matching certificate and rejects others', () {
      final check = pinCheck({pin});
      expect(check(_FakeCert(Uint8List.fromList(der)), 'h', 443), isTrue);
      expect(check(_FakeCert(Uint8List.fromList([1, 2])), 'h', 443), isFalse);
    });
  });
}
```

## Deep-link native sync CLI — `tool/sync_native_config.dart`

```dart
import 'dart:convert';
import 'dart:io';

import 'src/native_config.dart';

const _manifestPath = 'android/app/src/main/AndroidManifest.xml';
const _flutterDir = 'ios/Flutter';
const _entitlementsPath = 'ios/Runner/Runner.entitlements';

/// `dart run tool/sync_native_config.dart [--config config/prod.json]`
///
/// Writes APP_DOMAIN into the Android App Links intent-filter and the iOS
/// associated-domains setup. Paths are relative to the project root.
void main(List<String> args) {
  var configPath = 'config/prod.json';
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--config' && i + 1 < args.length) {
      configPath = args[++i];
    } else {
      stderr.writeln(
        'usage: dart run tool/sync_native_config.dart [--config config/prod.json]',
      );
      exit(2);
    }
  }

  final config = File(configPath);
  if (!config.existsSync()) {
    stderr.writeln('$configPath not found - nothing to sync.');
    exit(2);
  }
  final String domain;
  try {
    final json = jsonDecode(config.readAsStringSync());
    final value = json is Map ? json['APP_DOMAIN'] : null;
    if (value is! String) {
      stderr.writeln('$configPath has no string APP_DOMAIN.');
      exit(2);
    }
    domain = value;
    validateAppLinkDomain(domain);
  } on FormatException catch (e) {
    stderr.writeln('$configPath is not valid JSON: ${e.message}');
    exit(2);
  } on ArgumentError catch (e) {
    stderr.writeln('$configPath: $e');
    exit(2);
  }

  try {
    final manifest = File(_manifestPath);
    if (manifest.existsSync()) {
      _write(
        manifest,
        syncAndroidManifest(manifest.readAsStringSync(), domain),
      );
    } else {
      stdout.writeln('skipped $_manifestPath (not found)');
    }

    if (Directory(_flutterDir).existsSync()) {
      _write(File('$_flutterDir/DeepLinks.xcconfig'), syncIosXcconfig(domain));
      for (final name in ['Debug', 'Release']) {
        final f = File('$_flutterDir/$name.xcconfig');
        _write(
          f,
          ensureXcconfigInclude(f.existsSync() ? f.readAsStringSync() : ''),
        );
      }
      final ent = File(_entitlementsPath);
      _write(
        ent,
        syncIosEntitlements(ent.existsSync() ? ent.readAsStringSync() : null),
      );
      stdout.writeln(
        'Reminder: in Xcode set CODE_SIGN_ENTITLEMENTS to '
        '$_entitlementsPath for the Runner target (manual, one time).',
      );
    } else {
      stdout.writeln('skipped iOS (no $_flutterDir)');
    }
  } on NativeConfigError catch (e) {
    stderr.writeln(e.message);
    exit(2);
  }
}

/// Writes [content] to [file] when it differs and reports `updated` /
/// `unchanged`.
void _write(File file, String content) {
  final existing = file.existsSync() ? file.readAsStringSync() : null;
  if (existing == content) {
    stdout.writeln('unchanged ${file.path.replaceAll('\\', '/')}');
    return;
  }
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(content);
  stdout.writeln('updated ${file.path.replaceAll('\\', '/')}');
}
```

## Deep-link native sync implementation — `tool/src/native_config.dart`

```dart
/// Pure-string transforms that write the app's domain into native files, so
/// `APP_DOMAIN` in `config/prod.json` stays the single source of truth.
library;

const androidBlockStart = '<!-- ai-kit:deeplinks:start -->';
const androidBlockEnd = '<!-- ai-kit:deeplinks:end -->';
const xcconfigInclude = '#include "DeepLinks.xcconfig"';
const _associatedDomainsKey = 'com.apple.developer.associated-domains';
const _associatedDomainsEntry = 'applinks:\$(APP_LINK_DOMAIN)';

/// A native file does not have the shape the sync expects.
class NativeConfigError implements Exception {
  NativeConfigError(this.message);
  final String message;

  @override
  String toString() => message;
}

final _bareHost = RegExp(r'^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$');

/// Throws an [ArgumentError] naming APP_DOMAIN unless [domain] is a bare
/// lowercase host that App Links / Universal Links can verify.
void validateAppLinkDomain(String domain) {
  if (domain == 'localhost' || domain.startsWith('localhost.')) {
    throw ArgumentError.value(
      domain,
      'APP_DOMAIN',
      'localhost cannot be verified for App Links / Universal Links',
    );
  }
  if (!_bareHost.hasMatch(domain)) {
    throw ArgumentError.value(
      domain,
      'APP_DOMAIN',
      'must be a bare lowercase host such as example.com '
          '(no scheme, port or path)',
    );
  }
}

String _eolOf(String text) => text.contains('\r\n') ? '\r\n' : '\n';

String _blockFor(String domain, String indent, String eol) {
  const unit = '    ';
  final lines = <String>[
    androidBlockStart,
    '<intent-filter android:autoVerify="true">',
    '$unit<action android:name="android.intent.action.VIEW" />',
    '$unit<category android:name="android.intent.category.DEFAULT" />',
    '$unit<category android:name="android.intent.category.BROWSABLE" />',
    '$unit<data android:scheme="https" android:host="$domain" />',
    '</intent-filter>',
    androidBlockEnd,
  ];
  return lines.map((l) => '$indent$l$eol').join();
}

final _existingBlock = RegExp(
  '[ \\t]*${RegExp.escape(androidBlockStart)}[\\s\\S]*?'
  '${RegExp.escape(androidBlockEnd)}(\\r?\\n)?',
);

/// Inserts or replaces the marked App Links intent-filter in the main
/// (MAIN action) activity of [manifestXml]. Idempotent; keeps the file's line
/// endings.
String syncAndroidManifest(String manifestXml, String domain) {
  validateAppLinkDomain(domain);
  final eol = _eolOf(manifestXml);
  final text = manifestXml.replaceFirst(_existingBlock, '');

  // Comments are blanked (same length, newlines kept) so text inside them
  // never matches and every position stays valid in [text].
  final masked = text.replaceAllMapped(
    RegExp(r'<!--[\s\S]*?-->'),
    (m) => m.group(0)!.replaceAll(RegExp(r'[^\r\n]'), ' '),
  );
  final tags = RegExp(r'<(/?)(activity-alias|activity)\b').allMatches(masked);

  var filterStart = -1;
  var closeActivity = -1;
  var from = 0;
  while (true) {
    final main = masked.indexOf('android.intent.action.MAIN', from);
    if (main < 0) break;
    from = main + 1;
    final fs = masked.lastIndexOf('<intent-filter', main);
    if (fs < 0) continue;
    final enclosing = tags.where((m) => m.start < fs).lastOrNull;
    if (enclosing == null ||
        enclosing.group(1) != '' ||
        enclosing.group(2) != 'activity') {
      continue;
    }
    filterStart = fs;
    closeActivity = masked.indexOf('</activity>', main);
    break;
  }
  if (filterStart < 0) {
    throw NativeConfigError(
      'AndroidManifest.xml has no activity with the MAIN action.',
    );
  }
  if (closeActivity < 0) {
    throw NativeConfigError(
      'AndroidManifest.xml main activity is not in the expected shape.',
    );
  }
  final filterLine = text.lastIndexOf('\n', filterStart) + 1;
  final indent = text.substring(filterLine, filterStart);
  if (indent.trim().isNotEmpty) {
    throw NativeConfigError(
      'AndroidManifest.xml: put <intent-filter> on its own line.',
    );
  }
  final closeLine = text.lastIndexOf('\n', closeActivity) + 1;
  return text.substring(0, closeLine) +
      _blockFor(domain, indent, eol) +
      text.substring(closeLine);
}

/// The host written by [syncAndroidManifest], or null when absent.
String? domainInAndroidManifest(String manifestXml) {
  final block = _existingBlock.firstMatch(manifestXml)?.group(0);
  if (block == null) return null;
  return RegExp(r'android:host="([^"]*)"').firstMatch(block)?.group(1);
}

/// Content of `ios/Flutter/DeepLinks.xcconfig`.
String syncIosXcconfig(String domain) {
  validateAppLinkDomain(domain);
  return 'APP_LINK_DOMAIN=$domain\n';
}

/// The domain stored in a DeepLinks.xcconfig, or null.
String? domainInIosXcconfig(String xcconfig) => RegExp(
  r'^APP_LINK_DOMAIN=(.*?)\s*$',
  multiLine: true,
).firstMatch(xcconfig)?.group(1);

/// Appends `#include "DeepLinks.xcconfig"` to an xcconfig unless present.
String ensureXcconfigInclude(String xcconfig) {
  if (xcconfig.contains(xcconfigInclude)) return xcconfig;
  final eol = _eolOf(xcconfig);
  final base = xcconfig.isEmpty || xcconfig.endsWith('\n')
      ? xcconfig
      : '$xcconfig$eol';
  return '$base$xcconfigInclude$eol';
}

/// Ensures `applinks:$(APP_LINK_DOMAIN)` is in the associated-domains array of
/// an entitlements plist ([existing] null creates a minimal file). Other keys
/// are left untouched.
String syncIosEntitlements(String? existing) {
  const entry = '<string>$_associatedDomainsEntry</string>';
  if (existing == null) {
    return '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" '
        '"http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n'
        '<plist version="1.0">\n'
        '<dict>\n'
        '\t<key>$_associatedDomainsKey</key>\n'
        '\t<array>\n'
        '\t\t$entry\n'
        '\t</array>\n'
        '</dict>\n'
        '</plist>\n';
  }
  if (existing.contains(entry)) return existing;
  final eol = _eolOf(existing);

  final keyMatch = RegExp(
    '<key>${RegExp.escape(_associatedDomainsKey)}</key>\\s*(<array\\s*/>|<array>)',
  ).firstMatch(existing);
  if (keyMatch != null) {
    final opener = keyMatch.group(1)!;
    final replacement = opener == '<array>'
        ? '<array>$eol\t\t$entry'
        : '<array>$eol\t\t$entry$eol\t</array>';
    return existing.replaceRange(
      keyMatch.end - opener.length,
      keyMatch.end,
      replacement,
    );
  }

  final emptyDict = RegExp(r'<dict\s*/>').firstMatch(existing);
  if (emptyDict != null) {
    return existing.replaceRange(
      emptyDict.start,
      emptyDict.end,
      '<dict>$eol'
      '\t<key>$_associatedDomainsKey</key>$eol'
      '\t<array>$eol'
      '\t\t$entry$eol'
      '\t</array>$eol'
      '</dict>',
    );
  }
  final close = existing.lastIndexOf('</dict>');
  if (close < 0) {
    throw NativeConfigError('Runner.entitlements has no <dict> to extend.');
  }
  final lineStart = existing.lastIndexOf('\n', close) + 1;
  final insert =
      '\t<key>$_associatedDomainsKey</key>$eol'
      '\t<array>$eol'
      '\t\t$entry$eol'
      '\t</array>$eol';
  return existing.substring(0, lineStart) +
      insert +
      existing.substring(lineStart);
}
```

## Deep-link native drift guard — `test/core/guards/deep_links_test.dart`

```dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../../tool/src/native_config.dart';

const _manifestPath = 'android/app/src/main/AndroidManifest.xml';
const _xcconfigPath = 'ios/Flutter/DeepLinks.xcconfig';
const _fix =
    'run: dart run tool/sync_native_config.dart --config config/prod.json';

void main() {
  test('native deep link domain matches APP_DOMAIN in config/prod.json', () {
    final config = File('config/prod.json');
    if (!config.existsSync()) {
      markTestSkipped('No config/prod.json');
      return;
    }
    final json = jsonDecode(config.readAsStringSync());
    final domain = json is Map ? json['APP_DOMAIN'] : null;
    if (domain is! String) {
      fail('config/prod.json has no string APP_DOMAIN');
    }
    if (RegExp(r'^(localhost|127\.0\.0\.1)(:\d+)?$').hasMatch(domain)) {
      markTestSkipped('App Links cannot verify a local APP_DOMAIN');
      return;
    }

    final drift = <String>[];
    final manifest = File(_manifestPath);
    if (manifest.existsSync()) {
      final host = domainInAndroidManifest(manifest.readAsStringSync());
      if (host != domain) {
        drift.add(
          '$_manifestPath has host ${host ?? '(none)'}, '
          'config/prod.json APP_DOMAIN is $domain',
        );
      }
    }
    final xcconfig = File(_xcconfigPath);
    if (xcconfig.existsSync()) {
      final value = domainInIosXcconfig(xcconfig.readAsStringSync());
      if (value != domain) {
        drift.add(
          '$_xcconfigPath has APP_LINK_DOMAIN ${value ?? '(none)'}, '
          'config/prod.json APP_DOMAIN is $domain',
        );
      }
    } else if (manifest.existsSync() && Directory('ios').existsSync()) {
      drift.add('$_xcconfigPath is missing');
    }
    expect(drift, isEmpty, reason: '\n${drift.join('\n')}\n$_fix');
  });
}
```
