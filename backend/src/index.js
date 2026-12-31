// GolbeGol (گل‌به‌گل) API — Cloudflare Worker proxy for GOAL API.
// The GOAL API key lives ONLY in the Worker secret GOAL_API_KEY.
// Never put it in the Android app, this repo, or chat. See README.md.

const UPSTREAM_BASE = 'https://api.goal-api.com/v1';

// ---------------------------------------------------------------------------
// Major leagues (order matters: Iran first, then the big five + UCL)
// ---------------------------------------------------------------------------
// `search` is the query sent to GET /leagues?search= to resolve the opaque
// league id at runtime (cached 24h). Only the Premier League id is published
// in GOAL API's own tutorials, so it is used directly (also as a fallback if
// a search ever fails); every other id is resolved, never invented.
export const MAJOR_LEAGUES = [
  { key: 'iran', search: 'Persian Gulf Pro League', name: 'Persian Gulf Pro League', nameFa: 'لیگ برتر خلیج فارس', country: 'Iran', aliases: ['persian gulf pro league', 'iran pro league', 'khalij fars'] },
  { key: 'epl', search: 'Premier League', name: 'Premier League', nameFa: 'لیگ برتر انگلیس', country: 'England', knownId: 'cmr77dvkr005nrx06lp7rvp49', aliases: ['premier league', 'english premier league'] },
  { key: 'laliga', search: 'La Liga', name: 'La Liga', nameFa: 'لالیگا اسپانیا', country: 'Spain', aliases: ['la liga', 'laliga', 'primera division'] },
  { key: 'seriea', search: 'Serie A', name: 'Serie A', nameFa: 'سری آ ایتالیا', country: 'Italy', aliases: ['serie a'] },
  { key: 'bundesliga', search: 'Bundesliga', name: 'Bundesliga', nameFa: 'بوندس‌لیگا آلمان', country: 'Germany', aliases: ['bundesliga'] },
  { key: 'ligue1', search: 'Ligue 1', name: 'Ligue 1', nameFa: 'لیگ یک فرانسه', country: 'France', aliases: ['ligue 1'] },
  { key: 'ucl', search: 'Champions League', name: 'UEFA Champions League', nameFa: 'لیگ قهرمانان اروپا', country: 'Europe', aliases: ['uefa champions league', 'champions league'] },
];

// ---------------------------------------------------------------------------
// Persian names
// ---------------------------------------------------------------------------
// League nameFa by English name (+ country guard, because e.g. Brazil also
// has a "Serie A" and Egypt a "Premier League"). Fallback: English name.
export function leagueNameFa(name, country) {
  const n = normalizeKey(name);
  const c = normalizeKey(country);
  if (!n) return name ?? null;
  if (n.includes('afc champions league')) return 'لیگ قهرمانان آسیا';
  if (n.includes('persian gulf') || n === 'iran pro league') return 'لیگ برتر خلیج فارس';
  if (n.includes('uefa champions league') || (n === 'champions league' && (!c || c === 'europe' || c === 'uefa'))) return 'لیگ قهرمانان اروپا';
  if (n.includes('europa league')) return 'لیگ اروپا';
  if (n.includes('conference league')) return 'لیگ کنفرانس اروپا';
  if ((n === 'premier league' || n === 'english premier league') && (!c || c === 'england')) return 'لیگ برتر انگلیس';
  if ((n === 'la liga' || n === 'laliga' || n === 'primera division') && (!c || c === 'spain')) return 'لالیگا اسپانیا';
  if (n === 'serie a' && (!c || c === 'italy')) return 'سری آ ایتالیا';
  if (n === 'bundesliga' && (!c || c === 'germany')) return 'بوندس‌لیگا آلمان';
  if (n === 'ligue 1' && (!c || c === 'france')) return 'لیگ یک فرانسه';
  if (n === 'eredivisie') return 'اردیویزی هلند';
  if (n === 'primeira liga') return 'لیگ برتر پرتغال';
  if (n === 'super lig' && (!c || c === 'turkey' || c === 'turkiye')) return 'سوپر لیگ ترکیه';
  if (n === 'fa cup') return 'جام حذفی انگلیس';
  if (n === 'copa del rey') return 'کوپا دل ری';
  if (n === 'coppa italia') return 'کوپا ایتالیا';
  if (n === 'dfb pokal') return 'جام حذفی آلمان';
  if (n === 'coupe de france') return 'جام حذفی فرانسه';
  if (n.includes('hazfi')) return 'جام حذفی ایران';
  if (n.includes('world cup') && !n.includes('women') && !n.includes('u20') && !n.includes('u17')) return 'جام جهانی';
  return name;
}

// ~70 major teams: Iranian + big European. Keys are normalized (see
// normalizeKey / teamKey), so "Paris Saint-Germain", "PSG" etc. all hit.
// Fallback for anything missing: the English name, unchanged.
const TEAM_FA = {
  // Iran — Persian Gulf Pro League & regulars
  'persepolis': 'پرسپولیس',
  'esteghlal': 'استقلال',
  'esteghlal tehran': 'استقلال',
  'sepahan': 'سپاهان',
  'sepahan isfahan': 'سپاهان',
  'tractor': 'تراکتور',
  'tractor sazi': 'تراکتور',
  'foolad': 'فولاد خوزستان',
  'foolad khuzestan': 'فولاد خوزستان',
  'mes rafsanjan': 'مس رفسنجان',
  'gol gohar': 'گل‌گهر سیرجان',
  'gol gohar sirjan': 'گل‌گهر سیرجان',
  'zob ahan': 'ذوب‌آهن',
  'zobahan': 'ذوب‌آهن',
  'nassaji': 'نساجی مازندران',
  'nassaji mazandaran': 'نساجی مازندران',
  'malavan': 'ملوان',
  'malavan bandar anzali': 'ملوان',
  'aluminium arak': 'آلومینیوم اراک',
  'aluminum arak': 'آلومینیوم اراک',
  'shams azar': 'شمس آذر قزوین',
  'shams azar qazvin': 'شمس آذر قزوین',
  'chadormalu': 'چادرملو اردکان',
  'chadormalu ardakan': 'چادرملو اردکان',
  'kheybar': 'خیبر خرم‌آباد',
  'kheybar khorramabad': 'خیبر خرم‌آباد',
  'esteghlal khuzestan': 'استقلال خوزستان',
  'havadar': 'هوادار',
  'mes kerman': 'مس کرمان',
  'sanat naft': 'صنعت نفت آبادان',
  'sanat naft abadan': 'صنعت نفت آبادان',
  'paykan': 'پیکان',
  'saipa': 'سایپا',
  'naft masjed soleyman': 'نفت مسجدسلیمان',
  'shahr khodro': 'شهر خودرو',
  'padideh': 'پدیده',
  'fajr sepasi': 'فجر سپاسی',
  'damash': 'داماش گیلان',
  'iran': 'ایران',
  // England
  'manchester city': 'منچسترسیتی',
  'manchester united': 'منچستریونایتد',
  'liverpool': 'لیورپول',
  'arsenal': 'آرسنال',
  'chelsea': 'چلسی',
  'tottenham hotspur': 'تاتنهام',
  'tottenham': 'تاتنهام',
  'newcastle united': 'نیوکاسل',
  'aston villa': 'استون ویلا',
  'brighton hove albion': 'برایتون',
  'brighton': 'برایتون',
  'west ham united': 'وستهم',
  'everton': 'اورتون',
  'leicester city': 'لسترسیتی',
  'leeds united': 'لیدز یونایتد',
  // Spain
  'real madrid': 'رئال مادرید',
  'barcelona': 'بارسلونا',
  'atletico madrid': 'اتلتیکو مادرید',
  'atletico de madrid': 'اتلتیکو مادرید',
  'sevilla': 'سویا',
  'real sociedad': 'رئال سوسیداد',
  'villarreal': 'ویارئال',
  'real betis': 'رئال بتیس',
  'athletic bilbao': 'اتلتیک بیلبائو',
  'athletic club': 'اتلتیک بیلبائو',
  'valencia': 'والنسیا',
  'girona': 'خیرونا',
  // Italy
  'inter': 'اینتر',
  'inter milan': 'اینتر',
  'internazionale': 'اینتر',
  'ac milan': 'میلان',
  'milan': 'میلان',
  'juventus': 'یوونتوس',
  'napoli': 'ناپولی',
  'roma': 'رم',
  'as roma': 'رم',
  'lazio': 'لاتزیو',
  'atalanta': 'آتالانتا',
  'fiorentina': 'فیورنتینا',
  'bologna': 'بولونیا',
  // Germany
  'bayern munich': 'بایرن مونیخ',
  'bayern munchen': 'بایرن مونیخ',
  'borussia dortmund': 'دورتموند',
  'bayer leverkusen': 'بایر لورکوزن',
  'rb leipzig': 'لایپزیگ',
  'rasenballsport leipzig': 'لایپزیگ',
  'borussia monchengladbach': 'مونشن‌گلادباخ',
  'eintracht frankfurt': 'آینتراخت فرانکفورت',
  'stuttgart': 'اشتوتگارت',
  'vfb stuttgart': 'اشتوتگارت',
  // France
  'paris saint germain': 'پاری‌سن‌ژرمن',
  'psg': 'پاری‌سن‌ژرمن',
  'marseille': 'مارسی',
  'olympique marseille': 'مارسی',
  'monaco': 'موناکو',
  'as monaco': 'موناکو',
  'lyon': 'لیون',
  'olympique lyonnais': 'لیون',
  'lille': 'لیل',
  // Rest of Europe
  'benfica': 'بنفیکا',
  'porto': 'پورتو',
  'sporting cp': 'اسپورتینگ لیسبون',
  'sporting lisbon': 'اسپورتینگ لیسبون',
  'ajax': 'آژاکس',
  'psv eindhoven': 'آیندهوون',
  'psv': 'آیندهوون',
  'feyenoord': 'فاینورد',
  'celtic': 'سلتیک',
  'rangers': 'رنجرز',
  'galatasaray': 'گالاتاسرای',
  'fenerbahce': 'فنرباغچه',
  'besiktas': 'بشیکتاش',
  'shakhtar donetsk': 'شاختار دونتسک',
  'red bull salzburg': 'سالزبورگ',
  'club brugge': 'کلوب بروخه',
};

