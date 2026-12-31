// Tests use DOC-DERIVED fixtures (test/fixtures/*.json) built from the
// documented GOAL API shapes in ~/workspace/goalapi-research/REPORT.md.
// They are NOT live responses; no real API key exists yet.
import { test, beforeEach, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import worker, {
  _resetForTests,
  normalizeMatch,
  normalizeStandings,
  normalizeEvents,
  normalizeLineups,
  normalizeStats,
  teamNameScore,
  pickAdvancedMatch,
  parseBsdStats,
  parseBsdRatings,
  parseBsdHeatmaps,
  bsdNameMap,
  parsePitchShots,
  parsePitchMomentum,
  parsePitchRatings,
  parsePitchHeatmaps,
  teamNameFa,
  leagueNameFa,
} from '../src/index.js';

const fixture = (name) => JSON.parse(readFileSync(new URL(`./fixtures/${name}`, import.meta.url), 'utf8'));
const leaguesSearch = fixture('leagues-search.json');
const fixturesFx = fixture('fixtures.json');
const standingsFx = fixture('standings.json');
const matchFx = fixture('match-detail.json');
const searchFx = fixture('search.json');

const ENV = { GOAL_API_KEY: 'test-only-fake-key' };
const realFetch = globalThis.fetch;
let upstreamCalls = [];

// Route mocked upstream requests by path; `overrides` maps a substring to
// either a JSON body or {status} to simulate failures.
function mockUpstream(overrides = {}) {
  upstreamCalls = [];
  globalThis.fetch = async (url, init = {}) => {
    const u = new URL(String(url));
    upstreamCalls.push({ url: String(url), auth: init.headers?.Authorization, headers: init.headers ?? {} });
    for (const [needle, reply] of Object.entries(overrides)) {
      if (String(url).includes(needle)) {
        if (reply && typeof reply === 'object' && '__text' in reply) {
          return new Response(reply.__text, { headers: { 'Content-Type': 'application/rss+xml' } });
        }
        if (reply && typeof reply === 'object' && 'status' in reply) {
          return new Response(JSON.stringify({ success: false }), { status: reply.status });
        }
        return Response.json(reply);
      }
    }
    const path = u.pathname;
    const search = u.searchParams.get('search');
    if (path === '/v1/leagues' && search === 'Persian Gulf Pro League') return Response.json(leaguesSearch.persianGulf);
    if (path === '/v1/leagues' && search === 'La Liga') return Response.json(leaguesSearch.laLiga);
    if (path === '/v1/leagues' && search === 'Serie A') return Response.json(leaguesSearch.serieA);
    if (path === '/v1/leagues' && search === 'Bundesliga') return Response.json(leaguesSearch.bundesliga);
    if (path === '/v1/leagues' && search === 'Ligue 1') return Response.json(leaguesSearch.ligue1);
    if (path === '/v1/leagues' && search === 'Champions League') return Response.json(leaguesSearch.championsLeague);
    if (path === '/v1/leagues') return Response.json(searchFx.leagues);
    if (path.startsWith('/v1/fixtures/date/')) {
      const leagueId = u.searchParams.get('leagueId');
      if (leagueId === 'fake-iran-league-id') return Response.json(fixturesFx.iran);
      if (leagueId === 'cmr77dvkr005nrx06lp7rvp49') return Response.json(fixturesFx.eplLive);
      return Response.json(fixturesFx.empty);
    }
    if (path === '/v1/fixtures/live') return Response.json(fixturesFx.liveAll);
    if (path.startsWith('/v1/standings/')) return Response.json(standingsFx);
    if (path === '/v1/fixtures/fake-match-iran-1') return Response.json(matchFx.fixture);
    if (path === '/v1/fixtures/fake-match-iran-1/events') return Response.json(matchFx.events);
    if (path === '/v1/fixtures/fake-match-iran-1/cards') return Response.json(matchFx.cards);
    if (path === '/v1/fixtures/fake-match-iran-1/substitutions') return Response.json(matchFx.substitutions);
    if (path === '/v1/fixtures/fake-match-iran-1/lineups') return Response.json(matchFx.lineups);
    if (path === '/v1/fixtures/fake-match-iran-1/statistics') return Response.json(matchFx.statistics);
    if (path === '/v1/h2h/fake-persepolis-id/fake-esteghlal-id') return Response.json(matchFx.h2h);
    if (path === '/v1/players/search') return Response.json(searchFx.players);
    if (path === '/v1/teams') return Response.json(searchFx.teams);
    return new Response(JSON.stringify({ success: false }), { status: 404 });
  };
}

const get = (path, env = ENV, headers = {}) =>
  worker.fetch(new Request(`https://golbegol-api.example${path}`, { headers }), env, {});

beforeEach(() => {
  _resetForTests();
  delete globalThis.caches;
  mockUpstream();
});
afterEach(() => {
  globalThis.fetch = realFetch;
  delete globalThis.caches;
});

// --- health / config / errors ----------------------------------------------

test('health reports configured=false without a secret, and does not 503', async () => {
  const res = await get('/v1/health', {});
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { ok: true, configured: false, sources: { bsd: false, pitchapi: false } });
});

test('missing secret -> 503 not_configured on data routes, no upstream call', async () => {
  const res = await get('/v1/fixtures?date=2026-12-30', {});
  assert.equal(res.status, 503);
  const body = await res.json();
  assert.equal(body.error.code, 'not_configured');
  assert.equal(upstreamCalls.length, 0);
});

test('bad date / missing params -> 400 bad_request', async () => {
  for (const path of ['/v1/fixtures?date=30-12-2026', '/v1/fixtures', '/v1/fixtures?date=2026-02-30', '/v1/standings', '/v1/match', '/v1/search?q=']) {
    const res = await get(path);
    assert.equal(res.status, 400, path);
    assert.equal((await res.json()).error.code, 'bad_request');
  }
});

test('unknown route -> 404, non-GET -> 405, CORS preflight ok', async () => {
  assert.equal((await get('/v1/nope')).status, 404);
  const post = await worker.fetch(new Request('https://x.example/v1/live', { method: 'POST' }), ENV, {});
  assert.equal(post.status, 405);
  const opt = await worker.fetch(new Request('https://x.example/v1/live', { method: 'OPTIONS' }), ENV, {});
  assert.equal(opt.status, 204);
  assert.equal(opt.headers.get('Access-Control-Allow-Origin'), '*');
});

test('upstream failure -> 502 upstream', async () => {
  mockUpstream({ '/fixtures/live': { status: 500 } });
  const res = await get('/v1/live');
  assert.equal(res.status, 502);
  assert.equal((await res.json()).error.code, 'upstream');
});

test('rate limit: 61st request from same IP in a minute -> 429', async () => {
  let last;
  for (let i = 0; i < 61; i++) {
    last = await get('/v1/leagues', ENV, { 'CF-Connecting-IP': '203.0.113.7' });
  }
  assert.equal(last.status, 429);
  assert.equal((await last.json()).error.code, 'rate_limited');
  // A different IP is unaffected.
  const other = await get('/v1/leagues', ENV, { 'CF-Connecting-IP': '203.0.113.8' });
  assert.equal(other.status, 200);
});

// --- normalization units -----------------------------------------------------

test('normalizeMatch: string scores, Persian names, finished status', () => {
  const m = normalizeMatch(fixturesFx.iran.data[0]);
  assert.equal(m.id, 'fake-match-iran-1');
  assert.equal(m.homeScore, 2);
  assert.equal(m.awayScore, 1);
  assert.equal(m.status, 'finished');
  assert.equal(m.minute, null);
  assert.equal(m.home.nameFa, 'پرسپولیس'); // "Persepolis FC" suffix stripped
  assert.equal(m.away.nameFa, 'استقلال');
  assert.equal(m.leagueNameFa, 'لیگ برتر خلیج فارس');
  assert.equal(m.country, 'Iran');
  assert.equal(m.kickoffUtc, '2026-12-30T13:00:00.000Z');
});

test('normalizeMatch: scheduled match has null scores even if upstream sends 0', () => {
  const m = normalizeMatch(fixturesFx.iran.data[1]);
  assert.equal(m.status, 'scheduled');
  assert.equal(m.homeScore, null);
  assert.equal(m.awayScore, null);
});

test('normalizeMatch: homeScore variant + live minute', () => {
  const m = normalizeMatch(fixturesFx.eplLive.data[0]);
  assert.equal(m.homeScore, 1);
  assert.equal(m.status, 'live');
  assert.equal(m.minute, '67');
  assert.equal(m.leagueNameFa, 'لیگ برتر انگلیس');
  assert.equal(m.home.nameFa, 'آرسنال');
});

