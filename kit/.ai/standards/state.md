# State Standard (R7)

Riverpod with `riverpod_generator`. Providers are generated (`@riverpod`); run `dart run build_runner build --delete-conflicting-outputs` after changing them and never edit `*.g.dart` (R23).

## 1. Choosing the kind

| Need | Kind | Example |
|---|---|---|
| Read data (list, detail) | **Function provider** (`FutureProvider`-style) | `orderList` |
| Read data by id | **Function provider with a parameter** (generated family) | `orderDetail(id)` |
| Anything that writes (create, update, delete, submit) | **`AsyncNotifier` class** with a method | `CreateOrder.submit` |
| Local UI state (a tab, a toggle) | Widget state (`StatefulWidget`/hooks) or an `autoDispose` `Notifier` | |
| App-wide state (session, locale, config) | `keepAlive: true` provider — **not** screen state | `Session`, `AppLocale` |

Forbidden (R7): `StateProvider`, `StateNotifierProvider`, `ChangeNotifierProvider`, and hand-written `Provider(...)` declarations. Global (`keepAlive`) providers never hold the state of one screen: screen state is `autoDispose` (the generator default) or local to the widget.

## 2. Read: a function provider

```dart
part 'orders_providers.g.dart';

@riverpod
Future<Paginated<Order>> orderList(Ref ref) =>
    ref.watch(orderRepositoryProvider).list();
```

The repository provider is `keepAlive` (it holds no screen state). The read provider is `autoDispose`, so leaving the screen frees it and the next visit refetches.

## 3. Read by id: a family

```dart
@riverpod
Future<Order> orderDetail(Ref ref, int id) =>
    ref.watch(orderRepositoryProvider).get(id);
```

The generator turns the extra parameter into a family: `ref.watch(orderDetailProvider(id))`. Parameters must be simple values with `==` (ints, strings, freezed classes), never widgets or callbacks.

## 4. Write: an `AsyncNotifier`

```dart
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

- The screen calls `ref.read(createOrderProvider.notifier).submit(...)` in a callback and `ref.watch(createOrderProvider)` in `build` to show progress or the error.
- Failures stay in the state as `AsyncValue.error(ApiFailure)` (R12). A `ValidationFailure` carries `fieldErrors`; show them under the matching fields. Do not catch and swallow, and do not turn them into strings in the provider.
- After a successful write, `ref.invalidate(...)` the read providers it affects instead of patching their data by hand, unless a measured need says otherwise.

## 5. Rules of use

- `ref.watch` in `build` (providers and widgets); `ref.read` in callbacks and event handlers; `ref.listen` for side effects such as a snackbar. Never `ref.read` inside `build` for values that can change.
- Use `ref.mounted` / check `context.mounted` after an `await` before touching state or the widget tree.
- A provider returns domain models, not DTOs (R4) and not `Response` objects.
- Providers do not import `dio`, `core/network` or build UI. They are the only place a screen gets data from.
- Keep a provider's file next to its screen: `presentation/<feature>_providers.dart`.

## 6. Overrides in tests

Tests replace the repository (or the provider) through `ProviderContainer(overrides: [...])` / `ProviderScope(overrides: [...])`, as in `.ai/templates/code/tests.md`. A provider that cannot be tested this way (hidden global state) is a design problem to fix, not to mock around.