export function normalizeKey(s) {
  if (s == null) return '';
  return String(s)
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '') // strip diacritics: München -> Munchen
    .toLowerCase()
    .replace(/&/g, ' and ')
    .replace(/[^a-z0-9]+/g, ' ')
    .trim()
    .replace(/\s+/g, ' ');
}

function teamKey(name) {
  // Drop generic club suffixes/prefixes so "Persepolis FC" / "FC Barcelona" hit.
  const drop = new Set(['fc', 'cf', 'sc', 'afc', 'cfc', 'fk', 'sk', 'club', 'de', 'futbol', 'football']);
  return normalizeKey(name).split(' ').filter((w) => w && !drop.has(w)).join(' ');
}

export function teamNameFa(name) {
  if (!name) return name ?? null;
  return TEAM_FA[teamKey(name)] ?? TEAM_FA[normalizeKey(name)] ?? name;
}

// Stat label translations (GOAL API `type` values from the docs).
const STAT_FA = {
  'ball possession': 'مالکیت توپ',
  'total shots': 'شوت',
  'shots on target': 'شوت در چارچوب',
  'shots off target': 'شوت خارج از چارچوب',
  'blocked shots': 'شوت بلاک‌شده',
  'shots insidebox': 'شوت داخل محوطه',
  'shots inside box': 'شوت داخل محوطه',
  'shots outsidebox': 'شوت بیرون محوطه',
  'shots outside box': 'شوت بیرون محوطه',
  'total passes': 'پاس',
  'passes accurate': 'پاس صحیح',
  'passes': 'پاس صحیح',
  'corner kicks': 'کرنر',
  'corners': 'کرنر',
  'fouls': 'خطا',
  'offsides': 'آفساید',
  'goalkeeper saves': 'مهار دروازه‌بان',
  'saves': 'مهار دروازه‌بان',
  'yellow cards': 'کارت زرد',
  'red cards': 'کارت قرمز',
  'big chances': 'موقعیت خطرناک',
  'big chances missed': 'موقعیت ازدست‌رفته',
  'expected goals': 'گل مورد انتظار (xG)',
  'tackles': 'تکل',
  'interceptions': 'قطع توپ',
  'clearances': 'دفع توپ',
  'duels won': 'نبرد برنده',
  'aerials won': 'نبرد هوایی برنده',
  'dribbles': 'دریبل',
  'crosses': 'سانتر',
  'free kicks': 'ضربه آزاد',
  'throw ins': 'پرتاب اوت',
  'goal kicks': 'ضربه دروازه',
};

// ---------------------------------------------------------------------------
// Small defensive helpers (upstream shapes are inconsistent in the docs)
// ---------------------------------------------------------------------------
const isObj = (v) => v != null && typeof v === 'object' && !Array.isArray(v);
const str = (v) => (v == null || v === '' ? null : String(v));

export function toInt(v) {
  if (v == null || v === '') return null;
  const n = Number(String(v).replace('%', '').trim());
  return Number.isFinite(n) ? Math.trunc(n) : null;
}

function asArray(data, keys = []) {
  if (Array.isArray(data)) return data;
  if (isObj(data)) {
    for (const k of keys) if (Array.isArray(data[k])) return data[k];
    for (const k of ['fixtures', 'matches', 'results', 'items', 'rows', 'standings', 'table', 'leagues', 'teams', 'players', 'events', 'data']) {
      if (Array.isArray(data[k])) return data[k];
    }
  }
  return [];
}

function countryOf(obj) {
  if (!isObj(obj)) return null;
  if (isObj(obj.country)) return str(obj.country.name);
  return str(obj.country) ?? str(obj.countryName) ?? str(obj.country_name);
}

function teamOf(raw, side) {
  // homeTeam:{id,name} | homeTeamName | home:{...} | homeName
  const t = raw?.[`${side}Team`] ?? raw?.[side];
  if (isObj(t)) {
    const name = str(t.name) ?? str(t.teamName) ?? str(raw?.[`${side}TeamName`]) ?? str(raw?.[`${side}Name`]);
    return { id: str(t.id) ?? str(t.teamId) ?? str(raw?.[`${side}TeamId`]), name, nameFa: teamNameFa(name),
      // Upstream provides badge/logo URLs (Fixture.homeTeamBadge, Team.badge).
      // Passed through only; app defaults to initials (crest licensing risk).
      logo: str(t.badge) ?? str(t.logo) ?? str(t.image) ?? str(raw?.[`${side}TeamBadge`]) ?? str(raw?.[`${side}Badge`]) };
  }
  const name = str(t) ?? str(raw?.[`${side}TeamName`]) ?? str(raw?.[`${side}Name`]);
  return { id: str(raw?.[`${side}TeamId`]) ?? str(raw?.[`${side}Id`]), name, nameFa: teamNameFa(name),
    logo: str(raw?.[`${side}TeamBadge`]) ?? str(raw?.[`${side}Badge`]) ?? str(raw?.[`${side}TeamLogo`]) };
}

export function normalizeStatus(raw) {
  const period = normalizeKey(raw?.matchPeriod ?? raw?.period).replace(/ /g, '_').toUpperCase();
  const status = String(raw?.matchStatus ?? raw?.status ?? '').trim();
  const s = status.toUpperCase().replace(/[\s-]/g, '_');
  const byPeriod = {
    NOT_STARTED: 'scheduled', FIRST_HALF: 'live', SECOND_HALF: 'live',
    EXTRA_TIME: 'live', PENALTIES: 'live', PENALTY_SHOOTOUT: 'live',
    HALF_TIME: 'halftime', FINISHED: 'finished',
  };
  // A raw clock string ("47", "45+2") means the match is in play.
  if (/^\d{1,3}(\+\d{1,2})?$/.test(status)) return 'live';
  if (['SCHEDULED', 'NOT_STARTED', 'NS', 'TBD', 'UPCOMING'].includes(s)) return 'scheduled';
  if (['LIVE', 'IN_PLAY', 'INPLAY', 'FIRST_HALF', 'SECOND_HALF', 'EXTRA_TIME', 'PENALTIES', '1H', '2H', 'ET', 'P', 'PLAYING'].includes(s)) return 'live';
  if (['HALF_TIME', 'HALFTIME', 'HT', 'BREAK'].includes(s)) return 'halftime';
  if (['FINISHED', 'FT', 'AET', 'PEN', 'FULL_TIME', 'ENDED', 'COMPLETED'].includes(s)) return 'finished';
  if (['POSTPONED', 'PST', 'DELAYED'].includes(s)) return 'postponed';
  if (['CANCELLED', 'CANCELED', 'CANC', 'ABANDONED', 'ABD', 'WALKOVER', 'WO'].includes(s)) return 'cancelled';
  if (byPeriod[period]) return byPeriod[period];
  return 'unknown';
}

