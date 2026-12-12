# Localization Standard (R18, R25)

Every user-visible string comes from `gen-l10n`. The UI works in RTL.

## 1. Files

- ARB files: `lib/core/l10n/arb/app_<locale>.arb`. `app_en.arb` is the template (`l10n.yaml`: `template-arb-file: app_en.arb`).
- Generated output: `lib/core/l10n/generated/app_localizations.dart` (class `AppLocalizations`). Generated: never edit it by hand (R23). Regenerate with `flutter gen-l10n` (also runs on `flutter pub get` when `generate: true`).
- UI languages are decided at setup (`PROJECT.md §2`); the default is `ar` and `en`. The kit ships `app_en.arb` and `app_ar.arb` with the core keys (errors, retry, empty list).
- The user's chosen locale is `appLocaleProvider` (`null` follows the system). `MaterialApp` reads `AppLocalizations.supportedLocales` and the delegates; do not hard-code a locale.

## 2. Adding a key

1. Add the key to **every** ARB file, in the same change (a missing key is an incomplete locale).
2. In `app_en.arb` add an `@key` description when the meaning is not obvious; placeholders and plurals follow ICU syntax:

```json
"ordersTitle": "Orders",
"orderCount": "{count, plural, =0{No orders} one{1 order} other{{count} orders}}",
"@orderCount": { "placeholders": { "count": { "type": "int" } } }
```

3. Run `flutter gen-l10n`, then use it: `AppLocalizations.of(context).ordersTitle`.
4. Key names are `lowerCamelCase`, prefixed by the feature (`ordersTitle`, `ordersEmpty`). Do not build keys at run time.

Adding a **locale**: create `app_<locale>.arb` with every key, add it to `PROJECT.md §2`, run `flutter gen-l10n`, and check the screens in that locale.

## 3. Rules

- No string literal in widgets for user-visible text, tooltips, semantics labels, snackbars, dialog buttons or validation messages (R18). Technical strings (route paths, JSON keys, log text) are not UI.
- **Server messages** shown to the user are the server's own: they are already localized because every request carries `Accept-Language`. Do not translate or rewrite them.
- Dates, numbers and currency use `intl` (`DateFormat`, `NumberFormat`) with the current locale; never format by hand.
- Do not concatenate translated fragments; use placeholders so word order can change.

## 4. `Accept-Language`

`LocaleInterceptor` sets `Accept-Language` on every request to the current UI language code (`appLocaleProvider`, or the system locale when none is chosen). The backend answers in that language. Changing the app language changes the header on the next request; refetch data that carries server text when the language changes.

## 5. RTL

- Use directional widgets and values: `EdgeInsetsDirectional`, `AlignmentDirectional`, `start`/`end`, `BorderRadiusDirectional`, `PositionedDirectional`. Never hard-code `left`/`right` for layout.
- Icons that imply direction (back arrows, chevrons) must mirror; use icons that mirror automatically or check `Directionality`.
- Text with mixed Arabic and Latin (codes, prices) is wrapped so it reads correctly; check forms and lists in `ar`.
- Widget tests that touch layout run once with an RTL locale (`testing.md`).

## 6. Review checks

A diff that adds UI without a key in every ARB file, or uses `EdgeInsets.only(left: ...)`, fails review (`checklists/review.md §6`).