test('normalizeMatch: halftime, postponed, raw clock minute, stoppage extra', () => {
  assert.equal(normalizeMatch({ id: 'x', matchPeriod: 'HALF_TIME' }).status, 'halftime');
  assert.equal(normalizeMatch({ id: 'x', matchStatus: 'POSTPONED' }).status, 'postponed');
  const clock = normalizeMatch({ id: 'x', matchStatus: '45+2', homeTeamScore: '1', awayTeamScore: '0' });
  assert.equal(clock.status, 'live');
  assert.equal(clock.minute, '45+2');
  const extra = normalizeMatch({ id: 'x', matchStatus: 'LIVE', matchMinute: '45', matchExtra: '3' });
  assert.equal(extra.minute, '45+3');
});

test('Persian dictionary: variants hit, unknown falls back to English', () => {
  assert.equal(teamNameFa('Paris Saint-Germain'), 'پاری‌سن‌ژرمن');
  assert.equal(teamNameFa('FC Barcelona'), 'بارسلونا');
  assert.equal(teamNameFa('Bayern München'), 'بایرن مونیخ');
  assert.equal(teamNameFa('Gol Gohar Sirjan'), 'گل‌گهر سیرجان');
  assert.equal(teamNameFa('Tottenham Hotspur'), 'تاتنهام');
  assert.equal(teamNameFa('Some Unknown Club'), 'Some Unknown Club');
  assert.equal(leagueNameFa('Serie A', 'Brazil'), 'Serie A'); // country guard
  assert.equal(leagueNameFa('Serie A', 'Italy'), 'سری آ ایتالیا');
  assert.equal(leagueNameFa('AFC Champions League', 'Asia'), 'لیگ قهرمانان آسیا');
});

test('normalizeStandings: overallLeague* strings, GD computed, sorted by position', () => {
  const rows = normalizeStandings(standingsFx.data, 'fake-iran-league-id');
  assert.equal(rows.length, 2);
  assert.equal(rows[0].position, 1);
  assert.equal(rows[0].team.nameFa, 'پرسپولیس');
  assert.equal(rows[0].played, 15);
  assert.equal(rows[0].gd, 18);
  assert.equal(rows[0].points, 33);
  assert.equal(rows[1].team.nameFa, 'استقلال');
});

test('events/cards/subs merge, sides, and sort by minute', () => {
  const match = normalizeMatch(matchFx.fixture.data);
  const events = normalizeEvents(
    { events: matchFx.events.data, cards: matchFx.cards.data, substitutions: matchFx.substitutions.data },
    match,
  );
  assert.deepEqual(events.map((e) => [e.minute, e.type, e.side]), [
    ['23', 'goal', 'home'],
    ['40', 'card', 'away'],
    ['55', 'goal', 'away'],
    ['65', 'sub', 'home'],
    ['70', 'sub', 'away'],
    ['78', 'goal', 'home'],
    ['88', 'card', 'home'],
  ]);
  assert.equal(events[0].title, 'Home Winger');
  assert.match(events[0].detail, /گل/);
  assert.equal(events[1].detail, 'کارت زرد');
  assert.equal(events[6].detail, 'کارت قرمز');
  assert.equal(events[3].title, 'Home Substitute');
  assert.equal(events[3].detail, 'به جای Home Winger');
});

test('normalizeLineups: flat list splits first 11 home / next 11 away, tagged subs split', () => {
  const match = normalizeMatch(matchFx.fixture.data);
  const lineups = normalizeLineups(matchFx.lineups.data, match);
  assert.equal(lineups.homeFormation, '4-2-3-1');
  assert.equal(lineups.awayFormation, '4-4-2');
  assert.equal(lineups.home.length, 11);
  assert.equal(lineups.away.length, 11);
  assert.equal(lineups.home[0].name, 'Home GK');
  assert.equal(lineups.home[0].number, 1);
  assert.equal(lineups.away[0].name, 'Away GK');
  assert.deepEqual(lineups.homeSubs.map((p) => p.name), ['Home Substitute']);
  assert.deepEqual(lineups.awaySubs.map((p) => p.name), ['Away Substitute']);
});

test('normalizeStats: data.match.fullTime + Persian labels; array variant too', () => {
  const stats = normalizeStats(matchFx.statistics.data);
  assert.deepEqual(stats[0], { label: 'Ball Possession', labelFa: 'مالکیت توپ', home: '58%', away: '42%' });
  assert.equal(stats[1].labelFa, 'شوت');
  const variant = normalizeStats([{ type: 'Fouls', home: 10, away: 12 }]);
  assert.deepEqual(variant, [{ label: 'Fouls', labelFa: 'خطا', home: '10', away: '12' }]);
  assert.deepEqual(normalizeStats(null), []);
});

// --- endpoints ----------------------------------------------------------------

test('GET /v1/leagues resolves major leagues (Iran first, Italy Serie A picked over Brazil)', async () => {
  const res = await get('/v1/leagues');
  assert.equal(res.status, 200);
  const { leagues } = await res.json();
  assert.deepEqual(leagues.map((l) => l.key), ['iran', 'epl', 'laliga', 'seriea', 'bundesliga', 'ligue1', 'ucl']);
  assert.equal(leagues[0].nameFa, 'لیگ برتر خلیج فارس');
  assert.equal(leagues[1].id, 'cmr77dvkr005nrx06lp7rvp49'); // published id, no search needed
  assert.equal(leagues[3].id, 'fake-seriea-italy-id');
  assert.equal(leagues[6].id, 'fake-ucl-id'); // UEFA, not AFC
  // Bearer auth on every upstream call, key never in URL
  assert.ok(upstreamCalls.every((c) => c.auth === 'Bearer test-only-fake-key'));
  assert.ok(upstreamCalls.every((c) => !c.url.includes('test-only-fake-key')));
});

test('GET /v1/fixtures groups by league, Iran first, empty leagues omitted', async () => {
  const res = await get('/v1/fixtures?date=2026-12-30');
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.date, '2026-12-30');
  assert.deepEqual(body.leagues.map((l) => l.name), ['Persian Gulf Pro League', 'Premier League']);
  assert.equal(body.leagues[0].matches.length, 2);
  assert.equal(body.leagues[0].matches[0].home.nameFa, 'پرسپولیس');
  assert.equal(body.leagues[1].matches[0].status, 'live');
});

test('GET /v1/live includes all live, major leagues first', async () => {
  const res = await get('/v1/live');
  assert.equal(res.status, 200);
  const { matches } = await res.json();
  assert.deepEqual(matches.map((m) => m.id), ['fake-match-iran-live', 'fake-match-epl-1', 'fake-match-obscure-1']);
  assert.equal(matches[0].status, 'halftime');
});

test('GET /v1/standings returns normalized rows', async () => {
  const res = await get('/v1/standings?leagueId=fake-iran-league-id');
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.leagueId, 'fake-iran-league-id');
  assert.equal(body.rows[0].team.nameFa, 'پرسپولیس');
});

test('cache hit avoids a second upstream call (in-memory fallback)', async () => {
  await get('/v1/standings?leagueId=fake-iran-league-id');
  const afterFirst = upstreamCalls.filter((c) => c.url.includes('/standings/')).length;
  await get('/v1/standings?leagueId=fake-iran-league-id');
  const afterSecond = upstreamCalls.filter((c) => c.url.includes('/standings/')).length;
  assert.equal(afterFirst, 3); // standings + form + zones
  assert.equal(afterSecond, 3); // all served from cache
});

test('cache uses Cache API when available (caches.default)', async () => {
  const store = new Map();
  globalThis.caches = {
    default: {
      async match(req) {
        const hit = store.get(req.url);
        return hit ? new Response(hit) : undefined;
      },
      async put(req, res) {
        store.set(req.url, await res.text());
      },
    },
  };
  await get('/v1/standings?leagueId=fake-iran-league-id');
  assert.equal(store.size, 3); // standings + form + zones
  assert.ok([...store.keys()].some((k) => /api\.goal-api\.com\/v1\/standings\/fake-iran-league-id$/.test(k)));
  // Simulate a fresh isolate: memory cleared, Cache API still holds it.
  _resetForTests();
  const before = upstreamCalls.length;
  const res = await get('/v1/standings?leagueId=fake-iran-league-id');
  assert.equal(res.status, 200);
  assert.equal(upstreamCalls.length, before); // served from Cache API
});