function minuteOf(raw, status) {
  if (status !== 'live') return null;
  let m = str(raw?.matchMinute) ?? str(raw?.minute) ?? str(raw?.matchElapsed) ?? str(raw?.elapsed);
  if (!m) {
    const clock = str(raw?.matchStatus ?? raw?.status);
    if (clock && /^\d{1,3}(\+\d{1,2})?$/.test(clock)) m = clock;
  }
  if (!m) return null;
  const extra = toInt(raw?.matchExtra ?? raw?.extra);
  if (extra && extra > 0 && !m.includes('+')) m = `${m}+${extra}`;
  return m;
}

function kickoffOf(raw) {
  const direct = str(raw?.kickoffUtc) ?? str(raw?.kickoff) ?? str(raw?.kickoffTime) ?? str(raw?.startTime) ?? str(raw?.dateTime);
  if (direct && !Number.isNaN(Date.parse(direct))) return new Date(direct).toISOString();
  const date = str(raw?.matchDate) ?? str(raw?.date);
  const time = str(raw?.matchTime) ?? str(raw?.time);
  if (date && /^\d{4}-\d{2}-\d{2}$/.test(date)) {
    const t = time && /^\d{1,2}:\d{2}/.test(time) ? time.slice(0, 5) : '00:00';
    const iso = `${date}T${t.padStart(5, '0')}:00Z`; // matchDate/matchTime are UTC per docs
    if (!Number.isNaN(Date.parse(iso))) return iso;
  }
  return null;
}

// Match = the normalized shape the app parses. `leagueHint` is a resolved
// major-league definition when the caller already knows the league.
export function normalizeMatch(raw, leagueHint = null) {
  if (!isObj(raw)) return null;
  const league = isObj(raw.league) ? raw.league : {};
  const leagueId = str(league.id) ?? str(raw.leagueId) ?? leagueHint?.id ?? null;
  const leagueName = str(league.name) ?? str(raw.leagueName) ?? leagueHint?.name ?? null;
  const country = countryOf(league) ?? countryOf(raw) ?? leagueHint?.country ?? null;
  const status = normalizeStatus(raw);
  // Upstream may send 0-0 before kickoff; that is not a score.
  const noScore = ['scheduled', 'postponed', 'cancelled'].includes(status);
  return {
    id: str(raw.id) ?? str(raw.fixtureId) ?? str(raw.apiId),
    leagueId,
    leagueName,
    leagueNameFa: leagueHint?.nameFa ?? leagueNameFa(leagueName, country),
    country,
    home: teamOf(raw, 'home'),
    away: teamOf(raw, 'away'),
    homeScore: noScore ? null : toInt(raw.homeTeamScore ?? raw.homeScore ?? raw.homeGoals),
    awayScore: noScore ? null : toInt(raw.awayTeamScore ?? raw.awayScore ?? raw.awayGoals),
    status,
    minute: minuteOf(raw, status),
    period: str(raw.matchPeriod) ?? str(raw.period),
    kickoffUtc: kickoffOf(raw),
    venue: str(raw.matchStadium) ?? str(raw.stadium) ?? str(raw.venue) ?? (isObj(raw.venue) ? str(raw.venue.name) : null),
    referee: str(raw.matchReferee) ?? str(raw.referee),
    leagueLogo: str(league.logo) ?? str(raw.leagueLogo),
  };
}

export function normalizeLeague(raw, hint = null) {
  if (!isObj(raw)) return null;
  const name = str(raw.name) ?? str(raw.leagueName) ?? hint?.name ?? null;
  const country = countryOf(raw) ?? hint?.country ?? null;
  return {
    id: str(raw.id) ?? str(raw.leagueId) ?? hint?.id ?? null,
    ...(hint?.key ? { key: hint.key } : {}),
    name,
    nameFa: hint?.nameFa ?? leagueNameFa(name, country),
    country,
    logo: str(raw.logo) ?? str(raw.badge),
  };
}

export function normalizeStandings(data, leagueId) {
  const rows = asArray(data, ['standings', 'rows', 'table']);
  return rows.map((r, i) => {
    if (!isObj(r)) return null;
    const teamRaw = isObj(r.team) ? r.team : {};
    const name = str(teamRaw.name) ?? str(r.teamName) ?? str(r.name);
    const gf = toInt(r.overallLeagueGF ?? r.goalsFor ?? r.gf ?? r.GF);
    const ga = toInt(r.overallLeagueGA ?? r.goalsAgainst ?? r.ga ?? r.GA);
    return {
      position: toInt(r.overallLeaguePosition ?? r.position ?? r.rank) ?? i + 1,
      team: {
        id: str(teamRaw.id) ?? str(r.teamId) ?? str(r.id),
        name,
        nameFa: teamNameFa(name),
      },
      played: toInt(r.overallLeaguePlayed ?? r.played ?? r.matchesPlayed),
      won: toInt(r.overallLeagueW ?? r.won ?? r.wins ?? r.W),
      drawn: toInt(r.overallLeagueD ?? r.drawn ?? r.draws ?? r.D),
      lost: toInt(r.overallLeagueL ?? r.lost ?? r.losses ?? r.L),
      gf,
      ga,
      gd: toInt(r.overallLeagueGD ?? r.goalDifference ?? r.gd ?? r.GD) ?? (gf != null && ga != null ? gf - ga : null),
      points: toInt(r.overallLeaguePTS ?? r.points ?? r.pts ?? r.PTS),
    };
  }).filter(Boolean).sort((a, b) => a.position - b.position);
}

// --- match detail pieces ---------------------------------------------------

function minuteSortKey(minute) {
  if (!minute) return 9999;
  const [base, extra] = String(minute).split('+');
  return (toInt(base) ?? 999) * 100 + (toInt(extra) ?? 0);
}

const cleanMinute = (v) => {
  const m = str(v);
  if (!m) return null;
  const match = m.match(/(\d{1,3}(?:\+\d{1,2})?)/);
  return match ? match[1] : m;
};

export function normalizeEvents({ events = [], cards = [], substitutions = [] } = {}, match = null) {
  const out = [];
  for (const e of asArray(events, ['events', 'goals'])) {
    if (!isObj(e)) continue;
    const homeScorer = str(e.homeScorer) ?? str(e.home_scorer);
    const awayScorer = str(e.awayScorer) ?? str(e.away_scorer);
    const scorer = homeScorer ?? awayScorer ?? str(e.scorer) ?? str(e.player) ?? str(e.playerName);
    const assist = str(e.assist) ?? str(e.homeAssist) ?? str(e.awayAssist);
    const score = str(e.score);
    const detailParts = ['گل'];
    if (assist) detailParts.push(`پاس گل: ${assist}`);
    if (score) detailParts.push(score);
    out.push({
      minute: cleanMinute(e.time ?? e.minute),
      type: 'goal',
      side: homeScorer ? 'home' : awayScorer ? 'away' : 'unknown',
      title: scorer ?? 'گل',
      detail: detailParts.join(' · '),
    });
  }
  for (const c of asArray(cards, ['cards'])) {
    if (!isObj(c)) continue;
    const homeFault = str(c.homeFault) ?? str(c.home_fault);
    const awayFault = str(c.awayFault) ?? str(c.away_fault);
    const player = homeFault ?? awayFault ?? str(c.player) ?? str(c.playerName);
    const card = normalizeKey(c.card ?? c.type);
    const isRed = card.includes('red');
    const isSecondYellow = card.includes('second') || card.includes('yellow red') || card.includes('yellowred');
    out.push({
      minute: cleanMinute(c.time ?? c.minute),
      type: 'card',
      side: homeFault ? 'home' : awayFault ? 'away' : 'unknown',
      title: player ?? 'کارت',
      detail: isSecondYellow ? 'کارت زرد دوم (اخراج)' : isRed ? 'کارت قرمز' : 'کارت زرد',
    });
  }
  for (const s of asArray(substitutions, ['substitutions', 'subs'])) {
    if (!isObj(s)) continue;
    // Documented shape: substitution: "player off | player on", team: "<name>"
    let off = str(s.playerOff) ?? str(s.off) ?? str(s.out);
    let on = str(s.playerOn) ?? str(s.on) ?? str(s.in);
    const raw = str(s.substitution);
    if ((!off || !on) && raw && raw.includes('|')) {
      const [a, b] = raw.split('|').map((x) => x.trim());
      off = off ?? (a || null);
      on = on ?? (b || null);
    }
    out.push({
      minute: cleanMinute(s.time ?? s.minute),
      type: 'sub',
      side: sideOf(s, match),
      title: on ?? raw ?? 'تعویض',
      detail: off ? `به جای ${off}` : 'تعویض',
    });
  }
  return out.sort((a, b) => minuteSortKey(a.minute) - minuteSortKey(b.minute));
}

