# Code skeleton: one feature (`orders`)

Skeleton for a feature that lists orders and creates one. Adapt names, fields and endpoints to **your contract** (R9); every line below is a pattern, not a prescription of fields.

- Replace `my_app` with the package name in `pubspec.yaml`.
- Feature names are `snake_case` business names. The layout is fixed (R2):

```
lib/features/orders/
├── data/
│   ├── order_dto.dart                  # json_serializable, matches contract schemas
│   ├── order_repository_impl.dart      # calls ApiClient
│   └── order_repository_provider.dart  # wires the impl to the main ApiClient
├── domain/
│   ├── order.dart                      # freezed model + business rules (pure Dart)
│   └── order_repository.dart           # interface
├── presentation/
│   ├── orders_providers.dart           # @riverpod providers / AsyncNotifier
│   └── orders_screen.dart              # screen using AsyncValueView
└── orders.dart                         # the only public surface (R5)
```

Run `dart run build_runner build --delete-conflicting-outputs` after creating annotated files, and `flutter gen-l10n` after editing ARB files. Never edit `*.g.dart` / `*.freezed.dart` (R23).

## 1. DTO (`data/order_dto.dart`)

One DTO per contract schema. `dynamic` is allowed here and only here (JSON decoding, R17).

```dart
import 'package:json_annotation/json_annotation.dart';

part 'order_dto.g.dart';

/// Contract schema `Order` (docs/api/contract.yaml).
@JsonSerializable(fieldRename: FieldRename.snake)
class OrderDto {
  const OrderDto({
    required this.id,
    required this.number,
    required this.totalMinor,
    this.note,
  });

  factory OrderDto.fromJson(Map<String, dynamic> json) =>
      _$OrderDtoFromJson(json);

  final int id;
  final String number;
  final int totalMinor;
  final String? note;

  Map<String, dynamic> toJson() => _$OrderDtoToJson(this);
}

/// Contract schema `CreateOrderRequest`. Request DTOs only need `toJson`.
@JsonSerializable(fieldRename: FieldRename.snake, includeIfNull: false)
class CreateOrderRequestDto {
  const CreateOrderRequestDto({this.note});

  final String? note;

  Map<String, dynamic> toJson() => _$CreateOrderRequestDtoToJson(this);
}
```

## 2. Domain model (`domain/order.dart`)

Pure Dart: no `flutter`, no `dio`, no DTOs (R4). Business rules live here.

```dart
import 'package:freezed_annotation/freezed_annotation.dart';

part 'order.freezed.dart';

@freezed
abstract class Order with _$Order {
  const factory Order({
    required int id,
    required String number,
    required int totalMinor,
    String? note,
  }) = _Order;

  const Order._();

  /// Example business rule, covered by a unit test (R24).
  bool get isFree => totalMinor == 0;
}
```

## 3. Repository interface (`domain/order_repository.dart`)

```dart
import 'package:my_app/core/api/paginated.dart';
import 'package:my_app/features/orders/domain/order.dart';

abstract interface class OrderRepository {
  Future<Paginated<Order>> list({int page = 1});
  Future<Order> get(int id);
  Future<Order> create({String? note});
}
```

`Paginated<T>` is pure Dart from the core, so the domain may use it. Failures are thrown as `ApiFailure` by the core; the repository does not catch them (R12).

## 4. Repository implementation (`data/order_repository_impl.dart`)

The operation reference goes in a comment directly above each method (R9). Use `ApiClient` only: `get`, `getPage`, `post`, `put`, `patch`, `delete`, each with a `decode` callback. Never `dio` directly.

```dart
import 'package:my_app/core/api/api_client.dart';
import 'package:my_app/core/api/paginated.dart';
import 'package:my_app/features/orders/data/order_dto.dart';
import 'package:my_app/features/orders/domain/order.dart';
import 'package:my_app/features/orders/domain/order_repository.dart';

final class ApiOrderRepository implements OrderRepository {
  const ApiOrderRepository(this._api);

  final ApiClient _api;

  // operationId: orders.index  (GET /orders)
  @override
  Future<Paginated<Order>> list({int page = 1}) async {
    final result = await _api.getPage<OrderDto>(
      '/orders',
      query: {'page': page},
      decodeItem: (json) => OrderDto.fromJson(json),
    );
    return result.map(_toDomain);
  }

  // operationId: orders.show  (GET /orders/{id})
  @override
  Future<Order> get(int id) async {
    final dto = await _api.get<OrderDto>(
      '/orders/$id',
      decode: (data) => OrderDto.fromJson(data as Map<String, dynamic>),
    );
    return _toDomain(dto);
  }

  // operationId: orders.store  (POST /orders)
  @override
  Future<Order> create({String? note}) async {
    final dto = await _api.post<OrderDto>(
      '/orders',
      body: CreateOrderRequestDto(note: note).toJson(),
      decode: (data) => OrderDto.fromJson(data as Map<String, dynamic>),
    );
    return _toDomain(dto);
  }

  Order _toDomain(OrderDto dto) => Order(
    id: dto.id,
    number: dto.number,
    totalMinor: dto.totalMinor,
    note: dto.note,
  );
}
```

