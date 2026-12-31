# گل‌به‌گل (Gol-Be-Gol) — app notes

Flutter Android app. Backend: a Cloudflare Worker proxy (deployed URL kept
out of docs; set your own Worker URL as `apiBase` in `lib/data/api.dart`).
The GOAL API key never ships in the app.
Version `1.0.0+1`, applicationId `io.github.arshia8058.gol_be_gol`, minSdk 26.

## Architecture

```
lib/
  main.dart            startup: state, WorkManager, notifier, optional FCM
  app.dart             MaterialApp (fa/en, RTL/LTR, themes, text scale) + tab shell
  core/
    strings.dart       all UI strings, Persian + English (class S)
    theme.dart         black + grass green (#16A34A) + white, dark/light
    format.dart        Persian digits, Jalali conversion, timezones, dates
  data/
    models.dart        defensive parsing of the backend contract
    api.dart           HTTP client (15s timeout, one retry)
    store.dart         AppState (settings, favorites, spoiler) + offline cache
    notifications.dart local notifications + WorkManager polling check
    fcm.dart           optional Firebase Messaging (guarded, see below)
    widget_sync.dart   pushes up to 3 matches to the home-screen widget
    live_socket.dart   optional experimental WebSocket for match detail
  ui/
    home_page.dart     live + favorites + date strip + league filter + cache
    match_page.dart    header, events, pitch lineups, stats, table, H2H, share
    league_page.dart   standings / upcoming / past / top scorers / follow
    team_page.dart     info, fixtures, results, squad, stats, follow
    search_page.dart   debounced team/player/league search
    favorites_page.dart
    settings_page.dart
    widgets.dart       match card, standings table, skeleton, empty states
android/.../GolWidgetProvider.kt   native home-screen widget
test/                  unit + widget tests; test/fixtures/*.json are real
                       backend responses captured 2026-12-30
```

State is a single `ChangeNotifier` (`AppState`) exposed via `AppScope`;
everything persists in SharedPreferences. No state-management package.

## Notifications — honest mechanism

There is no push server for goals yet. Notifications are **local polling**:
WorkManager runs a periodic background check (Android minimum ~15 minutes,
network-connected constraint) that fetches marked matches, diffs score/status
against the last snapshot in SharedPreferences, and posts a local
notification for goal / kick-off / full-time (each toggleable in Settings).
Expect a few minutes of delay; the Settings screen says so. The same check
refreshes the home-screen widget.

## Enabling Firebase Cloud Messaging (optional)

The app builds and runs **without** `google-services.json`; FCM init is
guarded with try/catch and topic subscription (`match_<id>`, `team_<id>`)
no-ops until Firebase exists. To enable:

1. Create a Firebase project, add an Android app with package
   `io.github.arshia8058.gol_be_gol`, download `google-services.json` into
   `android/app/`.
2. In `android/settings.gradle.kts` add to the `plugins` block:
   `id("com.google.gms.google-services") version "4.4.2" apply false`
3. In `android/app/build.gradle.kts` uncomment the last line:
   `apply(plugin = "com.google.gms.google-services")`

Then rebuild. A server still needs to send pushes to the topics; until one
exists, local polling above remains the working mechanism.

## Live socket (experimental)

Off by default (Settings toggle). When on, the match page requests
`POST /v1/ws-token`, connects to `wss://api.goal-api.com/ws`, subscribes to
the match, and falls back to 30–60s polling on any failure. The free GOAL
plan allows one connection, hence polling is the default.

## Backend endpoints used

`/v1/health`, `/v1/fixtures?date=`, `/v1/live`, `/v1/leagues`,
`/v1/standings?leagueId=`, `/v1/match?id=`, `/v1/search?q=`, plus the newer
`/v1/league?id=`, `/v1/team?id=`, `/v1/ws-token`. The league/team pages fall
back gracefully (standings + fixtures, or identity + follow button with an
honest empty state) when the newer endpoints return 404, as they did on
2026-12-30.

## Known limitations

- Timezone list uses fixed offsets only (no DST database), so DST zones
  (London/Berlin) are intentionally not offered; Tehran is the default.
- Player detail is an info sheet from search data only — no player endpoint.
- Top scorers / squad / team stats appear only when the backend provides
  them; nothing is fabricated.
- Background notification delay is bounded by WorkManager (~15 min).
- Release signing still uses the debug key (template default); add a real
  keystore before publishing.
- Font: Vazirmatn Regular/Medium/Bold bundled under OFL-1.1.