// Which side does a row belong to? Uses teamId/team/side fields when present.
function sideOf(row, match) {
  if (!isObj(row)) return 'unknown';
  const side = normalizeKey(row.side);
  if (side === 'home' || side === 'away') return side;
  const teamId = str(row.teamId) ?? (isObj(row.team) ? str(row.team.id) : null);
  if (teamId && match) {
    if (teamId === match.home?.id) return 'home';
    if (teamId === match.away?.id) return 'away';
  }
  const teamName = isObj(row.team) ? str(row.team.name) : str(row.team) ?? str(row.teamName);
  if (teamName && match) {
    const k = teamKey(teamName);
    if (k && k === teamKey(match.home?.name)) return 'home';
    if (k && k === teamKey(match.away?.name)) return 'away';
  }
  return 'unknown';
}

function normalizePlayer(p) {
  if (!isObj(p)) return null;
  const name = str(p.lineupPlayer) ?? str(p.name) ?? str(p.playerName)
    ?? (isObj(p.player) ? str(p.player.name) : null)
    ?? ([str(p.firstName), str(p.lastName)].filter(Boolean).join(' ') || null);
  if (!name) return null;
  return {
    id: str(p.playerId) ?? str(p.id),
    name,
    number: toInt(p.lineupNumber ?? p.number ?? p.shirtNumber ?? p.jerseyNumber),
    // playerPosition is a group string (Goalkeepers/Defenders/Midfielders/
    // Forwards) usable for pitch view; ordinal is lineupPosition (1=GK).
    position: str(p.playerPosition) ?? str(p.position) ?? str(p.type),
    ordinal: toInt(p.lineupPosition),
  };
}

const sortPlayers = (players) => players.filter(Boolean).sort((a, b) => {
  // GK first when position text is known; otherwise keep upstream order
  // (lineupPosition ordinal order is preserved by the stable sort).
  const rank = (p) => (/goalkeeper/i.test(p.position ?? '') ? 0 : 1);
  return rank(a) - rank(b);
});

// Lineup side split assumption (documented in README): when rows carry no
// teamId/team/side, the flat starting list is home XI first, then away XI
// (first 11 / next 11). Substitutes with no identifiable side are dropped
// rather than shown on the wrong team.
export function normalizeLineups(data, match = null) {
  const empty = { homeFormation: null, awayFormation: null, home: [], away: [], homeSubs: [], awaySubs: [] };
  if (!data || (Array.isArray(data) && data.length === 0)) return empty;
  const d = isObj(data) ? data : { startingLineups: data };

  const sideBlock = (side) => {
    const block = d[side] ?? d[`${side}Team`];
    if (isObj(block)) {
      return {
        formation: str(block.formation),
        starters: asArray(block.startingLineups ?? block.lineup ?? block.players ?? block.starting ?? []),
        subs: asArray(block.substitutes ?? block.subs ?? block.bench ?? []),
      };
    }
    return {
      formation: str(d[`${side}Formation`]),
      starters: asArray(d[`${side}StartingLineups`] ?? d[`${side}Lineup`] ?? []),
      subs: asArray(d[`${side}Substitutes`] ?? d[`${side}Subs`] ?? []),
    };
  };

  let home = sideBlock('home');
  let away = sideBlock('away');
  home.formation = home.formation ?? str(d.homeFormation);
  away.formation = away.formation ?? str(d.awayFormation);

  if (home.starters.length === 0 && away.starters.length === 0) {
    // Flat list variants: startingLineups: [...] or {home:[...], away:[...]}
    const flat = d.startingLineups ?? d.lineups ?? d.players;
    if (isObj(flat) && (Array.isArray(flat.home) || Array.isArray(flat.away))) {
      home.starters = flat.home ?? [];
      away.starters = flat.away ?? [];
    } else if (Array.isArray(flat)) {
      const tagged = flat.filter((p) => sideOf(p, match) !== 'unknown');
      if (tagged.length > 0) {
        home.starters = flat.filter((p) => sideOf(p, match) === 'home');
        away.starters = flat.filter((p) => sideOf(p, match) === 'away');
      } else {
        home.starters = flat.slice(0, 11);
        away.starters = flat.slice(11, 22);
      }
    }
  }
  if (home.subs.length === 0 && away.subs.length === 0) {
    const flatSubs = d.substitutes ?? d.subs ?? d.bench;
    if (isObj(flatSubs) && (Array.isArray(flatSubs.home) || Array.isArray(flatSubs.away))) {
      home.subs = flatSubs.home ?? [];
      away.subs = flatSubs.away ?? [];
    } else if (Array.isArray(flatSubs)) {
      home.subs = flatSubs.filter((p) => sideOf(p, match) === 'home');
      away.subs = flatSubs.filter((p) => sideOf(p, match) === 'away');
      // Untagged substitutes: side unknown -> dropped (see assumption above).
    }
  }

  return {
    homeFormation: home.formation,
    awayFormation: away.formation,
    home: sortPlayers(home.starters.map(normalizePlayer)),
    away: sortPlayers(away.starters.map(normalizePlayer)),
    homeSubs: sortPlayers(home.subs.map(normalizePlayer)),
    awaySubs: sortPlayers(away.subs.map(normalizePlayer)),
  };
}

export function normalizeStats(data) {
  let rows = [];
  if (Array.isArray(data)) rows = data;
  else if (isObj(data)) {
    rows = asArray(data.match?.fullTime)
      .concat(asArray(data.fullTime))
      .concat(asArray(data.statistics))
      .concat(asArray(data.stats));
    if (rows.length === 0 && isObj(data.statistics)) {
      rows = Object.entries(data.statistics).map(([type, v]) => (isObj(v) ? { type, ...v } : { type, home: v }));
    }
  }
  const seen = new Set();
  const out = [];
  for (const r of rows) {
    if (!isObj(r)) continue;
    const label = str(r.type) ?? str(r.label) ?? str(r.name);
    if (!label || seen.has(normalizeKey(label))) continue;
    seen.add(normalizeKey(label));
    out.push({
      label,
      labelFa: STAT_FA[normalizeKey(label)] ?? label,
      home: str(r.home) ?? str(r.homeValue) ?? '',
      away: str(r.away) ?? str(r.awayValue) ?? '',
    });
  }
  return out;
}

// ---------------------------------------------------------------------------
// Cache: Cloudflare Cache API keyed by upstream URL, in-memory fallback
// (tests / non-Worker runtimes). Only successful upstream JSON is cached.
// ---------------------------------------------------------------------------
const memoryCache = new Map(); // url -> {expiresAt, body}
const rateBuckets = new Map(); // ip -> {windowStart, count}

export function _resetForTests() {
  memoryCache.clear();
  rateBuckets.clear();
  if (typeof _resetFcmForTests === 'function') _resetFcmForTests();
}