test('GET /v1/match aggregates all sections, h2h excludes current match', async () => {
  const res = await get('/v1/match?id=fake-match-iran-1');
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.match.home.nameFa, 'پرسپولیس');
  assert.equal(body.events.length, 7);
  assert.equal(body.lineups.home.length, 11);
  assert.equal(body.stats[0].labelFa, 'مالکیت توپ');
  assert.deepEqual(body.h2h.map((m) => m.id), ['fake-match-h2h-old']);
});

test('GET /v1/match: a failing subcall empties only its section', async () => {
  mockUpstream({ '/statistics': { status: 500 }, '/lineups': { status: 404 } });
  const res = await get('/v1/match?id=fake-match-iran-1');
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.deepEqual(body.stats, []);
  assert.deepEqual(body.lineups.home, []);
  assert.equal(body.lineups.homeFormation, null);
  assert.equal(body.events.length, 7); // other sections intact
});

test('GET /v1/search returns leagues/teams/players with Persian names', async () => {
  const res = await get('/v1/search?q=arsenal');
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.leagues[0].nameFa, 'لیگ برتر انگلیس');
  assert.equal(body.teams[0].nameFa, 'آرسنال');
  assert.equal(body.players[0].name, 'Example Player');
});

test('GET /v1/search: undocumented teams endpoint failing -> teams [] only', async () => {
  mockUpstream({ '/v1/teams': { status: 404 } });
  const res = await get('/v1/search?q=arsenal');
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.deepEqual(body.teams, []);
  assert.equal(body.leagues.length, 1);
});

// --- league / team / ws-token / webhook (added 2026-12-30) -----------------
// Upstream shapes below follow the live OpenAPI spec (goal-api.com/openapi.json)
// and real Worker samples in fixtures/real-*.json (sanitized, no key).
import {
  normalizeTopScorers, normalizeSquad, normalizeTeamStats,
  normalizeWebhookEvent, buildFcmMessage, signServiceAccountJwt,
} from '../src/index.js';

const EPL = 'cmr77dvkr005nrx06lp7rvp49';
const ARSENAL = 'cmr7foowe2kf3rx06u6eu3rhl';
const fx = (over) => ({
  id: 'm1', leagueId: EPL, leagueName: 'Premier League', countryName: 'England',
  homeTeamId: ARSENAL, homeTeamName: 'Arsenal FC', homeTeamBadge: 'https://media.example/arsenal.jpg',
  awayTeamId: 'chelsea-id', awayTeamName: 'Chelsea',
  homeTeamScore: null, awayTeamScore: null, matchStatus: 'SCHEDULED',
  kickoffUtc: '2099-01-01T20:00:00.000Z', matchStadium: 'Emirates Stadium', matchReferee: 'A. Referee',
  ...over,
});

test('real samples: match detail has events, 11v11 lineups with positions, stats', () => {
  const real = fixture('real-match.json'); // live Fulham v Arsenal, 2026-12-30
  assert.equal(real.match.home.name, 'Fulham');
  assert.equal(real.match.away.nameFa, 'آرسنال');
  assert.ok(real.events.length >= 3 && real.events.every((e) => e.type === 'goal'));
  assert.equal(real.lineups.home.length, 11);
  assert.equal(real.lineups.away.length, 11);
  assert.ok(real.lineups.home[0].position && real.lineups.home[0].number != null);
  assert.ok(real.stats.length > 0);
  const standings = fixture('real-standings.json');
  assert.equal(standings.rows.length, 20);
  assert.equal(standings.rows[0].team.name, 'Arsenal FC');
});

test('normalizeMatch passes venue/referee/logo through, null when absent', async () => {
  const { normalizeMatch: nm } = await import('../src/index.js');
  const m = nm(fx({}));
  assert.equal(m.venue, 'Emirates Stadium');
  assert.equal(m.referee, 'A. Referee');
  assert.equal(m.home.logo, 'https://media.example/arsenal.jpg');
  assert.equal(m.away.logo, null);
});

test('GET /v1/league aggregates standings, past/upcoming, top scorers', async () => {
  mockUpstream({
    [`/leagues/${EPL}/fixtures`]: { success: true, data: [
      fx({ id: 'past1', matchStatus: 'FINISHED', homeTeamScore: '2', awayTeamScore: '0', kickoffUtc: '2020-01-01T20:00:00.000Z' }),
      fx({ id: 'next1' }),
    ] },
    [`/leagues/${EPL}/top-scorers`]: { success: true, data: [
      { playerPlace: '1', playerName: 'E. Haaland', teamName: 'Manchester City', goals: '18', assists: '3', penaltyGoals: '2' },
    ] },
    [`/leagues/${EPL}`]: { success: true, data: { id: EPL, name: 'Premier League', countryName: 'England', logo: 'https://media.example/epl.png' } },
  });
  const res = await get(`/v1/league?id=${EPL}`);
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.league.nameFa, 'لیگ برتر انگلیس');
  assert.equal(body.league.logo, 'https://media.example/epl.png');
  assert.ok(body.standings.length > 0);
  assert.deepEqual(body.fixturesPast.map((m) => m.id), ['past1']);
  assert.deepEqual(body.fixturesUpcoming.map((m) => m.id), ['next1']);
  assert.equal(body.topScorers[0].player.name, 'E. Haaland');
  assert.equal(body.topScorers[0].player.id, null); // upstream gives no ids here
  assert.equal(body.topScorers[0].goals, 18);
  assert.equal(body.topScorers[0].team.nameFa, 'منچسترسیتی');
});

test('GET /v1/league: failing subcalls -> empty sections, missing id -> 400', async () => {
  mockUpstream({
    [`/leagues/${EPL}/top-scorers`]: { status: 500 },
    [`/leagues/${EPL}/fixtures`]: { status: 500 },
    [`/leagues/${EPL}`]: { success: true, data: { id: EPL, name: 'Premier League', countryName: 'England' } },
  });
  const body = await (await get(`/v1/league?id=${EPL}`)).json();
  assert.deepEqual(body.topScorers, []);
  assert.deepEqual(body.fixturesPast, []);
  assert.ok(body.standings.length > 0);
  assert.equal((await get('/v1/league')).status, 400);
});

test('GET /v1/team aggregates detail, squad, fixtures, results, stats', async () => {
  mockUpstream({
    [`/teams/${ARSENAL}/players`]: { success: true, data: [
      { id: 'p1', name: 'Bukayo Saka', type: 'Forwards', number: '7', age: '25', country: 'England' },
    ] },
    [`/teams/${ARSENAL}/upcoming`]: { success: true, data: [fx({ id: 'next1' })] },
    [`/teams/${ARSENAL}/results`]: { success: true, data: [
      fx({ id: 'past1', matchStatus: 'FINISHED', homeTeamScore: '2', awayTeamScore: '0', kickoffUtc: '2020-01-01T20:00:00.000Z' }),
    ] },
    [`/teams/${ARSENAL}/statistics`]: { success: true, data: { overall: { played: 17, wins: 11, draws: 5, losses: 1, goalsFor: 29, goalsAgainst: 15, points: 38 } } },
    [`/teams/${ARSENAL}`]: { success: true, data: { id: ARSENAL, name: 'Arsenal FC', country: 'England', founded: '1886', badge: 'https://media.example/arsenal.jpg', venueName: 'Emirates Stadium', venueCity: 'London', venueCapacity: '60704' } },
  });
  const res = await get(`/v1/team?id=${ARSENAL}`);
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.team.nameFa, 'آرسنال');
  assert.equal(body.team.venue, 'Emirates Stadium');
  assert.equal(body.team.logo, 'https://media.example/arsenal.jpg');
  assert.equal(body.players[0].name, 'Bukayo Saka');
  assert.equal(body.players[0].number, 7);
  assert.equal(body.fixtures[0].id, 'next1');
  assert.equal(body.results[0].id, 'past1');
  assert.deepEqual(body.stats, { played: 17, won: 11, drawn: 5, lost: 1, gf: 29, ga: 15, points: 38 });
  assert.equal((await get('/v1/team')).status, 400);
});

test('normalizers: top scorers / squad grouped / team stats defensive', () => {
  assert.deepEqual(normalizeTopScorers(null), []);
  assert.equal(normalizeSquad({ groupedByType: { forwards: [{ name: 'X', type: 'Forwards' }] } }).length, 1);
  assert.equal(normalizeTeamStats({}), null);
  assert.equal(normalizeTeamStats(null), null);
});

