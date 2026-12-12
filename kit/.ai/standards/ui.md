# UI Standard (R2, R4, R7, R12, R18)

Screens are thin. They render state and forward events; they do not fetch, decide or format business data.

## 1. Screens

- A screen is a `ConsumerWidget` (or `ConsumerStatefulWidget` when it owns controllers/focus) in `presentation/`, named `<thing>_screen.dart`.
- It watches providers in `build` and calls notifier methods in callbacks (`state.md`). It never touches a repository, `ApiClient` or `dio` (R3).
- **Use `AsyncValueView`** for any `AsyncValue` it shows: loading, error (with retry through `onRetry: () => ref.invalidate(...)`), empty (`isEmpty:`) and data are handled in one place, with `ErrorView` and `failureMessage` for errors (R12). Do not hand-write a `when(...)` that skips the error or empty state.
- **No business logic in widgets** (R4): totals, status rules, permission checks and formatting of domain values live in `domain/` models or small domain functions and are unit-tested. A widget calls `order.isFree`, it does not compute `total == 0`.
- Forms: validation messages come from `AppLocalizations`; field errors from the server (`ValidationFailure.errorsFor(field)`) are shown under their fields; the submit button is disabled while the notifier is loading.
- Navigation with `context.go` / `context.push` and route paths (R8). No `Navigator.push` for app screens.
- After an `await`, check `context.mounted` before using `context`.

## 2. Widgets

- Break a screen into small widgets in the same feature when a build method grows past what fits on one screen of code, or a part is reused. Prefer widget classes over helper methods that return `Widget`.
- Use `const` constructors wherever possible.
- **Shared widgets only when generic** (R2): a widget moves to `lib/core/widgets/` only if it has no feature vocabulary and no feature provider. Until a second feature needs it, it stays in its feature.
- Do not duplicate the core widgets (`AsyncValueView`, `ErrorView` from `.ai/templates/code/core.md`); reuse them (R27).

## 3. Theming

- Colors, text styles and shapes come from `Theme.of(context)` (`ColorScheme`, `TextTheme`). No hex colors or font sizes scattered in screens.
- Spacing uses a few named constants of the project, not magic numbers repeated across files. Where the project has a design system, follow it (`PROJECT.md §9`).
- Light and dark themes are both supported when the project enables them; test with both when a screen sets its own colors.

## 4. Directionality and text (R18)

- Every visible string comes from `AppLocalizations`.
- Directional geometry only: `EdgeInsetsDirectional`, `AlignmentDirectional`, `start`/`end`. See `localization.md`.
- Layouts survive large text scales (`MediaQuery.textScaler`) without overflow; use `Flexible`/`Expanded`/wrapping instead of fixed widths for text.

## 5. Accessibility

- Interactive elements have a tap target of at least 48 × 48 logical pixels.
- Icon-only buttons have a localized `tooltip` or `Semantics(label: ...)`.
- Do not convey state by color alone.
- Images have a semantic label or are excluded when decorative.

## 6. Platforms

Screens run on every enabled platform (R28). Do not assume a phone: desktop windows resize, use a mouse and a keyboard. Provide keyboard focus order and `Tab`/`Enter` behaviour for forms; constrain content width on wide windows (for example a centered `ConstrainedBox`) instead of stretching it.

## 7. Testing screens

A widget test per screen state: loading, error (message and retry), empty, data (R24). See `testing.md` and `.ai/templates/code/tests.md`.