async function cacheGet(url) {
  const cache = globalThis.caches?.default;
  if (cache) {
    try {
      const hit = await cache.match(new Request(url));
      if (hit) return await hit.json();
    } catch { /* fall through to memory */ }
  }
  const entry = memoryCache.get(url);
  if (entry && entry.expiresAt > Date.now()) return entry.body;
  if (entry) memoryCache.delete(url);
  return null;
}

async function cachePut(url, body, ttlSeconds, ctx) {
  memoryCache.set(url, { expiresAt: Date.now() + ttlSeconds * 1000, body });
  const cache = globalThis.caches?.default;
  if (cache) {
    try {
      const res = new Response(JSON.stringify(body), {
        headers: { 'Content-Type': 'application/json', 'Cache-Control': `public, max-age=${ttlSeconds}` },
      });
      const put = cache.put(new Request(url), res);
      if (ctx?.waitUntil) ctx.waitUntil(put.catch(() => {}));
      else await put;
    } catch { /* memory copy already stored */ }
  }
}

class UpstreamError extends Error {
  constructor(message, status = 502) {
    super(message);
    this.status = status;
  }
}

async function upstream(env, ctx, path, ttlSeconds) {
  const url = `${UPSTREAM_BASE}${path}`;
  const cached = await cacheGet(url);
  if (cached != null) return cached;

  let res;
  try {
    res = await fetch(url, {
      headers: {
        Authorization: `Bearer ${env.GOAL_API_KEY}`,
        Accept: 'application/json',
      },
    });
  } catch {
    throw new UpstreamError('upstream unreachable');
  }
  if (!res.ok) throw new UpstreamError(`upstream responded ${res.status}`);
  let body;
  try {
    body = await res.json();
  } catch {
    throw new UpstreamError('upstream returned invalid JSON');
  }
  if (isObj(body) && body.success === false) throw new UpstreamError('upstream reported failure');
  const data = isObj(body) && 'data' in body ? body.data : body;
  if (ttlSeconds > 0) await cachePut(url, data, ttlSeconds, ctx);
  return data;
}

// Best-effort variant for aggregate sections: failure -> null, never throws.
async function upstreamSoft(env, ctx, path, ttlSeconds) {
  try {
    return await upstream(env, ctx, path, ttlSeconds);
  } catch {
    return null;
  }
}

// ---------------------------------------------------------------------------
// League resolution
// ---------------------------------------------------------------------------
async function resolveLeague(env, ctx, def) {
  if (def.knownId) return { ...def, id: def.knownId };
  const data = await upstream(env, ctx, `/leagues?search=${encodeURIComponent(def.search)}`, 24 * 3600);
  const candidates = asArray(data, ['leagues']).map((l) => normalizeLeague(l)).filter((l) => l?.id);
  if (candidates.length === 0) return null;
  const exact = candidates.find((l) => normalizeKey(l.name) === normalizeKey(def.name)
    && (!l.country || normalizeKey(l.country) === normalizeKey(def.country)));
  const alias = candidates.find((l) => def.aliases.includes(normalizeKey(l.name))
    && (!l.country || normalizeKey(l.country) === normalizeKey(def.country) || def.key === 'ucl'));
  const byCountry = candidates.find((l) => normalizeKey(l.country) === normalizeKey(def.country));
  const picked = exact ?? alias ?? byCountry ?? candidates[0];
  return { ...def, id: picked.id, name: picked.name ?? def.name, country: picked.country ?? def.country };
}

async function resolveMajorLeagues(env, ctx) {
  const settled = await Promise.allSettled(MAJOR_LEAGUES.map((def) => resolveLeague(env, ctx, def)));
  return settled
    .map((s, i) => (s.status === 'fulfilled' ? s.value : null) ?? (MAJOR_LEAGUES[i].knownId ? { ...MAJOR_LEAGUES[i], id: MAJOR_LEAGUES[i].knownId } : null))
    .filter(Boolean);
}

function majorRank(match, majors) {
  const byId = majors.findIndex((l) => l.id && l.id === match.leagueId);
  if (byId >= 0) return byId;
  const name = normalizeKey(match.leagueName);
  const byName = majors.findIndex((l) => l.aliases.includes(name)
    && (!match.country || normalizeKey(match.country) === normalizeKey(l.country) || l.key === 'ucl'));
  return byName >= 0 ? byName : majors.length;
}

// ---------------------------------------------------------------------------
// League / team detail normalizers (defensive; OpenAPI shapes verified
// 2026-12-30: TopScorer has NO player/team ids, only names; Player has
// type/number/age/country; TeamStatistics is free-form with overall/away...)
// ---------------------------------------------------------------------------
export function normalizeTopScorers(data) {
  return asArray(data, ['topScorers', 'scorers']).map((r) => {
    if (!isObj(r)) return null;
    const playerName = str(r.playerName) ?? (isObj(r.player) ? str(r.player.name) : str(r.player)) ?? str(r.name);
    if (!playerName) return null;
    const teamName = str(r.teamName) ?? (isObj(r.team) ? str(r.team.name) : str(r.team));
    return {
      rank: toInt(r.playerPlace ?? r.rank ?? r.place),
      player: { id: str(r.playerId) ?? (isObj(r.player) ? str(r.player.id) : null), name: playerName },
      team: { id: str(r.teamId) ?? (isObj(r.team) ? str(r.team.id) : null), name: teamName, nameFa: teamNameFa(teamName) },
      goals: toInt(r.goals),
      assists: toInt(r.assists),
      penaltyGoals: toInt(r.penaltyGoals),
    };
  }).filter(Boolean).sort((a, b) => (b.goals ?? 0) - (a.goals ?? 0));
}

export function normalizeSquad(data) {
  let rows = asArray(data, ['players', 'squad']);
  if (rows.length === 0 && isObj(data) && isObj(data.groupedByType)) {
    rows = Object.values(data.groupedByType).flatMap((v) => (Array.isArray(v) ? v : []));
  }
  const seen = new Set();
  return rows.map((p) => {
    if (!isObj(p)) return null;
    const name = str(p.name) ?? str(p.playerName)
      ?? ([str(p.firstName), str(p.lastName)].filter(Boolean).join(' ') || null);
    if (!name || seen.has(name)) return null;
    seen.add(name);
    return {
      id: str(p.id) ?? str(p.playerId),
      name,
      position: str(p.type) ?? str(p.position) ?? str(p.playerPosition),
      number: toInt(p.number ?? p.shirtNumber ?? p.jerseyNumber),
      age: toInt(p.age),
      nationality: str(p.country) ?? str(p.nationality),
    };
  }).filter(Boolean);
}

export function normalizeTeamDetail(data, fallbackId = null) {
  const t = isObj(data) ? (isObj(data.team) ? data.team : data) : {};
  const name = str(t.name) ?? str(t.teamName);
  return {
    id: str(t.id) ?? str(t.teamId) ?? fallbackId,
    name,
    nameFa: teamNameFa(name),
    country: countryOf(t),
    founded: str(t.founded),
    venue: str(t.venueName) ?? str(t.venue) ?? (isObj(t.venue) ? str(t.venue.name) : null),
    venueCity: str(t.venueCity),
    venueCapacity: toInt(t.venueCapacity),
    logo: str(t.badge) ?? str(t.logo) ?? str(t.image),
  };
}

export function normalizeTeamStats(data) {
  if (!isObj(data)) return null;
  const s = isObj(data.overall) ? data.overall : isObj(data.total) ? data.total : data;
  const played = toInt(s.played ?? s.matchesPlayed ?? s.games);
  const won = toInt(s.wins ?? s.won ?? s.W);
  const drawn = toInt(s.draws ?? s.drawn ?? s.D);
  const lost = toInt(s.losses ?? s.lost ?? s.L);
  if ([played, won, drawn, lost].every((v) => v == null)) return null;
  return {
    played, won, drawn, lost,
    gf: toInt(s.goalsFor ?? s.gf ?? s.GF),
    ga: toInt(s.goalsAgainst ?? s.ga ?? s.GA),
    points: toInt(s.points ?? s.pts),
  };
}

const byKickoffAsc = (a, b) => String(a.kickoffUtc ?? '').localeCompare(String(b.kickoffUtc ?? ''));