test('POST /v1/ws-token mints upstream token, never returns the API key', async () => {
  mockUpstream({ '/v1/ws/token': { success: true, data: { token: 'ws-tok-123', expiresIn: 60 } } });
  const res = await worker.fetch(new Request('https://x.example/v1/ws-token', { method: 'POST' }), ENV, {});
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.deepEqual(body, { token: 'ws-tok-123', expiresIn: 60 });
  assert.ok(!JSON.stringify(body).includes('test-only-fake-key'));
  assert.equal(upstreamCalls[0].auth, 'Bearer ' + 'test-only-fake-key');
  assert.equal((await get('/v1/ws-token')).status, 405);
});

test('webhook auth: unset secret 503, wrong secret 401, no FCM 503 fcm_not_configured', async () => {
  const post = (env, headers = {}) => worker.fetch(new Request('https://x.example/v1/webhooks/goalapi', {
    method: 'POST', headers: { 'Content-Type': 'application/json', ...headers },
    body: JSON.stringify({ type: 'goal', data: { matchId: 'm1' } }),
  }), env, {});
  assert.equal((await post({})).status, 503);
  assert.equal((await post({ WEBHOOK_SECRET: 's3cret' }, { 'X-Webhook-Secret': 'wrong' })).status, 401);
  const noFcm = await post({ WEBHOOK_SECRET: 's3cret' }, { 'X-Webhook-Secret': 's3cret' });
  assert.equal(noFcm.status, 503);
  assert.equal((await noFcm.json()).error.code, 'fcm_not_configured');
});

test('FCM payload building + webhook event parsing', () => {
  const event = normalizeWebhookEvent({ type: 'goal', data: {
    matchId: 'm1', homeTeamId: ARSENAL, awayTeamId: 'chelsea-id',
    homeTeamName: 'Arsenal FC', awayTeamName: 'Chelsea',
    homeTeamScore: '2', awayTeamScore: '1', minute: '67', homeScorer: 'B. Saka',
  } });
  assert.equal(event.type, 'goal');
  const msg = buildFcmMessage('match_m1', event);
  assert.equal(msg.message.topic, 'match_m1');
  assert.ok(msg.message.notification.body.includes('آرسنال'));
  assert.equal(msg.message.data.homeScore, '2');
  assert.equal(normalizeWebhookEvent({ event: 'match_finished', data: { fixtureId: 'm9' } }).type, 'fulltime');
  assert.equal(normalizeWebhookEvent({ event: 'kickoff', data: { fixtureId: 'm9' } }).type, 'kickoff');
});

test('FCM send path: JWT signed with fake key, OAuth + topic sends mocked (no real send)', async () => {
  const pair = await crypto.subtle.generateKey(
    { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' },
    true, ['sign', 'verify'],
  );
  const pkcs8 = await crypto.subtle.exportKey('pkcs8', pair.privateKey);
  const pemBody = Buffer.from(pkcs8).toString('base64').replace(/(.{64})/g, '$1\n');
  const serviceAccount = {
    project_id: 'fake-project', client_email: 'fake@fake-project.iam.gserviceaccount.com',
    private_key: `-----BEGIN PRIVATE KEY-----\n${pemBody}\n-----END PRIVATE KEY-----\n`,
  };
  // JWT verifies against the public key.
  const jwt = await signServiceAccountJwt(serviceAccount, 1_700_000_000);
  const [h, c, sig] = jwt.split('.');
  const claims = JSON.parse(Buffer.from(c, 'base64url').toString());
  assert.equal(claims.iss, serviceAccount.client_email);
  assert.equal(claims.exp - claims.iat, 3600);
  const ok = await crypto.subtle.verify('RSASSA-PKCS1-v1_5', pair.publicKey,
    Buffer.from(sig, 'base64url'), new TextEncoder().encode(`${h}.${c}`));
  assert.ok(ok);

  const sent = [];
  globalThis.fetch = async (url, init = {}) => {
    if (String(url).includes('oauth2.googleapis.com')) {
      assert.ok(String(init.body).includes('grant_type=urn'));
      return Response.json({ access_token: 'fake-access-token', expires_in: 3600 });
    }
    if (String(url).includes('fcm.googleapis.com')) {
      sent.push({ auth: init.headers.Authorization, body: JSON.parse(init.body) });
      return Response.json({ name: 'projects/fake-project/messages/1' });
    }
    return new Response('{}', { status: 404 });
  };
  const res = await worker.fetch(new Request('https://x.example/v1/webhooks/goalapi', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'X-Webhook-Secret': 's3cret' },
    body: JSON.stringify({ type: 'goal', data: {
      matchId: 'm1', homeTeamId: ARSENAL, awayTeamId: 'chelsea-id',
      homeTeamName: 'Arsenal FC', awayTeamName: 'Chelsea', homeTeamScore: 2, awayTeamScore: 1, minute: '67',
    } }),
  }), { WEBHOOK_SECRET: 's3cret', FCM_SERVICE_ACCOUNT_JSON: JSON.stringify(serviceAccount) }, {});
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.sent, 3);
  assert.deepEqual(sent.map((m) => m.body.message.topic), ['match_m1', `team_${ARSENAL}`, 'team_chelsea-id']);
  assert.ok(sent.every((m) => m.auth === 'Bearer ' + 'fake-access-token'));
});

// --- v2: player / top / news / fantasy / h2h / coach / commentary ----------
// Fixtures: fixtures/v2.json (doc-derived from OpenAPI) + fixtures-real/
// (real backend responses captured 2026-12-31, trimmed).
import {
  normalizeH2h, normalizeCommentary, normalizePlayerDetail, normalizeTopPlayers,
  normalizeCoach, parseRss, isTransferNews, fantasyPrice, sideFromLineups,
} from '../src/index.js';

const v2 = fixture('v2.json');
const realFixture = (name) => JSON.parse(
  readFileSync(new URL(`./fixtures-real/${name}`, import.meta.url), 'utf8'),
);

test('real fixtures-real samples parse and carry the ids v2 probing uses', () => {
  const search = realFixture('real-search-salah.json');
  assert.equal(search.players[0].name, 'Mohamed Salah');
  assert.ok(search.players[0].id);
  const match = realFixture('real-match-epl-finished.json');
  assert.equal(match.lineups.home.length, 11);
  assert.ok(match.lineups.home[0].id);
  // Pre-v2 capture: h2h was [] (the bug) and subs had side unknown.
  assert.deepEqual(match.h2h, []);
  assert.ok(match.events.some((e) => e.type === 'sub' && e.side === 'unknown'));
  const team = realFixture('real-team-arsenal.json');
  assert.ok(team.players[0].id && team.team.id);
});

test('normalizeH2h: directMatches RawMatch snake_case, current match excluded', () => {
  const match = normalizeMatch(matchFx.fixture.data);
  const h2h = normalizeH2h(v2.h2h.data, match);
  assert.equal(h2h.length, 1);
  assert.equal(h2h[0].id, 'fake-match-h2h-old');
  assert.equal(h2h[0].home.name, 'Esteghlal');
  assert.equal(h2h[0].home.id, 'fake-esteghlal-id'); // from team2Id mapping
  assert.equal(h2h[0].away.id, 'fake-persepolis-id');
  assert.equal(h2h[0].home.nameFa, 'استقلال');
  assert.equal(h2h[0].status, 'finished');
  assert.equal(h2h[0].homeScore, 0);
  assert.equal(h2h[0].kickoffUtc, '2026-04-10T13:00:00.000Z');
  assert.equal(h2h[0].leagueNameFa, 'لیگ برتر خلیج فارس');
  assert.deepEqual(normalizeH2h(null, match), []);
  // Legacy plain-array Fixture shape still works.
  const legacy = normalizeH2h([matchFx.fixture.data], null);
  assert.equal(legacy[0].id, 'fake-match-iran-1');
});

test('lineups v2: player image/id, coach names; rating null when absent', () => {
  const lineups = normalizeLineups(v2.lineupsV2.data, null);
  assert.equal(lineups.home[0].id, 'fake-home-gk');
  assert.equal(lineups.home[0].image, 'https://media.example/players/home-gk.jpg');
  assert.equal(lineups.home[0].rating, null); // not in LineupEntry schema
  assert.equal(lineups.homeCoach.name, 'Home Coach');
  assert.equal(lineups.homeCoach.image, 'https://media.example/coaches/home.jpg');
  assert.equal(lineups.awayCoach.name, 'Away Coach');
  assert.equal(lineups.awayCoach.image, null);
});

