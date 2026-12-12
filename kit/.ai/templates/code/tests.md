# Code skeleton: tests

Mirror `lib/` under `test/`. Mock with `mocktail`; use JSON copied from the contract's examples, never invented payloads. Replace `my_app` with the package name.

```
test/
├── support/fake_http_adapter.dart
└── features/orders/
    ├── data/order_repository_impl_test.dart
    ├── domain/order_test.dart
    └── presentation/
        ├── orders_providers_test.dart
        └── orders_screen_test.dart
```

## 1. Support: a fake HTTP adapter

Drives a real `ApiClient` + `EnvelopeAdapter` without a network, so the repository test also covers decoding and envelope handling.

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:my_app/core/api/api_client.dart';
import 'package:my_app/core/api/envelope_adapter.dart';
import 'package:my_app/core/api/envelope_spec.dart';
import 'package:my_app/core/network/dio_factory.dart';

class FakeHttpAdapter implements HttpClientAdapter {
  FakeHttpAdapter({this.status = 200, this.body = const <String, Object?>{}});

  final int status;
  final Object body;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// An [ApiClient] on top of [fake], using [spec] (default: laravel-kit).
ApiClient fakeApiClient(
  FakeHttpAdapter fake, {
  EnvelopeSpec spec = EnvelopeSpec.laravelKit,
}) {
  final dio = createDio(baseUrl: Uri.parse('https://example.test/api'))
    ..httpClientAdapter = fake;
  return ApiClient(dio: dio, adapter: EnvelopeAdapter(spec));
}
```

Use the project's own `mainEnvelopeSpec` (`lib/core/api/providers/main_spec.dart`) instead of the preset when the project's API is not `laravel-kit`.

## 2. Repository test

Covers: request path/query, DTO → domain mapping, one failure type that matters.

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/api/api_failure.dart';
import 'package:my_app/features/orders/data/order_repository_impl.dart';

import '../../../support/fake_http_adapter.dart';

void main() {
  test('list maps the contract example to domain models', () async {
    final fake = FakeHttpAdapter(
      body: {
        'status': true,
        'code': 200,
        'msg': 'OK',
        'data': {
          'items': [
            {'id': 1, 'number': 'A-1', 'total_minor': 1500, 'note': null},
          ],
          'pagination': {
            'current_page': 1,
            'last_page': 1,
            'per_page': 15,
            'total': 1,
          },
        },
      },
    );
    final repo = ApiOrderRepository(fakeApiClient(fake));

    final page = await repo.list();

    expect(fake.requests.single.path, 'orders');
    expect(page.items.single.number, 'A-1');
    expect(page.total, 1);
  });

  test('create surfaces validation errors as ValidationFailure', () async {
    final fake = FakeHttpAdapter(
      status: 422,
      body: {
        'status': false,
        'code': 422,
        'msg': 'Invalid',
        'data': {
          'errors': {
            'note': ['Too long'],
          },
        },
      },
    );
    final repo = ApiOrderRepository(fakeApiClient(fake));

    await expectLater(
      repo.create(note: 'x'),
      throwsA(
        isA<ValidationFailure>().having(
          (f) => f.errorsFor('note'),
          'note errors',
          ['Too long'],
        ),
      ),
    );
  });
}
```

## 3. Domain test (pure Dart)

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/orders/domain/order.dart';

void main() {
  test('an order with a zero total is free', () {
    const order = Order(id: 1, number: 'A-1', totalMinor: 0);
    expect(order.isFree, isTrue);
  });
}
```

## 4. Provider test (`ProviderContainer` + overrides)

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_app/core/api/paginated.dart';
import 'package:my_app/features/orders/data/order_repository_provider.dart';
import 'package:my_app/features/orders/domain/order.dart';
import 'package:my_app/features/orders/domain/order_repository.dart';
import 'package:my_app/features/orders/presentation/orders_providers.dart';

class MockOrderRepository extends Mock implements OrderRepository {}

void main() {
  late MockOrderRepository repo;
  late ProviderContainer container;

  setUp(() {
    repo = MockOrderRepository();
    container = ProviderContainer(
      overrides: [orderRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
  });

  test('submit creates the order and refreshes the list', () async {
    const created = Order(id: 2, number: 'A-2', totalMinor: 100);
    when(() => repo.create(note: any(named: 'note')))
        .thenAnswer((_) async => created);
    when(() => repo.list(page: any(named: 'page'))).thenAnswer(
      (_) async => Paginated<Order>(
        items: const [],
        currentPage: 1,
        lastPage: 1,
        perPage: 15,
        total: 0,
      ),
    );

    await container.read(createOrderProvider.notifier).submit(note: 'hi');

    expect(container.read(createOrderProvider).value, created);
    verify(() => repo.create(note: 'hi')).called(1);
  });
}
```

## 5. Screen (widget) test

Cover loading, error with retry, empty and data. Override the provider with a fixed `AsyncValue`/future; do not hit a repository.

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/api/api_failure.dart';
import 'package:my_app/core/api/paginated.dart';
import 'package:my_app/core/l10n/generated/app_localizations.dart';
import 'package:my_app/features/orders/domain/order.dart';
import 'package:my_app/features/orders/presentation/orders_providers.dart';
import 'package:my_app/features/orders/presentation/orders_screen.dart';

Widget _host(List<Override> overrides) => ProviderScope(
  overrides: overrides,
  child: const MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: Locale('en'),
    home: OrdersScreen(),
  ),
);

Paginated<Order> _page(List<Order> items) => Paginated<Order>(
  items: items,
  currentPage: 1,
  lastPage: 1,
  perPage: 15,
  total: items.length,
);

void main() {
  testWidgets('shows a list of orders', (tester) async {
    await tester.pumpWidget(
      _host([
        orderListProvider.overrideWith(
          (ref) async => _page(const [
            Order(id: 1, number: 'A-1', totalMinor: 100),
          ]),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('A-1'), findsOneWidget);
  });

  testWidgets('shows the failure message and a retry button', (tester) async {
    await tester.pumpWidget(
      _host([
        orderListProvider.overrideWith(
          (ref) => throw const NetworkFailure(),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('shows the empty state', (tester) async {
    await tester.pumpWidget(
      _host([orderListProvider.overrideWith((ref) async => _page(const []))]),
    );
    await tester.pumpAndSettle();
    expect(find.text('No items yet.'), findsOneWidget);
  });
}
```

Loading is covered by pumping once without settling and expecting a `CircularProgressIndicator`.

## 6. What the core already guards

`flutter test test/core/guards` checks: no hard-coded URLs/domains, layer imports (no `dio`/`core/network` in `presentation/` or `domain/`, pure-Dart `domain/`), feature boundaries, config keys, the contract lock, and (deep links) the native domain. Do not duplicate these in feature tests.