Relative file URLs from the server (images, attachments) are resolved with `AppConfig.resolveStorage` (R13); never build URLs by hand.

## 5. Repository provider (`data/order_repository_provider.dart`)

```dart
import 'package:my_app/core/api/api_providers.dart';
import 'package:my_app/features/orders/data/order_repository_impl.dart';
import 'package:my_app/features/orders/domain/order_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'order_repository_provider.g.dart';

@Riverpod(keepAlive: true)
OrderRepository orderRepository(Ref ref) =>
    ApiOrderRepository(ref.watch(mainApiClientProvider));
```

`mainApiClientProvider` is the client of the main API provider (its envelope is `mainEnvelopeSpec` in `lib/core/api/providers/main_spec.dart`). A second API provider gets its own spec file and `ApiClient` provider (`PROJECT.md §8`).

## 6. Providers (`presentation/orders_providers.dart`)

Reads are function providers; every write is an `AsyncNotifier` method (R7). Screen state stays `autoDispose` (the generator default).

```dart
import 'package:my_app/core/api/paginated.dart';
import 'package:my_app/features/orders/data/order_repository_provider.dart';
import 'package:my_app/features/orders/domain/order.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'orders_providers.g.dart';

@riverpod
Future<Paginated<Order>> orderList(Ref ref) =>
    ref.watch(orderRepositoryProvider).list();

@riverpod
class CreateOrder extends _$CreateOrder {
  @override
  FutureOr<Order?> build() => null;

  Future<void> submit({String? note}) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(orderRepositoryProvider).create(note: note),
    );
    if (state.hasValue) ref.invalidate(orderListProvider);
  }
}
```

A `ValidationFailure` from `submit` carries `fieldErrors`; read it from `state.error` and show each message under its field (`errorsFor('note')`).

## 7. Screen (`presentation/orders_screen.dart`)

`AsyncValueView` renders loading, error (with retry), empty and data; errors are shown through `failureMessage` (R12). Every string comes from `AppLocalizations` (R18), and padding is directional.

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_app/core/api/paginated.dart';
import 'package:my_app/core/l10n/generated/app_localizations.dart';
import 'package:my_app/core/widgets/async_value_view.dart';
import 'package:my_app/features/orders/domain/order.dart';
import 'package:my_app/features/orders/presentation/orders_providers.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final orders = ref.watch(orderListProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.ordersTitle)),
      body: AsyncValueView<Paginated<Order>>(
        value: orders,
        onRetry: () => ref.invalidate(orderListProvider),
        isEmpty: (page) => page.items.isEmpty,
        data: (page) => ListView.separated(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
          itemCount: page.items.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final order = page.items[i];
            return ListTile(title: Text(order.number));
          },
        ),
      ),
    );
  }
}
```

Add the keys to **every** ARB file in `lib/core/l10n/arb/` (`app_en.arb`, `app_ar.arb`, …), then run `flutter gen-l10n`:

```json
"ordersTitle": "Orders"
```

## 8. Public surface and routes (`orders.dart`)

The feature's only public file (R5): other features import this, nothing else. It also exposes the feature's routes (R8).

```dart
import 'package:go_router/go_router.dart';
import 'package:my_app/features/orders/presentation/orders_screen.dart';

export 'domain/order.dart';

final List<RouteBase> ordersRoutes = [
  GoRoute(path: '/orders', builder: (context, state) => const OrdersScreen()),
];
```

Register it in `appRoutes` (`lib/app/router.dart`), the documented extension point (R27):

```dart
@Riverpod(keepAlive: true)
List<RouteBase> appRoutes(Ref ref) => [
  GoRoute(path: '/', builder: (context, state) => const HomePlaceholderScreen()),
  ...ordersRoutes,
];
```

Redirects (for example "signed-in users only") are `routerRedirectsProvider` hooks owned by the auth module — not logic inside the screen. Re-run `dart run build_runner build --delete-conflicting-outputs` after changing `router.dart`.

## 9. Tests

See `.ai/templates/code/tests.md`: repository (JSON from the contract examples), provider (`ProviderContainer` + overrides), and screen (loading, error, empty, data).