test('substitution side inferred from lineups (initial + surname)', () => {
  const lineups = normalizeLineups(v2.lineupsV2.data, null);
  assert.equal(sideFromLineups(['E. Simms'], lineups), 'home');
  assert.equal(sideFromLineups(['D. Ouattara', 'J. Anthony'], lineups), 'away');
  assert.equal(sideFromLineups(['Nobody Here'], lineups), 'unknown');
  const events = normalizeEvents({
    substitutions: [
      { time: '66', substitution: 'Y. Gboho | E. Simms' },
      { time: '73', substitution: 'J. Anthony | D. Ouattara' },
    ],
  }, null, lineups);
  assert.deepEqual(events.map((e) => e.side), ['home', 'away']);
});

test('normalizeCommentary: mm:ss kept verbatim, sorted, empties dropped', () => {
  const c = normalizeCommentary(v2.commentary.data);
  assert.deepEqual(c.map((x) => x.time), ['04:31', '45:12', '90:05']);
  assert.equal(c[0].text, 'Early chance for the hosts.');
  assert.deepEqual(normalizeCommentary(null), []);
  assert.deepEqual(normalizeCommentary([]), []);
});

test('normalizePlayerDetail: info + grouped stats, N/A -> null', () => {
  const { player, statistics } = normalizePlayerDetail(v2.player.data, v2.playerStatistics.data, 'x');
  assert.equal(player.name, 'Mohamed Salah');
  assert.equal(player.image, 'https://media.example/players/salah.jpg');
  assert.equal(player.team.nameFa, 'لیورپول');
  assert.equal(player.nationality, 'Egypt');
  assert.equal(player.position, 'Forwards');
  assert.equal(player.number, 11);
  assert.equal(player.dob, '1992-06-15');
  assert.equal(statistics.rating, 7.42);
  assert.equal(statistics.goals, 12);
  assert.equal(statistics.assists, 8);
  assert.equal(statistics.appearances, 18);
  assert.equal(statistics.tackles, 9); // flat null -> defending group
  assert.equal(statistics.keyPasses, 41);
  assert.equal(statistics.passAccuracy, 78.5);
  const na = normalizePlayerDetail(null, v2.playerStatisticsNA.data, 'y');
  assert.equal(na.statistics.rating, null); // "N/A" is not 0
  assert.equal(na.statistics.passAccuracy, null);
  assert.equal(na.player.nationality, null);
  assert.equal(na.player.id, 'y');
});

test('GET /v1/player aggregates info+statistics, cached; missing id 400', async () => {
  mockUpstream({
    '/players/fake-player-salah/statistics': v2.playerStatistics,
    '/players/fake-player-salah': v2.player,
  });
  const res = await get('/v1/player?id=fake-player-salah');
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.player.name, 'Mohamed Salah');
  assert.equal(body.statistics.rating, 7.42);
  const calls = upstreamCalls.length;
  await get('/v1/player?id=fake-player-salah');
  assert.equal(upstreamCalls.length, calls); // 6h cache
  assert.equal((await get('/v1/player')).status, 400);
});

test('GET /v1/players/top: global, league-filtered, bad stat 400', async () => {
  mockUpstream({
    '/players/top/rating': v2.topRating,
    '/standings/fake-epl-id': v2.standingsV2,
    '/standings/fake-epl-id/form': v2.standingsForm,
    '/standings/fake-epl-id/zones': v2.standingsZones,
  });
  const global = await (await get('/v1/players/top?stat=rating')).json();
  assert.equal(global.players.length, 2);
  assert.equal(global.players[0].value, 7.42);
  assert.equal(global.players[0].team.nameFa, 'لیورپول');
  assert.equal(global.players[0].image, 'https://media.example/players/salah.jpg');
  const league = await (await get('/v1/players/top?stat=rating&leagueId=fake-epl-id')).json();
  assert.deepEqual(league.players.map((p) => p.name), ['Mohamed Salah']); // obscure filtered out
  assert.equal(league.players[0].rank, 1);
  assert.equal((await get('/v1/players/top?stat=xg')).status, 400);
  assert.equal(normalizeTopPlayers(null, 'goals').length, 0);
});

test('standings rows: promotion label, zone, formGuide (no invented form string)', async () => {
  mockUpstream({
    '/standings/fake-epl-id/form': v2.standingsForm,
    '/standings/fake-epl-id/zones': v2.standingsZones,
    '/standings/fake-epl-id': v2.standingsV2,
  });
  const body = await (await get('/v1/standings?leagueId=fake-epl-id')).json();
  assert.equal(body.rows[0].zone, 'european');
  assert.match(body.rows[0].promotion, /Champions League/);
  assert.equal(body.rows[0].form, null); // upstream gives counts, not sequence
  assert.equal(body.rows[0].formGuide.won, 4);
  assert.equal(body.rows[0].team.logo, 'https://media.example/liverpool.jpg');
  assert.equal(body.rows[1].zone, 'relegation');
});

test('GET /v1/team includes coach; squad image/nationality passthrough', async () => {
  mockUpstream({
    [`/coaches/team/${ARSENAL}`]: v2.coach,
    [`/teams/${ARSENAL}/players`]: { success: true, data: [
      { id: 'p1', name: 'Bukayo Saka', type: 'Forwards', number: '7', age: '25', country: 'England', image: 'https://media.example/saka.jpg' },
    ] },
    [`/teams/${ARSENAL}`]: { success: true, data: { id: ARSENAL, name: 'Arsenal FC', country: 'England', badge: 'https://media.example/arsenal.jpg' } },
  });
  const body = await (await get(`/v1/team?id=${ARSENAL}`)).json();
  assert.equal(body.coach.name, 'Mikel Arteta');
  assert.equal(body.coach.nationality, 'Spain');
  assert.equal(body.team.coach.name, 'Mikel Arteta');
  assert.equal(body.players[0].image, 'https://media.example/saka.jpg');
  assert.equal(body.players[0].nationality, 'England');
  assert.equal(normalizeCoach('Plain String Coach').name, 'Plain String Coach');
  assert.equal(normalizeCoach([]), null);
});

test('GET /v1/match v2: commentary + coaches + h2h directMatches', async () => {
  mockUpstream({
    '/fixtures/fake-match-iran-1/commentary': v2.commentary,
    '/fixtures/fake-match-iran-1/lineups': v2.lineupsV2,
  });
  const body = await (await get('/v1/match?id=fake-match-iran-1')).json();
  assert.equal(body.commentary.length, 3);
  assert.equal(body.lineups.homeCoach.name, 'Home Coach');
  assert.deepEqual(body.h2h.map((m) => m.id), ['fake-match-h2h-old']);
});

const RSS = `<?xml version="1.0"?><rss version="2.0"><channel>
<title>ESPN Soccer</title>
<item><title><![CDATA[Arsenal agree deal to sign striker]]></title>
<description>Arsenal have agreed a deal &amp; personal terms.</description>
<link>https://www.espn.com/soccer/story/_/id/1</link>
<pubDate>Wed, 31 Dec 2026 08:00:00 GMT</pubDate></item>
<item><title>Liverpool win five-goal thriller</title>
<description>A late winner settled it.</description>
<link>https://www.espn.com/soccer/story/_/id/2</link>
<pubDate>Wed, 31 Dec 2026 07:00:00 GMT</pubDate></item>
</channel></rss>`;

test('parseRss + transfer keyword filter (title only)', () => {
  const items = parseRss(RSS);
  assert.equal(items.length, 2);
  assert.equal(items[0].title, 'Arsenal agree deal to sign striker');
  assert.equal(items[0].description, 'Arsenal have agreed a deal & personal terms.');
  assert.equal(items[0].source, 'ESPN');
  assert.equal(items[0].publishedAt, '2026-12-31T08:00:00.000Z');
  assert.ok(isTransferNews(items[0].title));
  assert.ok(!isTransferNews(items[1].title));
  assert.deepEqual(parseRss('<html>not rss</html>'), []);
});

