# Architecture Guards & Contract Lock Skeletons (R2, R3, R4, R5, R9, R10, R13, R15)

Automated tests in 	est/core/guards/ and the deterministic OpenAPI lock CLI in 	ool/contract_lock.dart. Installed in every project during /setup-project so lutter test enforces architectural boundaries automatically (analogous to ArchitectureTest.php in laravel-react-ai-kit).

---
## Guard helpers — `test/core/guards/guard_support.dart`

```dart
import 'dart:io';

/// A line containing this marker is skipped by the URL guard.
const allowUrlMarker = '// ai-kit:allow-url';

/// One `import`/`export` directive: 1-based [line] and the [path] it points
/// to, normalized to a lib-relative path (`lib/features/b/b.dart`) for project
/// files. `dart:` and other packages' imports are kept as written.
typedef ImportRef = ({int line, String path});

/// Forward-slash path of [f] relative to the project root.
String relPath(File f) => f.path.replaceAll('\\', '/');

/// Every project `.dart` file under [dir], sorted by path. Generated code
/// (`*.g.dart`, `*.freezed.dart`, `lib/core/l10n/generated/**`) is skipped.
Iterable<File> projectDartFiles(String dir) {
  final root = Directory(dir);
  if (!root.existsSync()) return const <File>[];
  final files =
      root
          .listSync(recursive: true, followLinks: false)
          .whereType<File>()
          .where((f) {
            final p = relPath(f);
            return p.endsWith('.dart') &&
                !p.endsWith('.g.dart') &&
                !p.endsWith('.freezed.dart') &&
                !p.contains('lib/core/l10n/generated/');
          })
          .toList()
        ..sort((a, b) => relPath(a).compareTo(relPath(b)));
  return files;
}

/// The project's package name, from `name:` in pubspec.yaml.
String projectPackage() {
  final text = File('pubspec.yaml').readAsStringSync();
  final m = RegExp(r'^name:\s*(\S+)', multiLine: true).firstMatch(text);
  if (m == null) throw StateError('pubspec.yaml has no name:');
  return m.group(1)!;
}

final _directive = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''');

/// Imports and exports of [f] with their line numbers.
List<ImportRef> importRefsOf(File f) {
  final pkg = projectPackage();
  final dir = relPath(f).contains('/')
      ? relPath(f).substring(0, relPath(f).lastIndexOf('/') + 1)
      : '';
  final refs = <ImportRef>[];
  final lines = f.readAsLinesSync();
  for (var i = 0; i < lines.length; i++) {
    final m = _directive.firstMatch(lines[i]);
    if (m == null) continue;
    final spec = m.group(1)!;
    final String path;
    if (spec.startsWith('package:$pkg/')) {
      path = 'lib/${spec.substring('package:$pkg/'.length)}';
    } else if (spec.contains(':')) {
      path = spec;
    } else {
      path = Uri.parse('file:///$dir').resolve(spec).path.substring(1);
    }
    refs.add((line: i + 1, path: path));
  }
  return refs;
}

/// Import and export targets of [f], normalized (see [ImportRef]).
List<String> importsOf(File f) => [for (final r in importRefsOf(f)) r.path];
```

## No hardcoded URLs or APP_DOMAIN literals — `test/core/guards/no_hardcoded_urls_test.dart` (R13)

```dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'guard_support.dart';

const _allowedDir = 'lib/core/config/';

/// APP_DOMAIN values of the real (non-example) config files.
Set<String> _realDomains() {
  final dir = Directory('config');
  if (!dir.existsSync()) return <String>{};
  final domains = <String>{};
  for (final f in dir.listSync().whereType<File>()) {
    final name = relPath(f);
    if (!name.endsWith('.json') || name.endsWith('.example.json')) continue;
    final json = jsonDecode(f.readAsStringSync());
    final value = json is Map ? json['APP_DOMAIN'] : null;
    if (value is String &&
        value.isNotEmpty &&
        !value.startsWith('localhost') &&
        !value.startsWith('127.0.0.1') &&
        !value.startsWith('10.0.2.2')) {
      domains.add(value);
    }
  }
  return domains;
}

void main() {
  final files = projectDartFiles(
    'lib',
  ).where((f) => !relPath(f).startsWith(_allowedDir)).toList();

  test('no URL literals outside lib/core/config', () {
    final violations = <String>[];
    for (final f in files) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].contains(allowUrlMarker)) continue;
        if (RegExp('https?://').hasMatch(lines[i])) {
          violations.add(
            '${relPath(f)}:${i + 1} - URL outside lib/core/config '
            '(use AppConfig / ExternalUrls)',
          );
        }
      }
    }
    expect(violations, isEmpty, reason: '\n${violations.join('\n')}');
  });

  test('no APP_DOMAIN value as a string literal outside lib/core/config', () {
    final violations = <String>[];
    for (final domain in _realDomains()) {
      final literal = RegExp(
        '[\'"][^\'"]*${RegExp.escape(domain)}[^\'"]*[\'"]',
      );
      for (final f in files) {
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (lines[i].contains(allowUrlMarker)) continue;
          if (literal.hasMatch(lines[i])) {
            violations.add(
              '${relPath(f)}:${i + 1} - APP_DOMAIN value "$domain" '
              'hard-coded in a string literal',
            );
          }
        }
      }
    }
    expect(violations, isEmpty, reason: '\n${violations.join('\n')}');
  });
}
```

## Layer import boundaries — `test/core/guards/layer_imports_test.dart` (R3, R4)

```dart
import 'package:flutter_test/flutter_test.dart';

import 'guard_support.dart';

final _presentationOrDomain = RegExp(
  r'^lib/features/[^/]+/(presentation|domain)/',
);
final _domain = RegExp(r'^lib/features/[^/]+/domain/');
final _dataOrPresentation = RegExp(r'^lib/features/[^/]+/(data|presentation)/');

void main() {
  test('presentation and domain never import dio or core/network', () {
    final violations = <String>[];
    for (final f in projectDartFiles('lib')) {
      if (!_presentationOrDomain.hasMatch(relPath(f))) continue;
      for (final r in importRefsOf(f)) {
        if (r.path.startsWith('package:dio/') ||
            r.path.startsWith('lib/core/network/')) {
          violations.add(
            '${relPath(f)}:${r.line} - imports ${r.path} '
            '(network access belongs in data/)',
          );
        }
      }
    }
    expect(violations, isEmpty, reason: '\n${violations.join('\n')}');
  });

  test('domain never imports flutter, data or presentation', () {
    final violations = <String>[];
    for (final f in projectDartFiles('lib')) {
      if (!_domain.hasMatch(relPath(f))) continue;
      for (final r in importRefsOf(f)) {
        if (r.path.startsWith('package:flutter/') ||
            _dataOrPresentation.hasMatch(r.path)) {
          violations.add(
            '${relPath(f)}:${r.line} - domain imports ${r.path} '
            '(domain is pure Dart)',
          );
        }
      }
    }
    expect(violations, isEmpty, reason: '\n${violations.join('\n')}');
  });
}
```

## Cross-feature public surface — `test/core/guards/feature_boundaries_test.dart` (R5)

```dart
import 'package:flutter_test/flutter_test.dart';

import 'guard_support.dart';

final _feature = RegExp(r'^lib/features/([^/]+)/');

void main() {
  test('features only import each other through <feature>/<feature>.dart', () {
    final violations = <String>[];
    for (final f in projectDartFiles('lib/features')) {
      final own = _feature.firstMatch(relPath(f))?.group(1);
      if (own == null) continue;
      for (final r in importRefsOf(f)) {
        final other = _feature.firstMatch(r.path)?.group(1);
        if (other == null || other == own) continue;
        if (r.path != 'lib/features/$other/$other.dart') {
          violations.add(
            '${relPath(f)}:${r.line} - imports ${r.path} '
            '(use lib/features/$other/$other.dart)',
          );
        }
      }
    }
    expect(violations, isEmpty, reason: '\n${violations.join('\n')}');
  });
}
```

## Config key parity & no APP_DOMAIN duplication — `test/core/guards/config_keys_test.dart` (R13, R15)

```dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'guard_support.dart';

const _reservedKeys = <String>{
  'FLAVOR',
  'APP_SCHEME',
  'APP_DOMAIN',
  'SENTRY_DSN',
  'CERT_PINS',
};

List<File> _configFiles() {
  final dir = Directory('config');
  return (dir.existsSync() ? dir.listSync().whereType<File>() : <File>[])
      .where((f) => relPath(f).endsWith('.json'))
      .toList()
    ..sort((a, b) => relPath(a).compareTo(relPath(b)));
}

void main() {
  test('every config/*.json has the same keys in the same order', () {
    final files = _configFiles();
    if (files.length < 2) return;

    final keys = <String, List<String>>{
      for (final f in files)
        relPath(f): (jsonDecode(f.readAsStringSync()) as Map<String, dynamic>)
            .keys
            .toList(),
    };
    final reference = keys.entries.first;
    final violations = <String>[
      for (final e in keys.entries.skip(1))
        if (e.value.join('\u0000') != reference.value.join('\u0000'))
          '${e.key}:1 - keys [${e.value.join(', ')}] differ from '
              '${reference.key} [${reference.value.join(', ')}]',
    ];
    expect(violations, isEmpty, reason: '\n${violations.join('\n')}');
  });

  test('external URL keys do not duplicate APP_DOMAIN', () {
    final violations = <String>[];
    for (final f in _configFiles()) {
      final path = relPath(f);
      if (path.endsWith('.example.json')) continue;
      final map = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      final domain = (map['APP_DOMAIN'] as String? ?? '').trim().toLowerCase();
      if (domain.isEmpty ||
          domain.startsWith('localhost') ||
          domain.startsWith('127.0.0.1') ||
          domain.startsWith('10.0.2.2')) {
        continue;
      }
      for (final entry in map.entries) {
        if (_reservedKeys.contains(entry.key)) continue;
        final value = (entry.value as String? ?? '').trim();
        if (value.isEmpty) continue;
        final parsed = Uri.tryParse(value);
        final duplicates = parsed != null && parsed.hasAuthority
            ? parsed.authority.toLowerCase() == domain
            : value.toLowerCase().contains(domain);
        if (duplicates) {
          violations.add(
            '$path:1 - external key ${entry.key} points to APP_DOMAIN '
            '"$domain" (derive from AppConfig.websiteUrl.resolve(...) instead)',
          );
        }
      }
    }
    expect(violations, isEmpty, reason: '\n${violations.join('\n')}');
  });
}
```

## Contract lock guard — `test/core/guards/contract_lock_test.dart` (R10)

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../../tool/src/contract_fingerprint.dart';

void main() {
  test('docs/api/contract.lock.json matches docs/api/contract.yaml', () {
    final contract = File('docs/api/contract.yaml');
    if (!contract.existsSync()) {
      markTestSkipped('No docs/api/contract.yaml');
      return;
    }
    final lock = File('docs/api/contract.lock.json');
    final expected = encodeLock(
      fingerprintContract(contract.readAsStringSync()),
    );
    final actual = lock.existsSync()
        ? normalizeLineEndings(lock.readAsStringSync())
        : '';
    expect(
      actual,
      expected,
      reason:
          'docs/api/contract.lock.json is out of date or missing - '
          'run: dart run tool/contract_lock.dart',
    );
  });
}
```

## Contract lock CLI — `tool/contract_lock.dart` (R10)

```dart
import 'dart:convert';
import 'dart:io';

import 'src/contract_fingerprint.dart';

const _contractPath = 'docs/api/contract.yaml';
const _lockPath = 'docs/api/contract.lock.json';

/// `dart run tool/contract_lock.dart [--check | --diff]`
///
/// Writes (default), verifies (`--check`) or diffs (`--diff`) the contract
/// lock. Paths are relative to the current directory (the project root).
Future<void> main(List<String> args) async {
  final check = args.contains('--check');
  final diff = args.contains('--diff');
  if (args.any((a) => a != '--check' && a != '--diff') || (check && diff)) {
    stderr.writeln(
      'usage: dart run tool/contract_lock.dart [--check | --diff]',
    );
    exit(2);
  }
  final contract = File(_contractPath);
  if (!contract.existsSync()) {
    stderr.writeln('$_contractPath not found - nothing to lock.');
    exit(2);
  }
  final Map<String, Object?> lock;
  try {
    lock = fingerprintContract(contract.readAsStringSync());
  } on ContractError catch (e) {
    stderr.writeln(e.message);
    exit(2);
  }
  final lockFile = File(_lockPath);
  final existing = lockFile.existsSync() ? lockFile.readAsStringSync() : null;
  final encoded = encodeLock(lock);

  if (diff) {
    final old = existing == null ? <String, Object?>{} : _decode(existing);
    stdout.writeln(diffLocks(old, lock).toReport());
    return;
  }
  if (check) {
    if (existing == null || normalizeLineEndings(existing) != encoded) {
      stderr.writeln(
        'contract.lock.json is out of date — run: dart run tool/contract_lock.dart',
      );
      exit(1);
    }
    stdout.writeln('contract.lock.json is up to date.');
    return;
  }
  lockFile.parent.createSync(recursive: true);
  lockFile.writeAsStringSync(encoded);
  stdout.writeln('Wrote $_lockPath');
}

Map<String, Object?> _decode(String text) {
  try {
    return (jsonDecode(text) as Map).cast<String, Object?>();
  } on Object {
    stderr.writeln('$_lockPath is not valid JSON.');
    exit(2);
  }
}
```

## Contract fingerprint & diff engine — `tool/src/contract_fingerprint.dart` (R10)

```dart
import 'dart:convert';

import 'package:yaml/yaml.dart';

/// Raised when the contract cannot be fingerprinted (dangling or non-local
/// `$ref`, malformed document).
final class ContractError implements Exception {
  ContractError(this.message);

  final String message;

  @override
  String toString() => 'ContractError: $message';
}

const _methods = ['get', 'put', 'post', 'delete', 'patch', 'head', 'options'];
const _lockVersion = 1;

/// Deterministic fingerprint of every endpoint in an OpenAPI 3.x document.
///
/// Shape: `{"version": 1, "endpoints": {"GET /x": {operationId, params,
/// request, responses}}}`. Every list is sorted, so YAML key order is
/// irrelevant. Throws [ContractError] for a `$ref` that cannot be resolved.
Map<String, Object?> fingerprintContract(String yamlSource) {
  final Object? doc;
  try {
    doc = _plain(loadYaml(yamlSource));
  } on YamlException catch (e) {
    throw ContractError('contract.yaml is not valid YAML: ${e.message}');
  }
  if (doc is! Map<String, Object?>) {
    throw ContractError('contract.yaml must be an OpenAPI mapping');
  }
  final printer = _Fingerprinter(doc);
  final paths = doc['paths'];
  final endpoints = <String, Object?>{};
  if (paths is Map<String, Object?>) {
    for (final path in paths.keys) {
      final item = printer.resolve(paths[path]);
      if (item is! Map<String, Object?>) continue;
      for (final method in _methods) {
        final op = item[method];
        if (op is! Map<String, Object?>) continue;
        endpoints['${method.toUpperCase()} $path'] = printer.endpoint(item, op);
      }
    }
  }
  return {'version': _lockVersion, 'endpoints': endpoints};
}

/// Deep-converts YAML nodes into plain maps (string keys), lists and scalars.
Object? _plain(Object? node) {
  if (node is Map) {
    return <String, Object?>{
      for (final e in node.entries) '${e.key}': _plain(e.value),
    };
  }
  if (node is List) return [for (final v in node) _plain(v)];
  return node;
}

/// Types a schema node resolves to, after merging `allOf`.
final class _Shape {
  String? type;
  var nullable = false;
  final properties = <String, Object?>{};
  final required = <String>{};
  Object? items;
  List<Object?> oneOf = const [];
}

final class _Fingerprinter {
  _Fingerprinter(this.doc);

  final Map<String, Object?> doc;

  static final _localRef = RegExp(
    r'^#/components/(schemas|parameters|requestBodies|responses)/([^/]+)$',
  );

  /// Follows a local `$ref` (repeatedly); other nodes are returned as is.
  Object? resolve(Object? node) {
    var current = node;
    final seen = <String>{};
    while (current is Map<String, Object?> && current[r'$ref'] != null) {
      final ref = '${current[r'$ref']}';
      if (!seen.add(ref)) throw ContractError('Circular \$ref chain at $ref');
      current = _lookup(ref);
    }
    return current;
  }

  Object? _lookup(String ref) {
    final m = _localRef.firstMatch(ref);
    if (m == null) {
      throw ContractError(
        'Unsupported \$ref "$ref" (only #/components/'
        'schemas|parameters|requestBodies|responses/Name is supported)',
      );
    }
    final components = doc['components'];
    final group = components is Map<String, Object?> ? components[m[1]] : null;
    final target = group is Map<String, Object?> ? group[m[2]] : null;
    if (target == null) {
      throw ContractError('Unresolved \$ref "$ref": ${m[2]} is not defined');
    }
    return target;
  }

  String _refName(String ref) => ref.substring(ref.lastIndexOf('/') + 1);

  Map<String, Object?> endpoint(
    Map<String, Object?> pathItem,
    Map<String, Object?> op,
  ) {
    final responses = <String, Object?>{};
    final raw = op['responses'];
    if (raw is Map<String, Object?>) {
      for (final code in raw.keys) {
        final resp = resolve(raw[code]);
        responses[code] = _bodyLines(resp is Map<String, Object?> ? resp : {});
      }
    }
    final body = resolve(op['requestBody']);
    return {
      'operationId': op['operationId'],
      'params': _params(pathItem['parameters'], op['parameters']),
      'request': _bodyLines(body is Map<String, Object?> ? body : {}),
      'responses': responses,
    };
  }

  List<String> _params(Object? pathLevel, Object? opLevel) {
    final merged = <String, Map<String, Object?>>{};
    for (final list in [pathLevel, opLevel]) {
      if (list is! List) continue;
      for (final p in list) {
        final param = resolve(p);
        if (param is! Map<String, Object?>) continue;
        merged['${param['in']} ${param['name']}'] = param;
      }
    }
    final lines = <String>[];
    for (final e in merged.entries) {
      final param = e.value;
      final isRequired = param['required'] == true || param['in'] == 'path';
      final schema = param['schema'];
      final type = schema == null ? 'any' : _typeLabel(schema, const []);
      lines.add('${e.key}:$type${isRequired ? '!' : ''}');
    }
    return lines..sort();
  }

  /// Field lines for the JSON (else first, by name) media type of [holder].
  List<String> _bodyLines(Map<String, Object?> holder) {
    final content = holder['content'];
    if (content is! Map<String, Object?> || content.isEmpty) return [];
    final key = content.containsKey('application/json')
        ? 'application/json'
        : (content.keys.toList()..sort()).first;
    final media = content[key];
    final schema = media is Map<String, Object?> ? media['schema'] : null;
    if (schema == null) return [];
    final out = <String>{};
    _walk(schema, '', false, const [], out);
    return out.toList()..sort();
  }

  /// Merges `allOf` members (and the node itself) into one [_Shape].
  _Shape _shape(Object? node, List<String> refStack) {
    final shape = _Shape();
    _merge(shape, node, refStack);
    return shape;
  }

  void _merge(_Shape shape, Object? node, List<String> refStack) {
    var stack = refStack;
    if (node is Map<String, Object?> && node[r'$ref'] != null) {
      final name = _refName('${node[r'$ref']}');
      if (refStack.contains(name)) return;
      stack = [...refStack, name];
    }
    final schema = resolve(node);
    if (schema is! Map<String, Object?>) return;
    final all = schema['allOf'];
    if (all is List) {
      for (final part in all) {
        _merge(shape, part, stack);
      }
    }
    final type = schema['type'];
    if (type is String) {
      shape.type ??= type;
      if (schema['nullable'] == true) shape.nullable = true;
    } else if (type is List) {
      final names = [for (final t in type) '$t'];
      if (names.contains('null')) shape.nullable = true;
      final real = names.where((t) => t != 'null').toList()..sort();
      if (real.isNotEmpty) shape.type ??= real.join('|');
    }
    final props = schema['properties'];
    if (props is Map<String, Object?>) shape.properties.addAll(props);
    final req = schema['required'];
    if (req is List) shape.required.addAll([for (final r in req) '$r']);
    shape.items ??= schema['items'];
    final alt = schema['oneOf'] ?? schema['anyOf'];
    if (alt is List) shape.oneOf = alt;
  }

  String _suffix(_Shape shape) => shape.nullable ? '?' : '';

  /// The type label (`integer`, `string?`, ...) of a schema node.
  String _typeLabel(Object? node, List<String> refStack) {
    final shape = _shape(node, refStack);
    return '${_kind(shape)}${_suffix(shape)}';
  }

  String _kind(_Shape shape) =>
      shape.type ??
      (shape.properties.isNotEmpty
          ? 'object'
          : (shape.items != null ? 'array' : 'any'));

  String _altName(Object? alt) {
    resolve(alt); // a dangling or non-local \$ref must not pass silently
    if (alt is Map<String, Object?> && alt[r'$ref'] != null) {
      return _refName('${alt[r'$ref']}');
    }
    return _kind(_shape(alt, const []));
  }

  void _walk(
    Object? node,
    String path,
    bool isRequired,
    List<String> refStack,
    Set<String> out,
  ) {
    final bang = isRequired ? '!' : '';
    var stack = refStack;
    if (node is Map<String, Object?> && node[r'$ref'] != null) {
      final name = _refName('${node[r'$ref']}');
      resolve(node); // validates the reference
      if (refStack.contains(name)) {
        out.add('$path:<recursive $name>$bang');
        return;
      }
      stack = [...refStack, name];
    }
    final shape = _shape(node, refStack);
    if (shape.oneOf.isNotEmpty) {
      final names = {for (final a in shape.oneOf) _altName(a)}.toList()..sort();
      out.add('$path:oneOf(${names.join('|')})${_suffix(shape)}$bang');
      return;
    }
    final kind = _kind(shape);
    if (kind == 'array' && shape.items != null) {
      // The array has no line of its own: its item line carries the array's
      // requiredness (`tags[]:string!`, `data.items[]:object!`).
      _walk(shape.items, '$path[]', isRequired, stack, out);
      return;
    }
    if (path.isNotEmpty || shape.properties.isEmpty) {
      if (!(path.isEmpty && kind == 'object')) {
        out.add('$path:$kind${_suffix(shape)}$bang');
      }
    }
    for (final name in shape.properties.keys) {
      _walk(
        shape.properties[name],
        path.isEmpty ? name : '$path.$name',
        shape.required.contains(name),
        stack,
        out,
      );
    }
  }
}

/// [text] with CRLF line endings turned into LF (a lock checked out with
/// `core.autocrlf` must not count as drift).
String normalizeLineEndings(String text) => text.replaceAll('\r\n', '\n');

/// Canonical JSON text of [lock]: keys sorted at every level, two-space
/// indent, trailing newline.
String encodeLock(Map<String, Object?> lock) =>
    '${const JsonEncoder.withIndent('  ').convert(_sorted(lock))}\n';

Object? _sorted(Object? v) {
  if (v is Map) {
    final keys = v.keys.map((k) => '$k').toList()..sort();
    return {for (final k in keys) k: _sorted(v[k])};
  }
  if (v is List) return [for (final e in v) _sorted(e)];
  return v;
}

/// Differences between two locks.
final class ContractDiff {
  ContractDiff({
    required this.added,
    required this.removed,
    required this.changed,
  });

  final List<String> added;
  final List<String> removed;

  /// Endpoint key to its `+ line` / `- line` items (already prefixed).
  final Map<String, List<String>> changed;

  bool get isEmpty => added.isEmpty && removed.isEmpty && changed.isEmpty;

  String toReport() {
    if (isEmpty) return 'No contract changes.';
    final lines = <String>[
      for (final a in added) '+ $a',
      for (final r in removed) '- $r',
      for (final e in changed.entries) ...['~ ${e.key}', ...e.value],
    ];
    return lines.join('\n');
  }
}

/// Compares two locks endpoint by endpoint.
ContractDiff diffLocks(
  Map<String, Object?> oldLock,
  Map<String, Object?> newLock,
) {
  final a = _endpointsOf(oldLock);
  final b = _endpointsOf(newLock);
  final added = (b.keys.where((k) => !a.containsKey(k)).toList())..sort();
  final removed = (a.keys.where((k) => !b.containsKey(k)).toList())..sort();
  final changed = <String, List<String>>{};
  for (final key in (a.keys.where(b.containsKey).toList())..sort()) {
    final before = _flatten(a[key]);
    final after = _flatten(b[key]);
    final gone = before.where((l) => !after.contains(l)).toList()..sort();
    final fresh = after.where((l) => !before.contains(l)).toList()..sort();
    if (gone.isEmpty && fresh.isEmpty) continue;
    changed[key] = [
      for (final l in gone) '  - $l',
      for (final l in fresh) '  + $l',
    ];
  }
  return ContractDiff(added: added, removed: removed, changed: changed);
}

Map<String, Object?> _endpointsOf(Map<String, Object?> lock) {
  final e = lock['endpoints'];
  return e is Map ? {for (final x in e.entries) '${x.key}': x.value} : {};
}

/// One self-describing line per fact of an endpoint entry.
List<String> _flatten(Object? entry) {
  if (entry is! Map) return const [];
  final out = <String>[];
  final id = entry['operationId'];
  if (id != null) out.add('operationId: $id');
  for (final p in (entry['params'] as List? ?? const [])) {
    out.add('param: $p');
  }
  for (final r in (entry['request'] as List? ?? const [])) {
    out.add('request: $r');
  }
  final responses = entry['responses'];
  if (responses is Map) {
    for (final code in responses.keys) {
      final lines = responses[code];
      if (lines is List && lines.isEmpty) out.add('response $code: (no body)');
      for (final l in (lines as List? ?? const [])) {
        out.add('response $code: $l');
      }
    }
  }
  return out;
}
```