// ---------------------------------------------------------------------------
// FCM (HTTP v1) sender for GOAL API webhooks.
// Env: WEBHOOK_SECRET (shared secret header X-Webhook-Secret) and
// FCM_SERVICE_ACCOUNT_JSON (Firebase service-account JSON, as a Worker
// secret). Neither is required for the read API; without them the webhook
// route answers 503 and sends nothing. No fake sends anywhere.
// ---------------------------------------------------------------------------
export function normalizeWebhookEvent(body) {
  if (!isObj(body)) return null;
  const d = isObj(body.data) ? body.data : isObj(body.match) ? body.match : body;
  const rawType = normalizeKey(body.type ?? body.event ?? body.eventType ?? d.type ?? d.event);
  let type = 'update';
  if (rawType.includes('goal')) type = 'goal';
  else if (rawType.includes('kickoff') || rawType.includes('kick off') || rawType.includes('started') || rawType.includes('start')) type = 'kickoff';
  else if (rawType.includes('full') || rawType.includes('finish') || rawType.includes('ended') || rawType.includes('end')) type = 'fulltime';
  else if (rawType.includes('half')) type = 'halftime';
  const match = isObj(d.match) ? d.match : d;
  const homeName = str(match.homeTeamName) ?? (isObj(match.homeTeam) ? str(match.homeTeam.name) : str(match.homeTeam)) ?? str(d.homeTeamName);
  const awayName = str(match.awayTeamName) ?? (isObj(match.awayTeam) ? str(match.awayTeam.name) : str(match.awayTeam)) ?? str(d.awayTeamName);
  return {
    type,
    matchId: str(d.matchId) ?? str(d.fixtureId) ?? str(match.id) ?? str(match.fixtureId) ?? str(body.matchId),
    homeTeamId: str(match.homeTeamId) ?? (isObj(match.homeTeam) ? str(match.homeTeam.id) : null) ?? str(d.homeTeamId),
    awayTeamId: str(match.awayTeamId) ?? (isObj(match.awayTeam) ? str(match.awayTeam.id) : null) ?? str(d.awayTeamId),
    homeName, awayName,
    homeScore: toInt(match.homeTeamScore ?? match.homeScore ?? d.homeScore),
    awayScore: toInt(match.awayTeamScore ?? match.awayScore ?? d.awayScore),
    minute: cleanMinute(d.minute ?? match.matchMinute ?? match.minute),
    scorer: str(d.scorer) ?? str(d.homeScorer) ?? str(d.awayScorer) ?? str(d.playerName),
  };
}

const fcmTopic = (prefix, id) => (id ? `${prefix}_${String(id).replace(/[^a-zA-Z0-9\-_.~%]/g, '_')}` : null);

export function buildFcmMessage(topic, event) {
  const fa = (n) => teamNameFa(n) ?? n ?? '';
  const score = event.homeScore != null && event.awayScore != null
    ? `${fa(event.homeName)} ${event.homeScore} - ${event.awayScore} ${fa(event.awayName)}` : null;
  const titles = { goal: '⚽ گل!', kickoff: 'شروع بازی', fulltime: 'پایان بازی', halftime: 'پایان نیمه اول', update: 'به‌روزرسانی بازی' };
  const bodyParts = [score ?? `${fa(event.homeName)} - ${fa(event.awayName)}`.trim()];
  if (event.type === 'goal' && event.scorer) bodyParts.push(event.scorer);
  if (event.minute) bodyParts.push(`دقیقه ${event.minute}`);
  return {
    message: {
      topic,
      notification: { title: titles[event.type] ?? titles.update, body: bodyParts.filter(Boolean).join(' · ') },
      data: {
        type: event.type,
        matchId: String(event.matchId ?? ''),
        homeTeamId: String(event.homeTeamId ?? ''),
        awayTeamId: String(event.awayTeamId ?? ''),
        homeScore: event.homeScore == null ? '' : String(event.homeScore),
        awayScore: event.awayScore == null ? '' : String(event.awayScore),
        minute: String(event.minute ?? ''),
      },
      android: { priority: 'HIGH' },
    },
  };
}

const b64url = (bytes) => {
  let bin = '';
  for (const b of new Uint8Array(bytes)) bin += String.fromCharCode(b);
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
};
const b64urlText = (text) => b64url(new TextEncoder().encode(text));

export async function signServiceAccountJwt(serviceAccount, nowSeconds = Math.floor(Date.now() / 1000)) {
  const header = { alg: 'RS256', typ: 'JWT' };
  const claims = {
    iss: serviceAccount.client_email,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    iat: nowSeconds,
    exp: nowSeconds + 3600,
  };
  const unsigned = `${b64urlText(JSON.stringify(header))}.${b64urlText(JSON.stringify(claims))}`;
  const pem = String(serviceAccount.private_key ?? '').replace(/-----[^-]+-----/g, '').replace(/\s+/g, '');
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    'pkcs8', der.buffer, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign'],
  );
  const signature = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(unsigned));
  return `${unsigned}.${b64url(signature)}`;
}

let fcmTokenCache = { token: null, expiresAt: 0 };
export function _resetFcmForTests() { fcmTokenCache = { token: null, expiresAt: 0 }; }

async function fcmAccessToken(serviceAccount) {
  if (fcmTokenCache.token && fcmTokenCache.expiresAt > Date.now() + 60_000) return fcmTokenCache.token;
  const jwt = await signServiceAccountJwt(serviceAccount);
  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: jwt,
    }).toString(),
  });
  if (!res.ok) throw new Error(`fcm oauth responded ${res.status}`);
  const body = await res.json();
  if (!body.access_token) throw new Error('fcm oauth returned no access_token');
  fcmTokenCache = { token: body.access_token, expiresAt: Date.now() + (toInt(body.expires_in) ?? 3600) * 1000 };
  return body.access_token;
}

async function sendFcm(env, event) {
  let serviceAccount;
  try {
    serviceAccount = JSON.parse(env.FCM_SERVICE_ACCOUNT_JSON);
  } catch {
    throw new Error('FCM_SERVICE_ACCOUNT_JSON is not valid JSON');
  }
  if (!serviceAccount.project_id || !serviceAccount.client_email || !serviceAccount.private_key) {
    throw new Error('FCM_SERVICE_ACCOUNT_JSON missing project_id/client_email/private_key');
  }
  const accessToken = await fcmAccessToken(serviceAccount);
  const topics = [
    fcmTopic('match', event.matchId),
    fcmTopic('team', event.homeTeamId),
    fcmTopic('team', event.awayTeamId),
  ].filter(Boolean);
  let sent = 0;
  for (const topic of topics) {
    const res = await fetch(
      `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(serviceAccount.project_id)}/messages:send`,
      {
        method: 'POST',
        headers: { Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
        body: JSON.stringify(buildFcmMessage(topic, event)),
      },
    );
    if (!res.ok) throw new Error(`fcm send to ${topic} responded ${res.status}`);
    sent += 1;
  }
  return { sent, topics };
}

// ---------------------------------------------------------------------------
// HTTP plumbing
// ---------------------------------------------------------------------------
const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, X-Webhook-Secret',
};

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8', ...CORS },
  });
}

const errorJson = (status, code, message) => json({ error: { code, message } }, status);

function rateLimited(request, limit = 60, scope = 'api') {
  const ip = request.headers.get('CF-Connecting-IP')
    ?? request.headers.get('x-forwarded-for')?.split(',')[0]?.trim()
    ?? 'unknown';
  const key = `${scope}:${ip}`;
  const now = Date.now();
  const bucket = rateBuckets.get(key);
  if (!bucket || now - bucket.windowStart >= 60_000) {
    rateBuckets.set(key, { windowStart: now, count: 1 });
    return false;
  }
  bucket.count += 1;
  return bucket.count > limit;
}

function tehranToday() {
  // en-CA gives YYYY-MM-DD
  return new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Tehran' }).format(new Date());
}

const isValidDate = (d) => /^\d{4}-\d{2}-\d{2}$/.test(d ?? '')
  && !Number.isNaN(Date.parse(`${d}T00:00:00Z`))
  && new Date(`${d}T00:00:00Z`).toISOString().slice(0, 10) === d;

