---
title: 'Fix signup duplicate-account SQLite error'
type: 'bugfix'
created: '2026-11-26'
status: 'done'
route: 'oneshot'
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Signing up twice with the same email or phone violates the shop-scoped `app_users` unique key. The raw `SqliteException` ("UNIQUE constraint failed") is shown verbatim in a SnackBar, exposing an internal database error to the user.

**Approach:** Translate the duplicate-key database failure into a typed domain exception in the data layer, and show a clear, user-facing message on the signup screen while keeping other failures generic.

</frozen-after-approval>

## Implementation Notes

- Added `DuplicateUserException` to `lib/features/auth/domain/models/app_user.dart`.
- `UserDao.createUserWithPassword` now translates the shop-scoped `(shop_id, username)` UNIQUE violation into `DuplicateUserException` and rethrows all other `SqliteException`s unchanged.
- `SignupScreen` accepts an optional injected `AppDatabase` for isolated widget tests; production still uses the shared singleton.
- Signup now shows a presentation-owned friendly message for duplicates and a generic message for any other failure — raw SQLite text is never surfaced.
- Duplicate detection uses `SqlExtendedError.SQLITE_CONSTRAINT_UNIQUE` (message match is only a fallback); other failures are rethrown unchanged.
- Debug logging is gated by `kDebugMode` and logs only the exception type, so SQL parameters (PII) never reach release logs.
- Added stable keys to all signup fields and tests for duplicate, success, and generic-failure paths.

**Follow-up (2026-11-26):** Signup now collects an explicit `Username` field and uses it as `app_users.username`; email and phone are optional contact details. The duplicate-account copy was updated to say "username" accordingly, and widget tests cover username-only signup. This keeps the login screen's "Username" label accurate.

**Verification (2026-11-26):**
- `flutter analyze` — 1 pre-existing unrelated warning (`customer_profile_screen.dart` unused import), no new issues.
- `flutter test test/widget/features/auth/signup_screen_test.dart test/unit/features/auth/user_dao_test.dart` — 21 passed, 0 failed.

## Review Triage Log

- medium — Brittle duplicate detection via exact English error-message string. Verified: `sqlite3` exposes `SqlExtendedError.SQLITE_CONSTRAINT_UNIQUE (2067)`. Patched to use the code as primary signal with the message as fallback.
- medium — `debugPrint('Signup failed: $e')` could log SQL parameters (email/phone/password hash) in release builds; `SqliteException.toString()` embeds `causingStatement` and `parametersToStatement`. Verified against `sqlite3` source. Patched: `kDebugMode` gate, type-only log.
- medium — Missing coverage for non-duplicate failures. Verified: both widget and DAO tests existed only for duplicate/success. Patched with a domain-failure widget test and a non-duplicate `SqliteException` rethrow test.
- low — Other `createUserWithPassword` callers would render `DuplicateUserException: ...` via `toString()`. Verified at `shop_creation_screen.dart`/`staff_form_screen.dart`. Patched by overriding `toString()` to return the plain message.
- low — UI copy embedded in domain exception. Verified. Patched: presentation owns the signup copy in a private const; the domain exception carries a neutral description.
- low — Widget tests referenced fields by positional index. Verified. Patched with explicit field keys.
- low — Database ownership was undocumented. Verified: production singleton is closed by `AuthWrapper`. Patched the injection doc comment.
- low — Case-variant login identifiers bypass the unique constraint. Verified real but pre-existing; needs normalized identifiers + a schema migration, so deferred to `deferred-work.md`.
- low — Email/phone are documented unique but only `(shop_id, username)` is enforced. Verified real but pre-existing and already recorded in `deferred-work.md`; no further entry added.
- low — Spec was still `in-progress` at review time. Resolved by finalization above; test commands/results now recorded.