test('GET /v1/news: ESPN attribution, transfers filter, cache, no key needed', async () => {
  mockUpstream({ 'espn.com/espn/rss/soccer/news': { __text: RSS } });
  const res = await get('/v1/news', {}); // works without GOAL_API_KEY
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.source, 'ESPN');
  assert.match(body.attribution, /ESPN/);
  assert.equal(body.items.length, 2);
  assert.equal(body.items[0].link, 'https://www.espn.com/soccer/story/_/id/1');
  const transfers = await (await get('/v1/news?topic=transfers', {})).json();
  assert.equal(transfers.kind, 'news-filtered');
  assert.deepEqual(transfers.items.map((i) => i.title), ['Arsenal agree deal to sign striker']);
  const espnCalls = upstreamCalls.filter((c) => c.url.includes('espn.com')).length;
  assert.equal(espnCalls, 1); // second request served from 30m cache
  assert.equal((await get('/v1/news?topic=weather', {})).status, 400);
});

test('GET /v1/news: ESPN failure -> graceful empty attributed list', async () => {
  mockUpstream({ 'espn.com': { status: 503 } });
  const res = await get('/v1/news', {});
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.deepEqual(body.items, []);
  assert.equal(body.source, 'ESPN');
});

test('fantasyPrice: virtual formula, position base, clamp', () => {
  assert.deepEqual(fantasyPrice({ position: 'Goalkeepers' }), { price: 4.0, priceBasis: 'position-base' });
  const star = fantasyPrice({ position: 'Forwards', rating: 7.42, goals: 12, assists: 8 });
  assert.equal(star.priceBasis, 'stats');
  assert.ok(star.price > 8 && star.price <= 15);
  assert.equal(fantasyPrice({ position: 'Forwards', rating: 10, goals: 40, assists: 30 }).price, 15);
});

test('GET /v1/fantasy/pool: virtual prices labeled, merged stats, 12h cache', async () => {
  mockUpstream({
    '/players/top/rating': v2.topRating,
    '/players/top/goals': v2.topGoals,
    '/players/top/assists': v2.topAssists,
    '/standings/fake-epl-id/form': v2.standingsForm,
    '/standings/fake-epl-id/zones': v2.standingsZones,
    '/standings/fake-epl-id': v2.standingsV2,
    // squad fallback for Liverpool/Bottom (pool < 15 from top lists)
    '/teams/fake-liverpool-id/players': { success: true, data: [
      { id: 'fake-gk-1', name: 'Pool Keeper', type: 'Goalkeepers', number: '1', image: null },
    ] },
    '/teams/fake-bottom-id/players': { success: true, data: [] },
  });
  const res = await get('/v1/fantasy/pool?leagueId=fake-epl-id');
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.match(body.meta.priceFormula, /virtual/);
  assert.equal(body.meta.currency, 'virtual');
  const salah = body.players.find((p) => p.name === 'Mohamed Salah');
  assert.equal(salah.rating, 7.42);
  assert.equal(salah.goals, 12);
  assert.equal(salah.assists, 8);
  assert.equal(salah.priceBasis, 'stats');
  assert.ok(salah.price > 5.5);
  const keeper = body.players.find((p) => p.name === 'Pool Keeper');
  assert.equal(keeper.price, 4.0);
  assert.equal(keeper.priceBasis, 'position-base');
  assert.ok(!body.players.some((p) => p.name === 'Other League Star'));
  const calls = upstreamCalls.length;
  await get('/v1/fantasy/pool?leagueId=fake-epl-id');
  assert.equal(upstreamCalls.length, calls); // whole pool cached 12h
});

test('search v2: dedupe teams/leagues/players, exact first, player fields', async () => {
  mockUpstream({
    '/leagues?search=arsenal': v2.searchDup.leagues,
    '/teams?search=arsenal': v2.searchDup.teams,
    '/players/search': v2.searchDup.players,
  });
  const body = await (await get('/v1/search?q=arsenal')).json();
  assert.deepEqual(body.leagues.map((l) => l.id), ['lg1', 'lg3']); // dup Premier League removed
  assert.equal(body.teams.length, 2); // Arsenal FC + Arsenal deduped, Women kept
  assert.equal(body.teams[0].id, 'arsenal-main'); // exact + known + logo preferred
  assert.equal(body.players.length, 1);
  assert.equal(body.players[0].image, 'https://media.example/players/salah.jpg');
  assert.equal(body.players[0].team.name, 'Liverpool');
  assert.equal(body.players[0].position, 'Forwards');
});

test('GET /v1/version: apiVersion 2 + features, no key needed', async () => {
  const res = await get('/v1/version', {});
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.apiVersion, 2);
  assert.equal(body.configured, false);
  assert.ok(body.features.includes('player'));
  assert.ok(body.features.includes('news-espn-rss'));
});

// --- live-probe regressions (2026-12-31) -----------------------------------
// Real shapes seen probing the deployed v2 Worker; ids/names below are the
// real ones so the regression stays recognizable.

test('search live-shape: Arsenal FC (country) beats duplicate Arsenal (logo, no country); players keep upstream order', async () => {
  mockUpstream({
    '/leagues?search=Arsenal': { success: true, data: [] },
    '/teams?search=Arsenal': { success: true, data: [
      { id: 'cmr7foowe2kf3rx06u6eu3rhl', name: 'Arsenal FC', badge: 'https://media.example/141_arsenal-fc.jpg', country: 'England' },
      { id: 'cmwmn4blc6t2qod08efpbhkt2', name: 'Arsenal', badge: 'https://media.example/18233_arsenal.jpg' },
      { id: 'arsenal-u21', name: 'Arsenal U21', country: 'England' },
    ] },
    '/players/search': { success: true, data: [
      { id: 'salah-main', name: 'Mohamed Salah', type: 'Forwards', number: 10 },
      { id: 'salah-obscure', name: 'Salah', type: 'Defenders' },
    ] },
  });
  const body = await (await get('/v1/search?q=Arsenal')).json();
  assert.equal(body.teams[0].id, 'cmr7foowe2kf3rx06u6eu3rhl');
  assert.equal(body.teams[0].country, 'England');
  assert.ok(!body.teams.some((t) => t.id === 'cmwmn4blc6t2qod08efpbhkt2'));
  // Exact-name re-sorting buried Mohamed Salah under the obscure "Salah".
  assert.deepEqual(body.players.map((p) => p.id), ['salah-main', 'salah-obscure']);
});

test('match live-shape: coach enriched from /coaches/team when lineups carry none', async () => {
  mockUpstream({
    '/fixtures/fake-match-iran-1/lineups': { success: true, data: {
      homeFormation: '4-2-3-1', awayFormation: '4-3-3',
      startingLineups: [], substitutes: [],
    } },
    '/coaches/team/fake-persepolis-id': { success: true, data: [{ id: 'c1', name: 'Home Coach Real' }] },
    '/coaches/team/fake-esteghlal-id': { success: true, data: [{ id: 'c2', name: 'Away Coach Real' }] },
  });
  const body = await (await get('/v1/match?id=fake-match-iran-1')).json();
  assert.equal(body.lineups.homeCoach.name, 'Home Coach Real');
  assert.equal(body.lineups.awayCoach.name, 'Away Coach Real');
});

test('player detail live-shape: passesAccuracy count -> percent, placeholder minutes 0 ignored', () => {
  const detail = normalizePlayerDetail(
    { name: 'Mohamed Salah', minutes: 0, passes: 492, passesAccuracy: 384 },
    { performance: { minutes: 1234, rating: 7.92 } },
    'x',
  );
  assert.equal(detail.statistics.passes, 492);
  assert.equal(detail.statistics.passAccuracy, 78);
  assert.equal(detail.statistics.minutes, 1234);
  // A true percent passes through; an impossible count becomes null.
  assert.equal(normalizePlayerDetail({ passes: 100, passesAccuracy: 78.5 }, {}, 'x').statistics.passAccuracy, 78.5);
  assert.equal(normalizePlayerDetail({ passes: 100, passesAccuracy: 384 }, {}, 'x').statistics.passAccuracy, null);
});

// --- advanced data: BSD + PitchAPI (doc-derived fixtures) -------------------
// Shapes below are DOC-DERIVED from the official docs (BSD
// sports.bzzoiro.com/docs/football/events/ + OpenAPI; PitchAPI
// pitchapi.dev/docs + llms-full.txt), not live responses. No real keys.

const ADV_ENV = { GOAL_API_KEY: 'test-only-fake-key', BSD_API_KEY: 'test-bsd-fake', PITCHAPI_KEY: 'test-pitch-fake' };