// ---------------------------------------------------------------------------
// Routes
// ---------------------------------------------------------------------------
async function handleFixtures(env, ctx, url) {
  const date = url.searchParams.get('date');
  if (!isValidDate(date)) return errorJson(400, 'bad_request', 'date must be YYYY-MM-DD');
  const today = tehranToday();
  const ttl = date === today ? 180 : date < today ? 6 * 3600 : 3600;

  const majors = await resolveMajorLeagues(env, ctx);
  if (majors.length === 0) return errorJson(502, 'upstream', 'could not resolve leagues');

  const settled = await Promise.allSettled(majors.map(async (league) => {
    const data = await upstream(env, ctx, `/fixtures/date/${date}?leagueId=${encodeURIComponent(league.id)}&limit=100`, ttl);
    const matches = asArray(data, ['fixtures', 'matches'])
      .map((f) => normalizeMatch(f, league))
      .filter((m) => m?.id)
      .sort((a, b) => String(a.kickoffUtc ?? '').localeCompare(String(b.kickoffUtc ?? '')));
    return { id: league.id, name: league.name, nameFa: league.nameFa, country: league.country, matches };
  }));

  const leagues = settled.filter((s) => s.status === 'fulfilled').map((s) => s.value);
  if (leagues.length === 0) return errorJson(502, 'upstream', 'fixtures upstream failed');
  // Only leagues that actually play that day; major order (Iran first) kept.
  return json({ date, leagues: leagues.filter((l) => l.matches.length > 0) });
}

async function handleLive(env, ctx) {
  const [data, majors] = await Promise.all([
    upstream(env, ctx, '/fixtures/live', 30).catch(() => null),
    resolveMajorLeagues(env, ctx).catch(() => []),
  ]);
  if (data == null) return errorJson(502, 'upstream', 'live upstream failed');
  const matches = asArray(data, ['fixtures', 'matches'])
    .map((f) => normalizeMatch(f))
    .filter((m) => m?.id)
    // Include ALL live matches, major leagues first (per spec).
    .sort((a, b) => majorRank(a, majors) - majorRank(b, majors)
      || String(a.kickoffUtc ?? '').localeCompare(String(b.kickoffUtc ?? '')));
  return json({ matches });
}

async function handleLeagues(env, ctx) {
  const majors = await resolveMajorLeagues(env, ctx);
  if (majors.length === 0) return errorJson(502, 'upstream', 'could not resolve leagues');
  return json({
    leagues: majors.map((l) => ({ id: l.id, key: l.key, name: l.name, nameFa: l.nameFa, country: l.country })),
  });
}

async function handleStandings(env, ctx, url) {
  const leagueId = url.searchParams.get('leagueId');
  if (!leagueId) return errorJson(400, 'bad_request', 'leagueId is required');
  const data = await upstream(env, ctx, `/standings/${encodeURIComponent(leagueId)}`, 30 * 60)
    .catch(() => null);
  if (data == null) return errorJson(502, 'upstream', 'standings upstream failed');
  return json({ leagueId, rows: normalizeStandings(data, leagueId) });
}

async function handleMatch(env, ctx, url) {
  const id = url.searchParams.get('id');
  if (!id) return errorJson(400, 'bad_request', 'id is required');
  const enc = encodeURIComponent(id);
  const ttl = 60;

  const [fixtureData, eventsData, cardsData, subsData, lineupsData, statsData] = await Promise.all([
    upstreamSoft(env, ctx, `/fixtures/${enc}`, ttl),
    upstreamSoft(env, ctx, `/fixtures/${enc}/events`, ttl),
    upstreamSoft(env, ctx, `/fixtures/${enc}/cards`, ttl),
    upstreamSoft(env, ctx, `/fixtures/${enc}/substitutions`, ttl),
    upstreamSoft(env, ctx, `/fixtures/${enc}/lineups`, ttl),
    upstreamSoft(env, ctx, `/fixtures/${enc}/statistics`, ttl),
  ]);
  if (fixtureData == null) return errorJson(502, 'upstream', 'match upstream failed');

  // /fixtures/:id may return the fixture object or a one-item list.
  const rawFixture = Array.isArray(fixtureData) ? fixtureData[0] : (fixtureData.fixture ?? fixtureData);
  const match = normalizeMatch(rawFixture);
  if (!match?.id) return errorJson(502, 'upstream', 'match upstream returned no fixture');

  let h2h = [];
  if (match.home.id && match.away.id) {
    const h2hData = await upstreamSoft(
      env, ctx,
      `/h2h/${encodeURIComponent(match.home.id)}/${encodeURIComponent(match.away.id)}`,
      ttl,
    );
    if (h2hData != null) {
      h2h = asArray(h2hData, ['fixtures', 'matches', 'h2h'])
        .map((f) => normalizeMatch(f))
        .filter((m) => m?.id && m.id !== match.id)
        .slice(0, 10);
    }
  }

  return json({
    match,
    events: normalizeEvents(
      { events: eventsData ?? [], cards: cardsData ?? [], substitutions: subsData ?? [] },
      match,
    ),
    lineups: normalizeLineups(lineupsData, match),
    stats: normalizeStats(statsData),
    h2h,
  });
}

async function handleSearch(env, ctx, url) {
  const q = url.searchParams.get('q')?.trim();
  if (!q) return errorJson(400, 'bad_request', 'q is required');
  const enc = encodeURIComponent(q);
  const ttl = 3600;
  const [leaguesData, playersData, teamsData] = await Promise.all([
    upstreamSoft(env, ctx, `/leagues?search=${enc}`, ttl),
    upstreamSoft(env, ctx, `/players/search?q=${enc}`, ttl),
    // /teams?search= is undocumented; failure simply means no team results.
    upstreamSoft(env, ctx, `/teams?search=${enc}`, ttl),
  ]);
  if (leaguesData == null && playersData == null && teamsData == null) {
    return errorJson(502, 'upstream', 'search upstream failed');
  }
  const leagues = asArray(leaguesData ?? [], ['leagues'])
    .map((l) => normalizeLeague(l))
    .filter((l) => l?.id)
    .map(({ id, name, nameFa, country, logo }) => ({ id, name, nameFa, country, logo }));
  const teams = asArray(teamsData ?? [], ['teams']).map((t) => {
    if (!isObj(t)) return null;
    const name = str(t.name) ?? str(t.teamName);
    return name ? { id: str(t.id) ?? str(t.teamId), name, nameFa: teamNameFa(name), logo: str(t.badge) ?? str(t.logo) } : null;
  }).filter(Boolean);
  const players = asArray(playersData ?? [], ['players']).map((p) => {
    if (!isObj(p)) return null;
    const name = str(p.name) ?? str(p.playerName) ?? str(p.fullName)
      ?? ([str(p.firstName), str(p.lastName)].filter(Boolean).join(' ') || null);
    return name ? { id: str(p.id) ?? str(p.playerId), name } : null;
  }).filter(Boolean);
  return json({ leagues, teams, players });
}


