# گل‌به‌گل (Gol-Be-Gol) — app notes

Flutter Android app. Backend: a Cloudflare Worker proxy (deployed URL kept
out of docs; set your own Worker URL as `apiBase` in `lib/data/api.dart`).
The GOAL API key never ships in the app.
Version `2.0.0+2`, applicationId `io.github.arshia8058.gol_be_gol`, minSdk 26.

## Architecture

```
lib/
  main.dart            startup: state, WorkManager, notifier, optional FCM
  app.dart             MaterialApp (fa/en, RTL/LTR, themes, text scale) + tab shell
  core/
    strings.dart       all UI strings, Persian + English (class S)
    theme.dart         Premium Dark: deep black + neon green, dark/light
    search_smart.dart  fa/en normalization, aliases, fuzzy ranking
    nav.dart           global navigator key (notification taps)
    format.dart        Persian digits, Jalali conversion, timezones, dates
  data/
    models.dart        defensive parsing of the backend contract
    api.dart           HTTP client (15s timeout, one retry)
    store.dart         AppState (settings, favorites, spoiler) + offline cache
    notifications.dart local notifications + WorkManager polling check
    fcm.dart           optional Firebase Messaging (guarded, see below)
    widget_sync.dart   pushes up to 3 matches to the home-screen widget
    live_socket.dart   optional experimental WebSocket for match detail
    fantasy.dart       local fantasy squad/budget/transfers/scoring/TOTW
    updater.dart       GitHub Releases in-app updater (SHA-256 verified)
  ui/
    home_page.dart     live + favorites + date strip + league filter + tools
    match_page.dart    header + tabs: overview/commentary, lineups, stats,
                       timeline, H2H, table; spoiler, share, notify
    league_page.dart   standings (form/zone) / fixtures / top scorers
    team_page.dart     info, coach, fixtures, results, squad, compare
    player_page.dart   photo, info, team, season stats, rating, chart*
    compare_page.dart  player + team comparison (real stats only)
    news_page.dart     ESPN news + transfers filter, offline cache
    fantasy_page.dart  local fantasy + team of the week + private league
    lineup_builder_page.dart  formation builder, persisted, share card
    profile_page.dart  local profile (name, color, favorite team/player)
    pickers.dart       search-backed player/team picker sheets
    pitch.dart         shared formation pitch (fantasy/builder/TOTW)
    search_page.dart   smart fa/en search, suggestions, recents, cache
    favorites_page.dart  teams, leagues, players, notify matches
    settings_page.dart  + profile, red-card toggle, updater, real version
    update_dialog.dart changelog, download progress/cancel, verify, install
    widgets.dart       match card, standings, avatars, skeleton, empty states
    * chart only from real per-match statistics; never synthesized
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
notification for goal / kick-off / full-time / red card (each toggleable in Settings). Tapping a notification opens the match (payload = match JSON, routed via the global navigator key).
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
`/v1/standings?leagueId=`, `/v1/match?id=`, `/v1/search?q=`,
`/v1/league?id=`, `/v1/team?id=`, `/v1/ws-token`, plus v2:
`/v1/player?id=`, `/v1/news[?topic=transfers]`,
`/v1/fantasy/pool?leagueId=`. All v2 fields are parsed defensively and
optional (lineup id/image/rating, coaches, commentary, form/zone, squad
ids/images, player statistics may be null); pages show honest empty
states when the backend has no data for a section.

## Known limitations

- Timezone list uses fixed offsets only (no DST database), so DST zones
  (London/Berlin) are intentionally not offered; Tehran is the default.
- Player/news/fantasy sections appear only when the backend provides
  them; nothing is fabricated. Shot maps/heatmaps are omitted (no data).
- Fantasy is local-first: squad, transfers, points history and the
  private-league code live on device; the leaderboard shows only your
  team until a multi-user backend exists. Points come from real match
  events (goals/assists/clean sheets/cards); no appearance points
  because minutes are not in the data.
- News articles are English (ESPN) and labeled as such in the UI.
- In-app updater checks GitHub Releases (incl. prereleases), downloads
  the APK, verifies SHA-256 against the `.sha256` asset, then opens the
  system installer (REQUEST_INSTALL_PACKAGES + FileProvider in
  MainActivity). v1.0.0 users must install v2 once manually.
- Background notification delay is bounded by WorkManager (~15 min).
- Release signing still uses the debug key (template default); add a real
  keystore before publishing.
- Font: Vazirmatn Regular/Medium/Bold bundled under OFL-1.1.