const bsdSearchFx = {
  count: 1, next: null, previous: null,
  results: [{
    id: 999, league_id: 1, home_team_id: 11, home_team: 'Fulham',
    away_team_id: 22, away_team: 'Arsenal',
    event_date: '2026-12-30T19:45:00Z', status: 'finished',
    home_score: 1, away_score: 2,
  }],
};
const bsdStatsFx = {
  event_id: 999, xg_estimated: false,
  stats: {
    home: { ball_possession: 41, total_shots: 9, xg: { actual: 1.12, estimated: false } },
    away: { ball_possession: 59, total_shots: 14, xg: { actual: 2.03, estimated: false } },
  },
  shotmap: [
    { player_id: 501, home: true, min: 23, type: 'goal', sit: 'assisted', body: 'left-foot', pos: { x: 11.8, y: 44.1, z: 0 }, xg: 0.34, xgot: 0.61, xg_estimated: false },
    { player_id: 601, home: false, min: 67, type: 'save', sit: 'regular', pos: { x: 9.0, y: 52.0 }, xg: 0.41, xgot: 0.55 },
    { player_id: 601, home: false, min: 121, type: 'goal', sit: 'shootout', pos: { x: 11.0, y: 50.0 }, xg: null, xgot: null },
  ],
  momentum: [{ m: 1, v: 12 }, { m: 45.5, v: -215 }, { m: 90.5, v: 40 }],
  average_positions: {
    home: [{ player_id: 501, name: 'R. Jimenez', pos: 'F', x: 61.5, y: 38.0, n: 54 }],
    away: [{ player_id: 601, name: 'B. Saka', pos: 'F', x: 66.0, y: 30.0, n: 61 }],
  },
};
const bsdPlayerStatsFx = {
  event_id: 999, count: 3,
  player_stats: [
    { player_id: 501, team_id: 11, minutes_played: 90, rating: 7.8, bsd_rating: 7.5 },
    { player_id: 601, team_id: 22, minutes_played: 88, rating: 8.4, bsd_rating: 8.1 },
    { player_id: 502, team_id: 11, minutes_played: 0, rating: null, bsd_rating: null },
  ],
};
const bsdHeatmapsFx = {
  event_id: 999, count: 2,
  heatmaps: [
    { player_id: 501, team_id: 11, minutes_played: 90, points: [{ x: 80, y: 50 }, { x: 81, y: 52 }, { x: 10, y: 50 }] },
    { player_id: 601, team_id: 22, minutes_played: 88, points: [{ x: 70, y: 20 }] },
  ],
};
const pitchDateFx = {
  data: {
    date: '2026-12-30',
    matches: [{
      id: 'm_1', league: { id: 'l_1', name: 'Premier League' },
      home_team: { id: 't_home', name: 'Fulham' },
      away_team: { id: 't_away', name: 'Arsenal' },
      time_utc: '2026-12-30T19:45:00Z', status: 'finished', score_home: 1, score_away: 2,
    }],
  },
};
const pitchShotsFx = {
  data: {
    match_id: 'm_1',
    periods: [{
      period: 'FirstHalf',
      shots: [{
        id: 's_1', player: { id: 'p_1', name: 'R. Jimenez' }, team_id: 't_home',
        x: 92.6, y: 30.0, expected_goals: 0.34, expected_goals_on_target: 0.61,
        is_on_target: true, minute: 23, event_type: 'Goal',
      }],
    }, {
      period: 'SecondHalf',
      shots: [{
        id: 's_2', player: { id: 'p_2', name: 'B. Saka' }, team_id: 't_away',
        x: 95.6, y: 35.4, expected_goals: 0.41, minute: 67, event_type: 'AttemptSaved',
      }],
    }],
  },
};
const pitchMomentumFx = { data: { match_id: 'm_1', points: [{ minute: 1, value: 0.02 }, { minute: 34, value: 0.87 }, { minute: 80, value: -0.4 }] } };
const pitchHeatmapsFx = {
  data: {
    match_id: 'm_1',
    grid: { length: 16, width: 12, frame: 'acting_ltr', cell_length_m: 6.5625, cell_width_m: 5.6667 },
    teams: [
      { team: { id: 't_home', name: 'Fulham' }, side: 'home', actions: 812, cells: [[3, 6, 14], [12, 5, 9]] },
      { team: { id: 't_away', name: 'Arsenal' }, side: 'away', actions: 940, cells: [[4, 6, 11], [13, 6, 7]] },
    ],
    players: [
      { player: { id: 'p_1', name: 'R. Jimenez' }, team: { id: 't_home', name: 'Fulham' }, side: 'home', actions: 55, cells: [[12, 5, 9]] },
    ],
  },
};
const pitchPlayersFx = {
  data: [{
    player: { id: 'p_1', name: 'R. Jimenez' }, team_id: 't_home',
    stats: [{ key: 'top_stats', stats: {
      Goals: { key: 'goals', stat: { type: 'integer', value: 1 } },
      'Minutes played': { key: 'minutes_played', stat: { type: 'integer', value: 90 } },
      Rating: { key: 'rating', stat: { type: 'double', value: 7.8 } },
    } }],
  }],
};

test('health sources flags reflect configured keys only, never values', async () => {
  const res = await get('/v1/health', ADV_ENV);
  const body = await res.json();
  assert.deepEqual(body.sources, { bsd: true, pitchapi: true });
  assert.ok(!JSON.stringify(body).includes('test-bsd-fake'));
  assert.ok(!JSON.stringify(body).includes('test-pitch-fake'));
  const partial = await (await get('/v1/health', { BSD_API_KEY: 'x' })).json();
  assert.deepEqual(partial.sources, { bsd: true, pitchapi: false });
});

test('advanced: missing keys -> honest empty 200, no upstream call; bad params 400', async () => {
  const res = await get('/v1/match/advanced?date=2026-12-30&home=Fulham&away=Arsenal&status=finished', {});
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.deepEqual(body.configured, { bsd: false, pitchapi: false });
  assert.deepEqual(body.matched, { bsd: false, pitchapi: false });
  assert.equal(body.reason, 'not_configured');
  assert.deepEqual(body.shots, []);
  assert.equal(body.heatmap, null);
  assert.deepEqual(body.xg, { home: null, away: null });
  assert.deepEqual(body.sourcesUsed, []);
  assert.equal(upstreamCalls.length, 0);
  assert.equal((await get('/v1/match/advanced?date=nope&home=Fulham&away=Arsenal', ADV_ENV)).status, 400);
  assert.equal((await get('/v1/match/advanced?date=2026-12-30&home=Fulham', ADV_ENV)).status, 400);
});

test('advanced: scheduled match spends no quota', async () => {
  const body = await (await get('/v1/match/advanced?date=2027-01-05&home=Fulham&away=Arsenal&status=scheduled', ADV_ENV)).json();
  assert.equal(body.reason, 'not_finished');
  assert.equal(upstreamCalls.length, 0);
});

test('advanced matching: exact/alias accepted, wrong/women/swapped rejected', () => {
  assert.equal(teamNameScore('Arsenal FC', 'Arsenal'), 1);
  assert.equal(teamNameScore('Man Utd', 'Manchester United'), 1);
  assert.equal(teamNameScore('Tottenham Hotspur', 'Spurs'), 1);
  assert.equal(teamNameScore('Brighton & Hove Albion', 'Brighton'), 1);
  assert.equal(teamNameScore('Arsenal', 'Arsenal Tula'), 0.6); // weak alone, needs exact opponent
  assert.equal(teamNameScore('Newcastle United', 'Newcastle United Jets'), 0);
  assert.equal(teamNameScore('Arsenal', 'Arsenal Women'), 0);
  assert.equal(teamNameScore('Manchester United', 'Manchester City'), 0);
  const cand = [{ id: '1', homeName: 'Arsenal', awayName: 'Fulham' }];
  assert.equal(pickAdvancedMatch(cand, 'Fulham', 'Arsenal'), null); // swapped orientation
  assert.equal(pickAdvancedMatch(cand, 'Arsenal', 'Fulham').id, '1');
  // Live-probe regression: GOAL "Felgueiras 1932"/"Estrela" vs BSD-style
  // "Felgueiras"/"Estrela Amadora" must match; two weak sides must not.
  assert.equal(pickAdvancedMatch(
    [{ id: '7', homeName: 'Felgueiras', awayName: 'Estrela Amadora' }],
    'Felgueiras 1932', 'Estrela').id, '7');
  assert.equal(pickAdvancedMatch(
    [{ id: '8', homeName: 'Arsenal Tula', awayName: 'Fulham Rovers' }],
    'Arsenal', 'Fulham'), null);
  const dup = [
    { id: '1', homeName: 'Fulham', awayName: 'Arsenal' },
    { id: '2', homeName: 'Fulham', awayName: 'Arsenal' },
  ];
  assert.equal(pickAdvancedMatch(dup, 'Fulham', 'Arsenal'), null); // ambiguous tie
});