async function handleLeague(env, ctx, url) {
  const id = url.searchParams.get('id');
  if (!id) return errorJson(400, 'bad_request', 'id is required');
  const enc = encodeURIComponent(id);
  // NOTE (verified live 2026-12-30): /leagues/:id/fixtures?limit=100 returns
  // the END of the season (Mar-May), not the next matches, and no past ones.
  // So near-term past/upcoming come from a date-range /fixtures query plus
  // /leagues/:id/results, merged with the league fixtures page. All cached.
  const day = (offset) => new Date(Date.now() + offset * 86400_000).toISOString().slice(0, 10);
  const [leagueData, fixturesData, rangeData, resultsData, standingsData, scorersData] = await Promise.all([
    upstreamSoft(env, ctx, `/leagues/${enc}`, 3600),
    upstreamSoft(env, ctx, `/leagues/${enc}/fixtures?limit=100`, 1800),
    upstreamSoft(env, ctx, `/fixtures?leagueId=${enc}&from=${day(-21)}&to=${day(21)}&limit=100`, 1800),
    upstreamSoft(env, ctx, `/leagues/${enc}/results?limit=20`, 1800),
    upstreamSoft(env, ctx, `/standings/${enc}`, 1800),
    upstreamSoft(env, ctx, `/leagues/${enc}/top-scorers?limit=50`, 3600),
  ]);
  if ([leagueData, fixturesData, rangeData, resultsData, standingsData, scorersData].every((d) => d == null)) {
    return errorJson(502, 'upstream', 'league upstream failed');
  }
  const hint = MAJOR_LEAGUES.find((l) => l.knownId === id) ?? null;
  const leagueRaw = isObj(leagueData) ? (isObj(leagueData.league) ? leagueData.league : leagueData) : {};
  const league = normalizeLeague(leagueRaw, hint ? { ...hint, id } : { id });
  const seenIds = new Set();
  const matches = [rangeData, resultsData, fixturesData]
    .flatMap((d) => asArray(d ?? [], ['fixtures', 'matches', 'results']))
    .map((f) => normalizeMatch(f, { id, name: league.name, nameFa: league.nameFa, country: league.country }))
    .filter((m) => m?.id && !seenIds.has(m.id) && seenIds.add(m.id));
  const now = Date.now();
  const isPast = (m) => ['finished', 'live', 'halftime'].includes(m.status)
    || (m.kickoffUtc && Date.parse(m.kickoffUtc) < now);
  return json({
    league,
    standings: standingsData == null ? [] : normalizeStandings(standingsData, id),
    fixturesPast: matches.filter(isPast).sort((a, b) => byKickoffAsc(b, a)).slice(0, 20),
    fixturesUpcoming: matches.filter((m) => !isPast(m)).sort(byKickoffAsc).slice(0, 20),
    topScorers: scorersData == null ? [] : normalizeTopScorers(scorersData).slice(0, 30),
  });
}

async function handleTeam(env, ctx, url) {
  const id = url.searchParams.get('id');
  if (!id) return errorJson(400, 'bad_request', 'id is required');
  const enc = encodeURIComponent(id);
  const [teamData, playersData, upcomingData, resultsData, statsData] = await Promise.all([
    upstreamSoft(env, ctx, `/teams/${enc}?includePlayers=true`, 3600),
    upstreamSoft(env, ctx, `/teams/${enc}/players?limit=100`, 3600),
    upstreamSoft(env, ctx, `/teams/${enc}/upcoming?limit=20`, 1800),
    upstreamSoft(env, ctx, `/teams/${enc}/results?limit=20`, 1800),
    upstreamSoft(env, ctx, `/teams/${enc}/statistics`, 3600),
  ]);
  if ([teamData, playersData, upcomingData, resultsData, statsData].every((d) => d == null)) {
    return errorJson(502, 'upstream', 'team upstream failed');
  }
  let players = playersData == null ? [] : normalizeSquad(playersData);
  if (players.length === 0 && isObj(teamData)) {
    players = normalizeSquad(teamData.players ?? teamData.squad ?? []);
  }
  const toMatches = (data) => asArray(data ?? [], ['fixtures', 'matches', 'results'])
    .map((f) => normalizeMatch(f)).filter((m) => m?.id);
  return json({
    team: normalizeTeamDetail(teamData, id),
    players,
    fixtures: toMatches(upcomingData).sort(byKickoffAsc).slice(0, 20),
    results: toMatches(resultsData).sort((a, b) => byKickoffAsc(b, a)).slice(0, 20),
    stats: normalizeTeamStats(statsData),
  });
}

// WebSocket token: minted server-side so the API key never reaches the app.
// Free GOAL plan = 1 WS connection / 25 matches, so the app must default to
// polling and use WS only sparingly (documented in README). No caching:
// upstream tokens are single-use/short-lived. Extra rate limit: 10/min/IP.
async function handleWsToken(env, request) {
  if (rateLimited(request, 10, 'ws-token')) {
    return errorJson(429, 'rate_limited', 'too many ws-token requests, slow down');
  }
  let res;
  try {
    res = await fetch(`${UPSTREAM_BASE}/ws/token`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${env.GOAL_API_KEY}`, 'Content-Type': 'application/json', Accept: 'application/json' },
      body: '{}',
    });
  } catch {
    return errorJson(502, 'upstream', 'ws token upstream unreachable');
  }
  if (!res.ok) return errorJson(502, 'upstream', `ws token upstream responded ${res.status}`);
  let body;
  try { body = await res.json(); } catch { return errorJson(502, 'upstream', 'ws token upstream returned invalid JSON'); }
  const data = isObj(body) && isObj(body.data) ? body.data : body;
  const token = str(data?.token) ?? str(data?.wsToken);
  if (!token) return errorJson(502, 'upstream', 'ws token upstream returned no token');
  return json({ token, expiresIn: toInt(data.expiresIn ?? data.expires_in) ?? 60 });
}

async function handleGoalWebhook(env, request) {
  if (!env.WEBHOOK_SECRET) {
    return errorJson(503, 'not_configured', 'WEBHOOK_SECRET is not set on the Worker');
  }
  const provided = request.headers.get('X-Webhook-Secret') ?? '';
  // Length check first; constant-time-ish compare for equal lengths.
  let mismatch = provided.length !== env.WEBHOOK_SECRET.length;
  for (let i = 0; i < Math.min(provided.length, env.WEBHOOK_SECRET.length); i += 1) {
    if (provided.charCodeAt(i) !== env.WEBHOOK_SECRET.charCodeAt(i)) mismatch = true;
  }
  if (mismatch) return errorJson(401, 'unauthorized', 'invalid webhook secret');
  if (!env.FCM_SERVICE_ACCOUNT_JSON) {
    console.log('goalapi webhook received but FCM_SERVICE_ACCOUNT_JSON is not set; not sending push');
    return errorJson(503, 'fcm_not_configured', 'FCM_SERVICE_ACCOUNT_JSON secret is not set on the Worker');
  }
  let body;
  try { body = await request.json(); } catch { return errorJson(400, 'bad_request', 'webhook body must be JSON'); }
  const event = normalizeWebhookEvent(body);
  if (!event?.matchId) return errorJson(400, 'bad_request', 'webhook event has no match id');
  try {
    const { sent, topics } = await sendFcm(env, event);
    return json({ ok: true, type: event.type, matchId: event.matchId, sent, topics });
  } catch (err) {
    console.log(`fcm send failed: ${err.message}`);
    return errorJson(502, 'fcm_failed', 'push send failed');
  }
}

export default {
  async fetch(request, env = {}, ctx = {}) {
    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, '') || '/';

    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });

    const configured = Boolean(env.GOAL_API_KEY);
    if ((path === '/v1/health' || path === '/health') && request.method === 'GET') {
      return json({ ok: true, configured });
    }
    // Webhook is independent of the GOAL key; it has its own shared secret.
    if (path === '/v1/webhooks/goalapi') {
      if (request.method !== 'POST') return errorJson(405, 'method_not_allowed', 'only POST is supported');
      return handleGoalWebhook(env, request);
    }
    if (path === '/v1/ws-token') {
      if (request.method !== 'POST') return errorJson(405, 'method_not_allowed', 'only POST is supported');
      if (!configured) return errorJson(503, 'not_configured', 'GOAL_API_KEY secret is not set on the Worker');
      return handleWsToken(env, request);
    }
    if (request.method !== 'GET') return errorJson(405, 'method_not_allowed', 'only GET is supported');
    if (!configured) {
      return errorJson(503, 'not_configured', 'GOAL_API_KEY secret is not set on the Worker');
    }
    if (rateLimited(request)) {
      return errorJson(429, 'rate_limited', 'too many requests, slow down');
    }

    try {
      switch (path) {
        case '/v1/fixtures': return await handleFixtures(env, ctx, url);
        case '/v1/live': return await handleLive(env, ctx);
        case '/v1/leagues': return await handleLeagues(env, ctx);
        case '/v1/league': return await handleLeague(env, ctx, url);
        case '/v1/team': return await handleTeam(env, ctx, url);
        case '/v1/standings': return await handleStandings(env, ctx, url);
        case '/v1/match': return await handleMatch(env, ctx, url);
        case '/v1/search': return await handleSearch(env, ctx, url);
        default: return errorJson(404, 'not_found', 'unknown route');
      }
    } catch (err) {
      if (err instanceof UpstreamError) return errorJson(502, 'upstream', err.message);
      return errorJson(500, 'internal', 'internal error');
    }
  },
};
