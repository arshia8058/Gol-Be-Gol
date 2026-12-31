# GolbeGol API — بک‌اند گل‌به‌گل

Cloudflare Worker (`golbegol-api`) that proxies [GOAL API](https://goal-api.com/documentation)
and returns a normalized JSON shape for the GolbeGol Android app. Plain
JavaScript, no dependencies. App base URL: your deployed Worker URL
(e.g. `https://your-backend.example.workers.dev`); set it as `apiBase` in
`app/lib/data/api.dart`. The production URL is kept out of these docs.

ورکر کلادفلر که دادهٔ GOAL API را می‌گیرد و به شکل نرمال‌شده به اپ گل‌به‌گل
می‌دهد. جاوااسکریپت ساده، بدون هیچ وابستگی.

## ⚠️ Important / مهم

- **GOAL API terms require the account holder to be 18 or older** (Terms §3:
  "You must be at least 18 years of age to create an account…"). An adult must
  own the GOAL API account and its API key. Do not register with a false date
  of birth.
  **طبق قوانین GOAL API صاحب حساب باید بالای ۱۸ سال باشد**؛ پس یک بزرگسال
  باید حساب و کلید API را به نام خودش بگیرد. با تاریخ تولد جعلی ثبت‌نام نکنید.
- The API key is confidential and must never be embedded in client-side code
  (Terms §4). It lives **only** as the Worker secret `GOAL_API_KEY` — never
  in the APK, this repo, or chat.
  کلید API فقط به‌صورت سکرت روی ورکر می‌ماند؛ هرگز داخل اپ، ریپو یا چت نیاید.

## Endpoints

| Route | Description |
|---|---|
| `GET /v1/health` | `{ok:true, configured:boolean}` — works even without the secret |
| `GET /v1/fixtures?date=YYYY-MM-DD` | Major leagues only (Iran, EPL, La Liga, Serie A, Bundesliga, Ligue 1, UCL), grouped by league |
| `GET /v1/live` | All live matches, major leagues first |
| `GET /v1/leagues` | The 7 major leagues with resolved ids |
| `GET /v1/standings?leagueId=` | Normalized table rows + `zone`/`promotion` label + `formGuide` (upstream form is W/D/L counts, no sequence, so `form` stays `null` unless upstream sends one) |
| `GET /v1/match?id=` | Match + events (goals/cards/subs merged, sub side inferred from lineups) + lineups (player id/image, `homeCoach`/`awayCoach`) + stats + `commentary` (`{time:"mm:ss",text}`) + head-to-head (`directMatches` parsed) |
| `GET /v1/search?q=` | Leagues / teams / players (ranked exact/prefix, deduped; players carry image/team/position when upstream provides them) |
| `GET /v1/player?id=` | Player info (image, team, nationality, position, number, age/dob) + `statistics` (rating, goals, assists, minutes, appearances, tackles, keyPasses, …; unknown = `null`, `"N/A"` never becomes 0) |
| `GET /v1/players/top?stat=rating\|goals\|assists&leagueId=` | Top players by stat. Upstream has no league filter, so with `leagueId` the global top list is filtered by that league's teams (goals/assists fall back to league top scorers, which have no player ids upstream) |
| `GET /v1/news` / `GET /v1/news?topic=transfers` | ESPN Soccer RSS headlines (see News below). `topic=transfers` is a keyword filter on titles, labeled `kind:"news-filtered"` — not structured transfer data |
| `GET /v1/fantasy/pool?leagueId=` | Fantasy player pool with **virtual** prices (see Fantasy below) |
| `GET /v1/version` | `{apiVersion:2, configured, features:[…]}` (app updates use GitHub Releases, not this) |
| `GET /v1/league?id=` | League + standings + past/upcoming fixtures + top scorers (subcall failure -> empty section) |
| `GET /v1/team?id=` | Team + `coach` + squad (`players`, with id/image/nationality) + upcoming `fixtures` + recent `results` + season `stats` (or `null`) |
| `POST /v1/ws-token` | Mints a GOAL WebSocket token server-side -> `{token, expiresIn}` (10/min/IP, no cache) |
| `POST /v1/webhooks/goalapi` | GOAL webhook receiver -> FCM push to topics `match_<matchId>`, `team_<homeId>`, `team_<awayId>` |

Match objects also carry `venue`, `referee`, `leagueLogo` and per-team `logo`
when upstream provides them (`null` otherwise). Upstream DOES provide team
badge / league logo URLs (Fixture `homeTeamBadge`, Team `badge`, League
`logo` in the OpenAPI spec); they are passed through only — crest display is
a licensing risk (GOAL Terms §7), so the app defaults to initials and should
only show a logo if the rights question is settled. Lineup players carry
`id`, `number`, `position` (group string: Goalkeepers/Defenders/Midfielders/
Forwards, usable for a pitch view) and `ordinal` (`lineupPosition`, 1 = GK).
Top scorers upstream have **no player/team ids** (names only), so
`player.id`/`team.id` are usually `null` there.

Errors are `{error:{code,message}}`: `503 not_configured` (secret missing),
`400 bad_request`, `429 rate_limited` (60 req/min per IP), `502 upstream`.

Caching (Cloudflare Cache API keyed by upstream URL, in-memory fallback):
league resolution 24h · fixtures today 180s / past 6h / future 1h · live 30s ·
standings (+form/zones) 30m · match detail 60s, head-to-head 6h · search 1h ·
league detail: meta/top scorers 1h, fixtures/standings 30m · team detail:
meta/squad/stats 1h, coach 6h, fixtures/results 30m · player + top players 6h ·
news 30m · fantasy pool 12h (whole pool) · ws-token never cached. This keeps
the free GOAL API quota (1,000 requests/day) safe.

## News / اخبار

`GET /v1/news` proxies the ESPN Soccer RSS feed
(`https://www.espn.com/espn/rss/soccer/news`), parsed server-side and cached
30m. Per ESPN's RSS terms: only feed content is shown, title/description are
passed through unaltered, every item links to the full story on espn.com, and
the response/items carry `source:"ESPN"` plus an `attribution` field — the
app must display that attribution and open the link, not embed advertising in
the content. If ESPN is unreachable the route returns an empty attributed
list (never invented headlines). `?topic=transfers` filters headlines by
transfer keywords in the title and is labeled `kind:"news-filtered"`.
خبرها از RSS فوتبال ESPN می‌آیند؛ عنوان و توضیح بدون تغییر، با لینک به متن
کامل در ESPN و ذکر منبع. بخش نقل‌وانتقالات فقط فیلتر کلیدواژه‌ای روی تیترهاست.

## Fantasy pool / فانتزی

Prices are **virtual game currency**, derived from real upstream stats by a
documented formula (also returned in `meta.priceFormula`): base by position
(GK 4.0 / DEF 4.5 / MID 5.0 / FWD 5.5) + `max(0, rating-6.5)*1.2` +
`goals*0.15` + `assists*0.10`, clamped to 3.5–15.0. Players without stats get
the position base only (`priceBasis:"position-base"` vs `"stats"`). These are
not real market values and must not be presented as such.
قیمت‌ها مجازی‌اند و از آمار واقعی با فرمول مشخص ساخته می‌شوند؛ ارزش واقعی
بازار نیستند.

Not available upstream (free plan / not in API): xG, shot maps, heatmaps,
structured transfers, odds, predictions. Lineup player ratings are also not
in the upstream LineupEntry schema, so lineup `rating` is `null` unless
upstream adds it.

## Environment variables / متغیرها

| Name | Required | Purpose |
|---|---|---|
| `GOAL_API_KEY` | **yes** | GOAL API key (Worker secret only) |
| `WEBHOOK_SECRET` | for push | Shared secret; GOAL webhook must send it as header `X-Webhook-Secret`. Unset -> webhook route `503 not_configured` |
| `FCM_SERVICE_ACCOUNT_JSON` | for push | Firebase service-account JSON (whole file content) as a Worker secret. Unset -> webhook `503 fcm_not_configured`, nothing is sent |

```bash
npx wrangler secret put WEBHOOK_SECRET
npx wrangler secret put FCM_SERVICE_ACCOUNT_JSON   # paste the service-account JSON
```

Push flow: configure the GOAL API webhook (free plan: 1 webhook) to POST
goal/kickoff/fulltime events to
`https://your-backend.example.workers.dev/v1/webhooks/goalapi` with the
`X-Webhook-Secret` header; the Worker sends an FCM HTTP v1 message to the
`match_<matchId>` and both `team_<teamId>` topics, which the app subscribes
to for favorite matches/teams.

## WebSocket limitation / محدودیت وب‌سوکت

Free GOAL plan = **1 WebSocket connection / 25 matches at once** for the whole
account. That cannot serve every app user, so the app defaults to polling
(`/v1/live`, worker-cached 30s) and `POST /v1/ws-token` exists only for a
single privileged/own-device live view. Do not build per-user WS on the free
plan.
پلن رایگان فقط ۱ اتصال وب‌سوکت دارد؛ اپ به‌صورت پیش‌فرض با پولینگ کار می‌کند.

Persian names: league `nameFa` map + a dictionary of ~70 Iranian/European
teams; anything unknown falls back to its English name. No fake data.

Lineup assumption: if upstream lineup rows carry no `teamId`/`team`/`side`,
the flat starting list is split first 11 = home, next 11 = away.
Substitutes whose side cannot be identified are dropped rather than shown on
the wrong team.

## Deploy / انتشار

Prerequisites: your own Cloudflare account and Node.js. Wrangler is fetched via `npx`,
nothing to install.

```bash
cd backend

# 1) Log in to Cloudflare (opens a browser)
npx wrangler login

# 2) Deploy the Worker (name golbegol-api, from wrangler.toml)
npx wrangler deploy

# 3) Set the GOAL API key as a secret — paste it at the prompt.
#    It is typed/pasted locally and sent only to Cloudflare.
npx wrangler secret put GOAL_API_KEY

# 4) Verify
curl https://your-backend.example.workers.dev/v1/health
# -> {"ok":true,"configured":true}
curl "https://your-backend.example.workers.dev/v1/fixtures?date=2026-12-30"
```

Until step 3 is done, `/v1/health` returns `configured:false` and every data
route returns `503 not_configured` — the app shows «سرور هنوز به منبع داده
وصل نشده». That is the honest unconfigured state; there is no demo key.

### Dashboard alternative / راه داشبورد

Cloudflare dashboard → **Workers & Pages** → `golbegol-api` → **Settings** →
**Variables and Secrets** → **Add** → type **Secret**, name `GOAL_API_KEY`,
paste the key → **Deploy**. (Plain-text variables are visible in the
dashboard — always choose **Secret**.)

از داشبورد کلادفلر: Workers & Pages ← golbegol-api ← Settings ←
Variables and Secrets ← Add ← نوع Secret، اسم `GOAL_API_KEY`، کلید را
پیست کنید و Deploy بزنید. نوع Secret مهم است، نه متغیر معمولی.

### Local dev / اجرای محلی

```bash
cd backend
# .dev.vars (gitignored, never commit) with a real key — only if an adult
# account holder provided one:
#   GOAL_API_KEY=...
npx wrangler dev
```

## Tests / تست‌ها

```bash
cd backend
npm test        # node --test
```

Fixtures in `test/fixtures/`: `v2.json` is doc-derived from the OpenAPI
schemas (player/statistics, top players, directMatches H2H, coach/commentary,
form/zones); `test/fixtures-real/` holds trimmed real backend responses
captured 2026-12-31. `real-*.json` are **sanitized real samples**
captured through the live Worker on 2026-12-30 (live Fulham v Arsenal match,
EPL standings, search, fixtures — no key in them); the rest are doc-derived
from the documented/OpenAPI shapes. No real API key is needed (or used) to
run the tests; the FCM test signs a JWT with a throwaway fake key and mocks
both Google endpoints — it never sends a real push.

فیكسچرهای `real-*.json` نمونهٔ واقعیِ پاک‌سازی‌شده از ورکر زنده‌اند (بدون کلید)؛
برای تست هیچ کلید واقعی لازم نیست و هیچ پوش واقعی ارسال نمی‌شود.