test('BSD parsers: shotmap/momentum scaling/xg/ratings/heatmap binning', () => {
  const names = bsdNameMap(bsdStatsFx, null);
  const parsed = parseBsdStats(bsdStatsFx, names);
  assert.equal(parsed.shots.length, 2); // shootout row excluded
  assert.deepEqual(parsed.shots[0], {
    minute: 23, side: 'home', player: 'R. Jimenez', x: 88.2, y: 44.1,
    xg: 0.34, xgot: 0.61, outcome: 'goal',
  });
  assert.equal(parsed.momentum[1].value, -100); // -215 scaled per match
  assert.deepEqual(parsed.xg, { home: 1.12, away: 2.03 });
  const match = { homeTeamId: 11, awayTeamId: 22 };
  const ratings = parseBsdRatings(bsdPlayerStatsFx, match, names);
  assert.equal(ratings.length, 2); // unused sub (0 min, null rating) dropped
  assert.equal(ratings[0].player, 'B. Saka');
  assert.equal(ratings[0].side, 'away');
  const heat = parseBsdHeatmaps(bsdHeatmapsFx, match, names);
  assert.equal(heat.source, 'bsd');
  assert.equal(heat.cols, 16);
  assert.equal(heat.home.find((c) => c.x === 12 && c.y === 6).value, 2);
  assert.equal(heat.players.length, 2);
});

test('PitchAPI parsers: metres->100, fractional momentum, heatmap frames, ratings', () => {
  const match = { homeTeamId: 't_home', awayTeamId: 't_away' };
  const shots = parsePitchShots(pitchShotsFx, match);
  assert.equal(shots.length, 2);
  assert.equal(shots[0].x, 88.19); // 92.6m / 105
  assert.equal(shots[0].side, 'home');
  assert.equal(shots[1].xgot, null); // omitted upstream -> null, never 0
  assert.equal(shots[0].outcome, 'goal');
  assert.equal(shots[1].outcome, 'saved'); // AttemptSaved normalized to app enum
  const mom = parsePitchMomentum(pitchMomentumFx);
  assert.equal(mom[1].value, 87); // fractional series scaled x100, + = home
  const heat = parsePitchHeatmaps(pitchHeatmapsFx);
  assert.equal(heat.source, 'pitchapi');
  assert.deepEqual(heat.away[0], { x: 4, y: 6, value: 11 });
  const mirrored = parsePitchHeatmaps({
    data: { ...pitchHeatmapsFx.data, grid: { length: 16, width: 12, frame: 'home_ltr' } },
  });
  assert.equal(mirrored.away[0].x, 11); // 15-4, back to acting frame
  assert.equal(mirrored.home[0].x, 3); // home untouched
  const ratings = parsePitchRatings(pitchPlayersFx, match);
  assert.deepEqual(ratings, [{ player: 'R. Jimenez', side: 'home', rating: 7.8, minutes: 90 }]);
});

test('advanced finished: BSD shots/ratings/xg + PitchAPI heatmap, cached, auth headers', async () => {
  mockUpstream({
    'sports.bzzoiro.com/api/v2/events/?': bsdSearchFx,
    '/events/999/stats/': bsdStatsFx,
    '/events/999/player-stats/': bsdPlayerStatsFx,
    '/events/999/heatmaps/': bsdHeatmapsFx,
    'api.pitchapi.dev/v1/date/': pitchDateFx,
    'api.pitchapi.dev/v1/matches/m_1/heatmaps': pitchHeatmapsFx,
  });
  const path = '/v1/match/advanced?date=2026-12-30&home=Fulham&away=Arsenal&status=finished';
  const body = await (await get(path, ADV_ENV)).json();
  assert.deepEqual(body.configured, { bsd: true, pitchapi: true });
  assert.deepEqual(body.matched, { bsd: true, pitchapi: true });
  assert.equal(body.reason, null);
  assert.equal(body.shots.length, 2);
  assert.equal(body.ratings.length, 2);
  assert.deepEqual(body.xg, { home: 1.12, away: 2.03 });
  assert.equal(body.heatmap.source, 'pitchapi'); // PitchAPI heatmap preferred
  assert.deepEqual(body.sourcesUsed, ['bsd', 'pitchapi']);
  // BSD heatmap fallback not fetched; PitchAPI shots not fetched (BSD filled).
  assert.ok(!upstreamCalls.some((c) => c.url.includes('/events/999/heatmaps/')));
  assert.ok(!upstreamCalls.some((c) => c.url.includes('/matches/m_1/shots')));
  const bsdCall = upstreamCalls.find((c) => c.url.includes('sports.bzzoiro.com'));
  assert.equal(bsdCall.headers.Authorization, 'Token test-bsd-fake');
  const pitchCall = upstreamCalls.find((c) => c.url.includes('api.pitchapi.dev'));
  assert.equal(pitchCall.headers['X-API-KEY'], 'test-pitch-fake');
  assert.ok(upstreamCalls.every((c) => !c.url.includes('test-bsd-fake') && !c.url.includes('test-pitch-fake')));
  const calls = upstreamCalls.length;
  const again = await (await get(path, ADV_ENV)).json();
  assert.equal(again.shots.length, 2);
  assert.equal(upstreamCalls.length, calls); // mapping + data fully cached
});

test('advanced live: BSD only, PitchAPI never called', async () => {
  mockUpstream({
    'sports.bzzoiro.com/api/v2/events/?': bsdSearchFx,
    '/events/999/stats/': bsdStatsFx,
    '/events/999/player-stats/': bsdPlayerStatsFx,
  });
  const body = await (await get('/v1/match/advanced?date=2026-12-30&home=Fulham&away=Arsenal&status=live', ADV_ENV)).json();
  assert.deepEqual(body.matched, { bsd: true, pitchapi: false });
  assert.equal(body.shots.length, 2);
  assert.equal(body.heatmap, null);
  assert.ok(!upstreamCalls.some((c) => c.url.includes('pitchapi')));
});

test('advanced finished PitchAPI-only: fills shots/momentum/heatmap/ratings', async () => {
  mockUpstream({
    'api.pitchapi.dev/v1/date/': pitchDateFx,
    'api.pitchapi.dev/v1/matches/m_1/heatmaps': pitchHeatmapsFx,
    'api.pitchapi.dev/v1/matches/m_1/shots': pitchShotsFx,
    'api.pitchapi.dev/v1/matches/m_1/momentum': pitchMomentumFx,
    'api.pitchapi.dev/v1/matches/m_1/players': pitchPlayersFx,
  });
  const env = { PITCHAPI_KEY: 'test-pitch-fake' }; // no GOAL/BSD keys needed
  const body = await (await get('/v1/match/advanced?date=2026-12-30&home=Fulham&away=Arsenal&status=finished', env)).json();
  assert.deepEqual(body.matched, { bsd: false, pitchapi: true });
  assert.equal(body.shots.length, 2);
  assert.equal(body.momentum[1].value, 87);
  assert.equal(body.ratings.length, 1);
  assert.equal(body.heatmap.source, 'pitchapi');
  assert.deepEqual(body.xg, { home: 0.34, away: 0.41 }); // summed from shots
  assert.deepEqual(body.sourcesUsed, ['pitchapi']);
});

test('advanced no_match: wrong fixture never attached, negative-cached', async () => {
  const wrongBsd = { results: [{ id: 5, home_team: 'Arsenal', away_team: 'Chelsea', home_team_id: 22, away_team_id: 33 }] };
  const wrongPitch = { data: { matches: [{ id: 'm_9', home_team: { id: 't_a', name: 'Arsenal' }, away_team: { id: 't_c', name: 'Chelsea' } }] } };
  mockUpstream({
    'sports.bzzoiro.com/api/v2/events/?': wrongBsd,
    'api.pitchapi.dev/v1/date/': wrongPitch,
  });
  const path = '/v1/match/advanced?date=2026-12-30&home=Fulham&away=Arsenal&status=finished';
  const body = await (await get(path, ADV_ENV)).json();
  assert.deepEqual(body.matched, { bsd: false, pitchapi: false });
  assert.equal(body.reason, 'no_match');
  assert.deepEqual(body.shots, []);
  const calls = upstreamCalls.length;
  await get(path, ADV_ENV);
  assert.equal(upstreamCalls.length, calls); // negative mapping cached
});
