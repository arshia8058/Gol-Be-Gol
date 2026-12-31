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

// Floats (ratings, pass accuracy). Upstream uses "N/A" for unknown -> null,
// never 0: an unknown rating is not a zero rating.
export function toFloat(v) {
  if (v == null || v === '') return null;
  const s = String(v).replace('%', '').trim();
  if (/^n\/?a$/i.test(s) || s === '-') return null;
  const n = Number(s);
  return Number.isFinite(n) ? n : null;
}

// "N/A" / "" -> null for string fields (nationality, dob, ...).
const naStr = (v) => {
  const s = str(v);
  return s == null || /^n\/?a$/i.test(s) ? null : s;
};

function asArray(data, keys = []) {
  if (Array.isArray(data)) return data;
  if (isObj(data)) {
    for (const k of keys) if (Array.isArray(data[k])) return data[k];
    for (const k of ['directMatches', 'fixtures', 'matches', 'results', 'items', 'rows', 'standings', 'table', 'leagues', 'teams', 'players', 'events', 'commentary', 'coaches', 'data']) {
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

// Form sequence ("WWDLW") when upstream provides one. The /form endpoint
// only gives an aggregate formGuide (W/D/L counts, no order), so a sequence
// is NEVER synthesized from counts — form stays null and formGuide is passed.
function formStringOf(r) {
  const raw = r.form ?? r.recentForm ?? r.formString ?? r.lastFive ?? r.formGuide?.sequence;
  if (Array.isArray(raw)) {
    const s = raw.map((x) => String(x).trim().charAt(0).toUpperCase()).join('');
    return /^[WDL]+$/.test(s) ? s : null;
  }
  const s = str(raw)?.replace(/[\s,-]/g, '').toUpperCase();
  return s && /^[WDL]+$/.test(s) ? s : null;
}

function formGuideOf(r) {
  const g = isObj(r.formGuide) ? r.formGuide : null;
  if (!g) return null;
  return {
    played: toInt(g.played), won: toInt(g.wins ?? g.won), drawn: toInt(g.draws ?? g.drawn),
    lost: toInt(g.losses ?? g.lost), points: toInt(g.points),
    percentage: toFloat(r.formPercentage ?? g.winPercentage),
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
    // overallPromotion is the upstream zone label, e.g.
    // "Promotion - Champions League (Group Stage)" / "Relegation - ...".
    const promotion = naStr(r.overallPromotion ?? r.promotion);
    return {
      position: toInt(r.overallLeaguePosition ?? r.position ?? r.rank) ?? i + 1,
      team: {
        id: str(teamRaw.id) ?? str(r.teamId),
        name,
        nameFa: teamNameFa(name),
        logo: str(teamRaw.badge) ?? str(teamRaw.logo) ?? str(r.teamBadge),
      },
      played: toInt(r.overallLeaguePlayed ?? r.played ?? r.matchesPlayed),
      won: toInt(r.overallLeagueW ?? r.won ?? r.wins ?? r.W),
      drawn: toInt(r.overallLeagueD ?? r.drawn ?? r.draws ?? r.D),
      lost: toInt(r.overallLeagueL ?? r.lost ?? r.losses ?? r.L),
      gf,
      ga,
      gd: toInt(r.overallLeagueGD ?? r.goalDifference ?? r.gd ?? r.GD) ?? (gf != null && ga != null ? gf - ga : null),
      points: toInt(r.overallLeaguePTS ?? r.points ?? r.pts ?? r.PTS),
      form: formStringOf(r),
      formGuide: formGuideOf(r),
      zone: zoneOfLabel(promotion),
      promotion,
    };
  }).filter(Boolean).sort((a, b) => a.position - b.position);
}

// Zone kind from an upstream promotion label; null = mid-table / unknown.
export function zoneOfLabel(label) {
  const s = normalizeKey(label);
  if (!s) return null;
  if (s.includes('relegation') && s.includes('play')) return 'relegation-playoff';
  if (s.includes('relegation')) return 'relegation';
  if (s.includes('champions league') || s.includes('europa') || s.includes('conference') || s.includes('european')) return 'european';
  if (s.includes('promotion') || s.includes('play off') || s.includes('playoff')) return 'promotion';
  return null;
}

// Merge /standings/:id/form (formGuide) and /standings/:id/zones (zone kind)
// into normalized rows, keyed by team id. Both are optional enrichments.
export function mergeStandingsEnrichment(rows, formData, zonesData) {
  const byTeam = new Map(rows.map((r) => [r.team.id, r]));
  for (const fr of asArray(formData ?? [], ['standings', 'rows'])) {
    if (!isObj(fr)) continue;
    const row = byTeam.get(str(fr.teamId) ?? (isObj(fr.team) ? str(fr.team.id) : null));
    if (!row) continue;
    row.form = row.form ?? formStringOf(fr);
    row.formGuide = row.formGuide ?? formGuideOf(fr);
  }
  const zones = isObj(zonesData) ? (isObj(zonesData.zones) ? zonesData.zones : zonesData) : {};
  const zoneKinds = {
    promotion: 'promotion', europeanQualification: 'european', european: 'european',
    relegation: 'relegation', relegationPlayoff: 'relegation-playoff',
  };
  for (const [key, kind] of Object.entries(zoneKinds)) {
    for (const zr of asArray(zones[key] ?? [])) {
      if (!isObj(zr)) continue;
      const row = byTeam.get(str(zr.teamId) ?? (isObj(zr.team) ? str(zr.team.id) : null));
      if (row && !row.zone) row.zone = kind;
    }
  }
  return rows;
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

// Match an event player name ("E. Simms", "J. Anthony") against lineup names
// ("Ellis Simms", "Jaidon Anthony"): exact normalized, or initial + surname.
function nameMatches(eventName, lineupName) {
  const a = normalizeKey(eventName);
  const b = normalizeKey(lineupName);
  if (!a || !b) return false;
  if (a === b) return true;
  const at = a.split(' ');
  const bt = b.split(' ');
  if (at.length >= 2 && bt.length >= 2 && at[at.length - 1] === bt[bt.length - 1]) {
    if (at[0].length === 1 && bt[0].startsWith(at[0])) return true;
    if (bt[0].length === 1 && at[0].startsWith(bt[0])) return true;
  }
  return false;
}

// Infer which side a player belongs to from the lineups (starters + subs).
// Substitution rows upstream often carry no team at all (real EPL sample:
// side was "unknown" for every sub), but the players are in the lineups.
export function sideFromLineups(playerNames, lineups) {
  if (!lineups) return 'unknown';
  const names = (Array.isArray(playerNames) ? playerNames : [playerNames]).filter(Boolean);
  const inSide = (players) => names.some((n) => (players ?? []).some((p) => nameMatches(n, p.name)));
  const home = inSide(lineups.home) || inSide(lineups.homeSubs);
  const away = inSide(lineups.away) || inSide(lineups.awaySubs);
  if (home && !away) return 'home';
  if (away && !home) return 'away';
  return 'unknown';
}

export function normalizeEvents({ events = [], cards = [], substitutions = [] } = {}, match = null, lineups = null) {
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
      side: homeScorer ? 'home' : awayScorer ? 'away' : sideFromLineups(scorer, lineups),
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
      side: homeFault ? 'home' : awayFault ? 'away' : sideFromLineups(player, lineups),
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
    const tagged = sideOf(s, match);
    out.push({
      minute: cleanMinute(s.time ?? s.minute),
      type: 'sub',
      side: tagged !== 'unknown' ? tagged : sideFromLineups([on, off], lineups),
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
    id: str(p.playerId) ?? str(p.id) ?? (isObj(p.player) ? str(p.player.id) : null),
    name,
    number: toInt(p.lineupNumber ?? p.number ?? p.shirtNumber ?? p.jerseyNumber),
    // playerPosition is a group string (Goalkeepers/Defenders/Midfielders/
    // Forwards) usable for pitch view; ordinal is lineupPosition (1=GK).
    position: str(p.playerPosition) ?? str(p.position) ?? str(p.type),
    ordinal: toInt(p.lineupPosition),
    // LineupEntry.playerImage upstream; null when not provided.
    image: str(p.playerImage) ?? str(p.image) ?? str(p.photo)
      ?? (isObj(p.player) ? str(p.player.image) : null),
    // No rating field in the LineupEntry schema; parsed defensively in
    // case upstream adds one. Null (not invented) when absent.
    rating: toFloat(p.rating ?? p.playerRating ?? p.lineupRating),
  };
}

// Coach from any upstream shape: LineupSide.coach is an ARRAY of
// LineupEntry; /coaches/team/:id returns Coach object(s) {id,name,country};
// some payloads use a plain string. Image only if upstream provides one.
export function normalizeCoach(data) {
  let c = data;
  if (Array.isArray(c)) c = c[0];
  if (isObj(c) && (Array.isArray(c.coaches) || isObj(c.coach))) c = normalizeCoach(c.coaches ?? c.coach);
  if (typeof c === 'string' && c.trim()) return { id: null, name: c.trim(), image: null, nationality: null };
  if (!isObj(c)) return null;
  const name = str(c.lineupPlayer) ?? str(c.name) ?? str(c.coachName)
    ?? ([str(c.firstName), str(c.lastName)].filter(Boolean).join(' ') || null);
  if (!name) return null;
  return {
    id: str(c.playerId) ?? str(c.id) ?? str(c.coachId),
    name,
    image: str(c.playerImage) ?? str(c.image) ?? str(c.photo),
    nationality: naStr(countryOf(c) ?? c.nationality),
    age: toInt(c.age),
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
  const empty = { homeFormation: null, awayFormation: null, homeCoach: null, awayCoach: null, home: [], away: [], homeSubs: [], awaySubs: [] };
  if (!data || (Array.isArray(data) && data.length === 0)) return empty;
  const d = isObj(data) ? data : { startingLineups: data };

  const sideBlock = (side) => {
    const block = d[side] ?? d[`${side}Team`];
    if (isObj(block)) {
      return {
        formation: str(block.formation),
        coach: normalizeCoach(block.coach ?? block.coaches),
        starters: asArray(block.startingLineups ?? block.lineup ?? block.players ?? block.starting ?? []),
        subs: asArray(block.substitutes ?? block.subs ?? block.bench ?? []),
      };
    }
    return {
      formation: str(d[`${side}Formation`]),
      coach: normalizeCoach(d[`${side}Coach`]),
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
    homeCoach: home.coach ?? null,
    awayCoach: away.coach ?? null,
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

// Commentary: upstream Commentary {time:"mm:ss", text, state}. Time is kept
// verbatim (mm:ss, not a minute number); sorted chronologically, capped to
// the most recent 300 entries so a live feed cannot bloat the response.
export function normalizeCommentary(data) {
  const rows = asArray(data ?? [], ['commentary', 'items']);
  const secs = (t) => {
    const m = String(t ?? '').match(/^(\d{1,3}):(\d{2})/);
    return m ? Number(m[1]) * 60 + Number(m[2]) : Number.MAX_SAFE_INTEGER;
  };
  const out = rows.map((r) => {
    if (!isObj(r)) return null;
    const text = str(r.text) ?? str(r.commentary) ?? str(r.description);
    if (!text) return null;
    return { time: str(r.time) ?? str(r.minute), text, state: naStr(r.state) };
  }).filter(Boolean).sort((a, b) => secs(a.time) - secs(b.time));
  return out.length > 300 ? out.slice(-300) : out;
}

// Head-to-head. Upstream /h2h/:a/:b returns an OBJECT:
// {team1Id, team1Name, team2Id, team2Name, directMatches:[RawMatch],
//  team1Recent, team2Recent} where RawMatch is snake_case
// (match_id, match_date, match_hometeam_name, match_hometeam_score,
//  team_home_badge, league_name, match_status free text like "Finished").
// The old code looked for fixtures/matches/h2h arrays, so h2h was always [].
// Legacy plain-array (Fixture shape) responses are still accepted.
export function normalizeH2h(data, match = null) {
  const rows = Array.isArray(data) ? data : asArray(data ?? [], ['directMatches', 'fixtures', 'matches', 'h2h']);
  const teamIdFor = (name) => {
    const k = teamKey(name);
    if (!k) return null;
    if (isObj(data)) {
      if (k === teamKey(data.team1Name)) return str(data.team1Id);
      if (k === teamKey(data.team2Name)) return str(data.team2Id);
    }
    if (match) {
      if (k === teamKey(match.home?.name)) return match.home.id;
      if (k === teamKey(match.away?.name)) return match.away.id;
    }
    return null;
  };
  const matchDate = match?.kickoffUtc ? match.kickoffUtc.slice(0, 10) : null;
  return rows.map((r) => {
    if (!isObj(r)) return null;
    if (r.match_hometeam_name == null && r.match_id == null) {
      return normalizeMatch(r); // legacy Fixture shape
    }
    const homeName = str(r.match_hometeam_name);
    const awayName = str(r.match_awayteam_name);
    const statusRaw = normalizeKey(r.match_status);
    const status = statusRaw.includes('finish') || statusRaw === 'ft' ? 'finished'
      : statusRaw.includes('postpon') ? 'postponed'
        : statusRaw.includes('cancel') ? 'cancelled'
          : statusRaw.includes('half') ? 'halftime'
            : statusRaw ? 'scheduled' : 'unknown';
    const date = str(r.match_date);
    const time = str(r.match_time);
    const kickoffUtc = date && /^\d{4}-\d{2}-\d{2}$/.test(date)
      ? `${date}T${(time && /^\d{1,2}:\d{2}/.test(time) ? time.slice(0, 5).padStart(5, '0') : '00:00')}:00.000Z`
      : null;
    return {
      id: str(r.match_id) ?? str(r.id),
      leagueId: null,
      leagueName: str(r.league_name),
      leagueNameFa: leagueNameFa(str(r.league_name), null),
      country: null,
      home: { id: teamIdFor(homeName), name: homeName, nameFa: teamNameFa(homeName), logo: str(r.team_home_badge) },
      away: { id: teamIdFor(awayName), name: awayName, nameFa: teamNameFa(awayName), logo: str(r.team_away_badge) },
      homeScore: status === 'scheduled' ? null : toInt(r.match_hometeam_score),
      awayScore: status === 'scheduled' ? null : toInt(r.match_awayteam_score),
      status,
      minute: null,
      period: str(r.match_status),
      kickoffUtc,
      venue: null,
      referee: null,
      leagueLogo: str(r.league_logo),
      _date: date,
    };
  }).filter((m) => {
    if (!m?.id) return false;
    if (match && m.id === match.id) return false;
    // Raw match_id is an upstream api id, not our fixture id, so the current
    // match is also excluded by same date + same pairing.
    if (match && matchDate && m._date === matchDate
      && teamKey(m.home.name) === teamKey(match.home?.name)
      && teamKey(m.away.name) === teamKey(match.away?.name)) return false;
    return true;
  }).map(({ _date, ...m }) => m).slice(0, 10);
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
    const id = str(p.id) ?? str(p.playerId);
    const key = id ?? name;
    if (!name || seen.has(key)) return null;
    seen.add(key);
    return {
      id,
      name,
      position: str(p.type) ?? str(p.position) ?? str(p.playerPosition),
      number: toInt(p.number ?? p.shirtNumber ?? p.jerseyNumber),
      age: toInt(p.age),
      nationality: naStr(countryOf(p) ?? p.nationality),
      image: str(p.image) ?? str(p.playerImage) ?? str(p.photo),
      rating: toFloat(p.rating),
      goals: toInt(p.goals),
      assists: toInt(p.assists),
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
// Player detail / top players (v2)
// Upstream Player is flat (image, type, number, age, birthdate, country,
// team{...}, plus flat stat fields). /players/:id/statistics returns grouped
// {basic, performance{rating,goals,assists,minutes,matchPlayed,...},
//  attacking, defending{tackles,...}, passing{keyPasses,...}, duels,
//  goalkeeper, recentMatches}. rating/passesAccuracy may be "N/A" -> null.
// Unknowns stay null; nothing is invented.
// ---------------------------------------------------------------------------
export function normalizePlayerDetail(playerData, statsData, fallbackId = null) {
  const p = isObj(playerData) ? (isObj(playerData.player) ? playerData.player : playerData) : {};
  const st = isObj(statsData) ? statsData : {};
  const basic = isObj(st.basic) ? st.basic : {};
  const perf = isObj(st.performance) ? st.performance : {};
  const atk = isObj(st.attacking) ? st.attacking : {};
  const def = isObj(st.defending) ? st.defending : {};
  const pas = isObj(st.passing) ? st.passing : {};
  const duels = isObj(st.duels) ? st.duels : {};
  const gk = isObj(st.goalkeeper) ? st.goalkeeper : {};
  const teamRaw = isObj(p.team) ? p.team : {};
  const teamName = str(teamRaw.name) ?? str(p.teamName) ?? (typeof basic.team === 'string' ? basic.team : null);
  const name = str(p.name) ?? str(p.playerName) ?? str(basic.name)
    ?? ([str(p.firstName), str(p.lastName)].filter(Boolean).join(' ') || null);
  // Prefer the flat Player field when upstream actually has it; fall back to
  // the grouped statistics value. "N/A" -> null either way.
  const pick = (...vals) => {
    for (const v of vals) { const n = toFloat(v); if (n != null) return n; }
    return null;
  };
  const pickInt = (...vals) => {
    const n = pick(...vals);
    return n == null ? null : Math.trunc(n);
  };
  // Live 2026-12-31: passesAccuracy is an accurate-passes COUNT, not a
  // percent (Mohamed Salah: passes 492, passesAccuracy 384 = 78.0%).
  // Convert only when it cannot be a percent and fits inside passes.
  const passes = pickInt(p.passes, pas.passes);
  const rawAccuracy = pick(p.passesAccuracy, pas.passesAccuracy);
  const passAccuracy = rawAccuracy == null ? null
    : rawAccuracy <= 100 ? rawAccuracy
      : (passes > 0 && rawAccuracy <= passes
        ? Math.round((rawAccuracy / passes) * 1000) / 10
        : null);
  // Flat minutes can be a placeholder 0 while grouped stats carry the real
  // value; a genuine 0 stays 0 because both sources would agree.
  const minutes = [pickInt(p.minutes), pickInt(perf.minutes)]
    .find((n) => n != null && n > 0) ?? pickInt(p.minutes, perf.minutes);
  return {
    player: {
      id: str(p.id) ?? str(p.playerId) ?? fallbackId,
      name,
      image: str(p.image) ?? str(p.playerImage) ?? str(basic.image),
      team: {
        id: str(teamRaw.id) ?? str(p.teamId),
        name: teamName,
        nameFa: teamNameFa(teamName),
        logo: str(teamRaw.badge) ?? str(teamRaw.logo) ?? str(basic.teamBadge),
      },
      nationality: naStr(countryOf(p) ?? p.nationality ?? basic.country),
      position: str(p.type) ?? str(p.position) ?? str(basic.position),
      number: toInt(p.number ?? basic.number),
      age: toInt(p.age ?? basic.age),
      dob: naStr(p.birthdate ?? p.dateOfBirth ?? p.dob ?? basic.birthdate),
      injured: naStr(p.injured ?? basic.injured),
      isCaptain: typeof p.isCaptain === 'boolean' ? p.isCaptain : (typeof basic.isCaptain === 'boolean' ? basic.isCaptain : null),
    },
    statistics: {
      rating: pick(p.rating, perf.rating),
      goals: pickInt(p.goals, perf.goals),
      assists: pickInt(p.assists, perf.assists),
      minutes,
      appearances: pickInt(p.matchPlayed, perf.matchPlayed, p.appearances),
      tackles: pickInt(p.tackles, def.tackles),
      interceptions: pickInt(p.interceptions, def.interceptions),
      clearances: pickInt(p.clearances, def.clearances),
      blocks: pickInt(p.blocks, def.blocks),
      keyPasses: pickInt(p.keyPasses, pas.keyPasses, atk.keyPasses),
      shots: pickInt(p.shotsTotal, atk.shotsTotal),
      passes,
      passAccuracy,
      crosses: pickInt(p.crossesTotal, pas.crossesTotal),
      duelsWon: pickInt(p.duelsWon, duels.duelsWon),
      dribbles: pickInt(p.dribbleSucc, duels.dribbleSucc),
      foulsCommitted: pickInt(p.foulsCommitted, def.foulsCommitted),
      yellowCards: pickInt(p.yellowCards, perf.yellowCards),
      redCards: pickInt(p.redCards, perf.redCards),
      saves: pickInt(p.saves, gk.saves),
      goalsConceded: pickInt(p.goalsConceded, atk.goalsConceded, gk.goalsConceded),
      penaltyGoals: pickInt(p.penScored, atk.penScored),
    },
  };
}

// TopPlayer: {rank,id,name,team(string),teamBadge,position,image,
// matchPlayed, <stat>: value}. The requested stat is its own key.
export function normalizeTopPlayers(data, stat) {
  return asArray(data ?? [], ['players', 'topPlayers']).map((r, i) => {
    if (!isObj(r)) return null;
    const name = str(r.name) ?? str(r.playerName);
    if (!name) return null;
    const teamName = isObj(r.team) ? str(r.team.name) : str(r.team) ?? str(r.teamName);
    const value = toFloat(r[stat] ?? r.value);
    return {
      rank: toInt(r.rank ?? r.playerPlace) ?? i + 1,
      id: str(r.id) ?? str(r.playerId),
      name,
      image: str(r.image) ?? str(r.playerImage),
      team: {
        id: isObj(r.team) ? str(r.team.id) : str(r.teamId),
        name: teamName,
        nameFa: teamNameFa(teamName),
        logo: str(r.teamBadge) ?? (isObj(r.team) ? str(r.team.badge) : null),
      },
      position: str(r.position) ?? str(r.type),
      number: toInt(r.number),
      appearances: toInt(r.matchPlayed ?? r.appearances ?? r.matches ?? r.apps ?? r.played),
      value,
      rating: stat === 'rating' ? value : toFloat(r.rating),
      goals: stat === 'goals' ? toInt(value) : toInt(r.goals),
      assists: stat === 'assists' ? toInt(value) : toInt(r.assists),
    };
  }).filter(Boolean).sort((a, b) => a.rank - b.rank);
}

// ---------------------------------------------------------------------------
// News: ESPN Soccer RSS. ESPN's RSS terms: display only feed content, link
// to the full article on espn.com with the feed URL, indicate content is
// provided by ESPN, no advertising in the content. We pass title/description
// through unaltered, keep the link, and attribute every response/item.
// ---------------------------------------------------------------------------
export const ESPN_SOCCER_RSS = 'https://www.espn.com/espn/rss/soccer/news';
export const NEWS_ATTRIBUTION = 'Content provided by ESPN. Read the full story on ESPN.';

const decodeXml = (s) => String(s ?? '')
  .replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, '$1')
  .replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"')
  .replace(/&apos;/g, "'").replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(Number(n)))
  .replace(/&#x([0-9a-fA-F]+);/g, (_, n) => String.fromCodePoint(parseInt(n, 16)))
  .replace(/&amp;/g, '&')
  .trim();

export function parseRss(xml) {
  const items = [];
  const itemRe = /<item[\s>]([\s\S]*?)<\/item>/g;
  let m;
  while ((m = itemRe.exec(String(xml ?? ''))) !== null) {
    const block = m[1];
    const tag = (name) => {
      const t = block.match(new RegExp(`<${name}(?:\\s[^>]*)?>([\\s\\S]*?)</${name}>`));
      return t ? decodeXml(t[1]) : null;
    };
    const title = tag('title');
    const link = tag('link');
    if (!title || !link) continue;
    const pub = tag('pubDate');
    const publishedAt = pub && !Number.isNaN(Date.parse(pub)) ? new Date(pub).toISOString() : null;
    items.push({
      title,
      description: tag('description'),
      link,
      publishedAt,
      source: 'ESPN',
      attribution: NEWS_ATTRIBUTION,
    });
  }
  return items;
}

// Transfer-topic filter: keyword match on the TITLE only. This is a
// news filter, not structured transfer data, and is labeled as such.
const TRANSFER_KEYWORDS = [
  'transfer', 'signs', 'signed', 'signing', 'loan', 'deal', 'joins', 'joined',
  'agree', 'agrees', 'agreed', 'bid', 'offer', 'fee', 'contract',
  'release clause', 'swap', 'target', 'talks', 'rumour', 'rumor', 'departure',
  'exit', 'sold', 'buy', 'sell', 'move', 'moves', 'clause', 'free agent',
  'medical', 'unveil', 'announce', 'complete', 'completes', 'set to join',
  'linked with', 'interest in', 'pursuit', 'swoop', 'recruit',
];
export function isTransferNews(title) {
  const t = ` ${normalizeKey(title)} `;
  return TRANSFER_KEYWORDS.some((k) => t.includes(` ${k} `) || t.includes(` ${k}s `));
}

// ---------------------------------------------------------------------------
// Fantasy pool pricing. Prices are VIRTUAL game currency, derived from real
// upstream stats by this documented formula — never presented as real market
// values: base by position (GK 4.0 / DEF 4.5 / MID 5.0 / FWD 5.5 / unknown
// 5.0) + max(0, rating-6.5)*1.2 + goals*0.15 + assists*0.10, clamped to
// [3.5, 15.0], rounded to 0.1. No stats -> position base only.
// ---------------------------------------------------------------------------
export const FANTASY_PRICE_FORMULA = 'virtual, derived from rating/goals: base(position GK4.0/DEF4.5/MID5.0/FWD5.5) + max(0,rating-6.5)*1.2 + goals*0.15 + assists*0.10, clamp 3.5-15.0';

export function fantasyPrice({ position, rating, goals, assists } = {}) {
  const pos = normalizeKey(position);
  const base = pos.startsWith('goalkeeper') ? 4.0
    : pos.startsWith('defender') ? 4.5
      : pos.startsWith('midfielder') ? 5.0
        : pos.startsWith('forward') ? 5.5 : 5.0;
  const hasStats = rating != null || goals != null || assists != null;
  const raw = base
    + (rating != null ? Math.max(0, rating - 6.5) * 1.2 : 0)
    + (goals ?? 0) * 0.15
    + (assists ?? 0) * 0.10;
  const price = Math.round(Math.min(15, Math.max(3.5, raw)) * 10) / 10;
  return { price, priceBasis: hasStats ? 'stats' : 'position-base' };
}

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

// Standings + form/zones enrichment (all cached 30m; enrichment failure
// leaves form/zone from the base rows only).
async function fetchStandingsRows(env, ctx, leagueId) {
  const enc = encodeURIComponent(leagueId);
  const [data, formData, zonesData] = await Promise.all([
    upstreamSoft(env, ctx, `/standings/${enc}`, 30 * 60),
    upstreamSoft(env, ctx, `/standings/${enc}/form`, 30 * 60),
    upstreamSoft(env, ctx, `/standings/${enc}/zones`, 30 * 60),
  ]);
  if (data == null) return null;
  return mergeStandingsEnrichment(normalizeStandings(data, leagueId), formData, zonesData);
}

async function handleStandings(env, ctx, url) {
  const leagueId = url.searchParams.get('leagueId');
  if (!leagueId) return errorJson(400, 'bad_request', 'leagueId is required');
  const rows = await fetchStandingsRows(env, ctx, leagueId);
  if (rows == null) return errorJson(502, 'upstream', 'standings upstream failed');
  return json({ leagueId, rows });
}

async function handleMatch(env, ctx, url) {
  const id = url.searchParams.get('id');
  if (!id) return errorJson(400, 'bad_request', 'id is required');
  const enc = encodeURIComponent(id);
  const ttl = 60;

  const [fixtureData, eventsData, cardsData, subsData, lineupsData, statsData, commentaryData] = await Promise.all([
    upstreamSoft(env, ctx, `/fixtures/${enc}`, ttl),
    upstreamSoft(env, ctx, `/fixtures/${enc}/events`, ttl),
    upstreamSoft(env, ctx, `/fixtures/${enc}/cards`, ttl),
    upstreamSoft(env, ctx, `/fixtures/${enc}/substitutions`, ttl),
    upstreamSoft(env, ctx, `/fixtures/${enc}/lineups`, ttl),
    upstreamSoft(env, ctx, `/fixtures/${enc}/statistics`, ttl),
    upstreamSoft(env, ctx, `/fixtures/${enc}/commentary`, ttl),
  ]);
  if (fixtureData == null) return errorJson(502, 'upstream', 'match upstream failed');

  // /fixtures/:id may return the fixture object or a one-item list.
  const rawFixture = Array.isArray(fixtureData) ? fixtureData[0] : (fixtureData.fixture ?? fixtureData);
  const match = normalizeMatch(rawFixture);
  if (!match?.id) return errorJson(502, 'upstream', 'match upstream returned no fixture');

  let h2h = [];
  if (match.home.id && match.away.id) {
    // H2H history barely changes; cache 6h to protect the free quota.
    const h2hData = await upstreamSoft(
      env, ctx,
      `/h2h/${encodeURIComponent(match.home.id)}/${encodeURIComponent(match.away.id)}`,
      6 * 3600,
    );
    if (h2hData != null) h2h = normalizeH2h(h2hData, match);
  }

  const lineups = normalizeLineups(lineupsData, match);
  // Real lineups payloads (verified live 2026-12-31, Fulham-Arsenal and
  // Aston Villa-Liverpool) carry formations/images but NO coach, while
  // /coaches/team/:id does return the coach (Mikel Arteta for Arsenal FC).
  // Enrich only the missing side(s), cached 6h; failure stays null.
  const coachFor = async (teamId) => (teamId
    ? normalizeCoach(await upstreamSoft(env, ctx, `/coaches/team/${encodeURIComponent(teamId)}`, 6 * 3600))
    : null);
  const [homeCoach, awayCoach] = await Promise.all([
    lineups.homeCoach ?? coachFor(match.home.id),
    lineups.awayCoach ?? coachFor(match.away.id),
  ]);
  lineups.homeCoach = homeCoach;
  lineups.awayCoach = awayCoach;
  return json({
    match,
    events: normalizeEvents(
      { events: eventsData ?? [], cards: cardsData ?? [], substitutions: subsData ?? [] },
      match,
      lineups,
    ),
    lineups,
    stats: normalizeStats(statsData),
    commentary: normalizeCommentary(commentaryData),
    h2h,
  });
}

// Search ranking (revised after live probing 2026-12-31): upstream search
// order is relevance-ranked (Mohamed Salah and Arsenal FC come first), so
// re-sorting players by exact-name buried them under obscure exact matches
// ("Salah" of Atletico Melilla). Players therefore keep upstream order.
// Teams/leagues keep exact/prefix ranking with upstream order as tiebreak,
// because upstream can list a women's/youth side first. Teams are deduped
// by normalized name preferring a known major club, a known country, then
// a logo, then upstream order -- NOT the shorter name: live, the duplicate
// "Arsenal" (logo, no country, empty squad) beat "Arsenal FC" (England)
// on length and the real club vanished from the top 20.
export function searchRank(query, name) {
  const q = normalizeKey(query);
  const n = normalizeKey(name);
  if (!q || !n) return 4;
  if (n === q || teamKey(name) === teamKey(query)) return 0;
  if (n.startsWith(q)) return 1;
  if (n.split(' ').some((w) => w.startsWith(q))) return 2;
  if (n.includes(q)) return 3;
  return 4;
}

const bySearchRank = (q) => (a, b) =>
  searchRank(q, a.name) - searchRank(q, b.name)
  || (a._idx ?? 0) - (b._idx ?? 0);

async function handleSearch(env, ctx, url) {
  const q = url.searchParams.get('q')?.trim();
  if (!q) return errorJson(400, 'bad_request', 'q is required');
  const enc = encodeURIComponent(q);
  const ttl = 3600;
  const [leaguesData, playersData, teamsData] = await Promise.all([
    upstreamSoft(env, ctx, `/leagues?search=${enc}`, ttl),
    upstreamSoft(env, ctx, `/players/search?q=${enc}`, ttl),
    upstreamSoft(env, ctx, `/teams?search=${enc}`, ttl),
  ]);
  if (leaguesData == null && playersData == null && teamsData == null) {
    return errorJson(502, 'upstream', 'search upstream failed');
  }
  const leagueSeen = new Set();
  const leagues = asArray(leaguesData ?? [], ['leagues'])
    .map((l, i) => ({ ...normalizeLeague(l), _idx: i }))
    .filter((l) => {
      if (!l?.id) return false;
      const key = `${normalizeKey(l.name)}|${normalizeKey(l.country)}`;
      if (leagueSeen.has(key)) return false;
      leagueSeen.add(key);
      return true;
    })
    .sort(bySearchRank(q))
    .slice(0, 20)
    .map(({ id, name, nameFa, country, logo }) => ({ id, name, nameFa, country, logo }));

  const teamByKey = new Map();
  asArray(teamsData ?? [], ['teams']).forEach((t, idx) => {
    if (!isObj(t)) return;
    const name = str(t.name) ?? str(t.teamName);
    if (!name) return;
    const candidate = {
      id: str(t.id) ?? str(t.teamId), name, nameFa: teamNameFa(name),
      logo: str(t.badge) ?? str(t.logo) ?? str(t.image),
      country: countryOf(t),
      _idx: idx,
    };
    const key = teamKey(name) || normalizeKey(name);
    const score = (x) => (TEAM_FA[teamKey(x.name)] ? 2 : 0) + (x.country ? 2 : 0) + (x.logo ? 1 : 0);
    const existing = teamByKey.get(key);
    // Strictly better only: on a tie the earlier upstream (relevance) wins.
    if (!existing || score(candidate) > score(existing)) {
      teamByKey.set(key, candidate);
    }
  });
  const teams = [...teamByKey.values()].sort(bySearchRank(q)).slice(0, 20)
    .map(({ _idx, ...t }) => t);

  const playerSeen = new Set();
  const players = asArray(playersData ?? [], ['players']).map((p) => {
    if (!isObj(p)) return null;
    const name = str(p.name) ?? str(p.playerName) ?? str(p.fullName)
      ?? ([str(p.firstName), str(p.lastName)].filter(Boolean).join(' ') || null);
    if (!name) return null;
    const id = str(p.id) ?? str(p.playerId);
    const key = id ?? normalizeKey(name);
    if (playerSeen.has(key)) return null;
    playerSeen.add(key);
    const teamRaw = isObj(p.team) ? p.team : {};
    const teamName = str(teamRaw.name) ?? str(p.teamName);
    return {
      id,
      name,
      image: str(p.image) ?? str(p.playerImage),
      team: teamName || teamRaw.id || p.teamId
        ? { id: str(teamRaw.id) ?? str(p.teamId), name: teamName, nameFa: teamNameFa(teamName), logo: str(teamRaw.badge) ?? str(teamRaw.logo) }
        : null,
      position: str(p.type) ?? str(p.position),
      number: toInt(p.number),
      nationality: naStr(countryOf(p) ?? p.nationality),
    };
  }).filter(Boolean).slice(0, 20); // upstream relevance order kept (see above)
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
    fetchStandingsRows(env, ctx, id),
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
    standings: standingsData ?? [],
    fixturesPast: matches.filter(isPast).sort((a, b) => byKickoffAsc(b, a)).slice(0, 20),
    fixturesUpcoming: matches.filter((m) => !isPast(m)).sort(byKickoffAsc).slice(0, 20),
    topScorers: scorersData == null ? [] : normalizeTopScorers(scorersData).slice(0, 30),
  });
}

async function handleTeam(env, ctx, url) {
  const id = url.searchParams.get('id');
  if (!id) return errorJson(400, 'bad_request', 'id is required');
  const enc = encodeURIComponent(id);
  const [teamData, playersData, upcomingData, resultsData, statsData, coachData] = await Promise.all([
    upstreamSoft(env, ctx, `/teams/${enc}?includePlayers=true`, 3600),
    upstreamSoft(env, ctx, `/teams/${enc}/players?limit=100`, 3600),
    upstreamSoft(env, ctx, `/teams/${enc}/upcoming?limit=20`, 1800),
    upstreamSoft(env, ctx, `/teams/${enc}/results?limit=20`, 1800),
    upstreamSoft(env, ctx, `/teams/${enc}/statistics`, 3600),
    upstreamSoft(env, ctx, `/coaches/team/${enc}`, 6 * 3600),
  ]);
  if ([teamData, playersData, upcomingData, resultsData, statsData, coachData].every((d) => d == null)) {
    return errorJson(502, 'upstream', 'team upstream failed');
  }
  let players = playersData == null ? [] : normalizeSquad(playersData);
  if (players.length === 0 && isObj(teamData)) {
    players = normalizeSquad(teamData.players ?? teamData.squad ?? []);
  }
  const toMatches = (data) => asArray(data ?? [], ['fixtures', 'matches', 'results'])
    .map((f) => normalizeMatch(f)).filter((m) => m?.id);
  const coach = normalizeCoach(coachData)
    ?? (isObj(teamData) ? normalizeCoach(teamData.coach ?? teamData.coaches) : null);
  return json({
    team: { ...normalizeTeamDetail(teamData, id), coach },
    coach,
    players,
    fixtures: toMatches(upcomingData).sort(byKickoffAsc).slice(0, 20),
    results: toMatches(resultsData).sort((a, b) => byKickoffAsc(b, a)).slice(0, 20),
    stats: normalizeTeamStats(statsData),
  });
}

async function handlePlayer(env, ctx, url) {
  const id = url.searchParams.get('id');
  if (!id) return errorJson(400, 'bad_request', 'id is required');
  const enc = encodeURIComponent(id);
  const ttl = 6 * 3600;
  const [playerData, statsData] = await Promise.all([
    upstreamSoft(env, ctx, `/players/${enc}`, ttl),
    upstreamSoft(env, ctx, `/players/${enc}/statistics`, ttl),
  ]);
  if (playerData == null && statsData == null) {
    return errorJson(502, 'upstream', 'player upstream failed');
  }
  return json(normalizePlayerDetail(playerData, statsData, id));
}

const TOP_STATS = ['rating', 'goals', 'assists', 'tackles', 'interceptions', 'keyPasses', 'saves', 'minutes'];

async function handleTopPlayers(env, ctx, url) {
  const stat = url.searchParams.get('stat') ?? 'rating';
  if (!TOP_STATS.includes(stat)) {
    return errorJson(400, 'bad_request', `stat must be one of ${TOP_STATS.join(', ')}`);
  }
  const leagueId = url.searchParams.get('leagueId');
  const teamId = url.searchParams.get('teamId');
  const ttl = 6 * 3600;

  // Upstream /players/top/:stat has NO league filter (only teamId). With a
  // leagueId we filter the global top list by that league's team names;
  // for goals/assists the league top-scorers list is the fallback source
  // (names only upstream, so id/image may be null there).
  if (leagueId && !teamId) {
    const rows = await fetchStandingsRows(env, ctx, leagueId);
    const teamKeys = new Set((rows ?? []).map((r) => teamKey(r.team.name)).filter(Boolean));
    const topData = await upstreamSoft(env, ctx, `/players/top/${stat}?limit=100`, ttl);
    let players = topData == null ? [] : normalizeTopPlayers(topData, stat)
      .filter((p) => teamKeys.has(teamKey(p.team.name)));
    let source = 'goal-api top players filtered by league teams';
    if (players.length === 0 && (stat === 'goals' || stat === 'assists')) {
      const scorersData = await upstreamSoft(
        env, ctx, `/leagues/${encodeURIComponent(leagueId)}/top-scorers?limit=50`, 3600,
      );
      if (scorersData != null) {
        players = normalizeTopScorers(scorersData)
          .sort((a, b) => (b[stat] ?? 0) - (a[stat] ?? 0))
          .map((s, i) => ({
            rank: i + 1, id: s.player.id, name: s.player.name, image: null,
            team: { ...s.team, logo: null }, position: null, number: null,
            appearances: null, value: s[stat], rating: null,
            goals: s.goals, assists: s.assists,
          }));
        source = 'goal-api league top scorers (no player ids upstream)';
      }
    }
    if (topData == null && players.length === 0 && rows == null) {
      return errorJson(502, 'upstream', 'top players upstream failed');
    }
    players = players.map((p, i) => ({ ...p, rank: i + 1 })).slice(0, 50);
    return json({ stat, leagueId, players, meta: { source } });
  }

  const qs = teamId ? `?limit=50&teamId=${encodeURIComponent(teamId)}` : '?limit=50';
  const data = await upstreamSoft(env, ctx, `/players/top/${stat}${qs}`, ttl);
  if (data == null) return errorJson(502, 'upstream', 'top players upstream failed');
  return json({
    stat, leagueId: leagueId ?? null,
    players: normalizeTopPlayers(data, stat).slice(0, 50),
    meta: { source: 'goal-api top players' },
  });
}

// News is independent of the GOAL key. Cached 30m under a synthetic key;
// any fetch/parse failure returns an empty, attributed list (never fake
// headlines, never a 502 the app cannot render).
const NEWS_CACHE_KEY = 'https://cache.golbegol.local/news/espn-soccer';
async function handleNews(env, ctx, url) {
  const topic = url.searchParams.get('topic');
  if (topic != null && topic !== 'transfers' && topic !== 'all') {
    return errorJson(400, 'bad_request', 'topic must be transfers or all');
  }
  let items = await cacheGet(NEWS_CACHE_KEY);
  if (!Array.isArray(items)) {
    items = [];
    try {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 5000);
      let res;
      try {
        res = await fetch(ESPN_SOCCER_RSS, {
          headers: {
            'User-Agent': 'GolbeGol/2.0 (RSS reader)',
            Accept: 'application/rss+xml, application/xml, text/xml',
          },
          signal: controller.signal,
        });
      } finally {
        clearTimeout(timer);
      }
      if (res.ok) {
        const parsed = parseRss(await res.text());
        if (parsed.length > 0) {
          items = parsed;
          await cachePut(NEWS_CACHE_KEY, items, 30 * 60, ctx);
        }
      }
    } catch { /* graceful empty below */ }
  }
  const filtered = topic === 'transfers' ? items.filter((i) => isTransferNews(i.title)) : items;
  return json({
    source: 'ESPN',
    attribution: NEWS_ATTRIBUTION,
    topic: topic ?? null,
    // Labeled honestly: keyword-filtered headlines, not structured transfers.
    kind: topic === 'transfers' ? 'news-filtered' : 'news',
    items: filtered.slice(0, 50),
  });
}

// Fantasy pool for a league. Whole-pool result cached 12h (synthetic key)
// so repeated app opens cost zero upstream quota. Sources: global top
// rating/goals/assists filtered to the league's teams; if that yields too
// few players (e.g. Iran), squads of the league's teams (each squad call
// is itself cached). Prices are virtual — see FANTASY_PRICE_FORMULA.
async function handleFantasyPool(env, ctx, url) {
  const leagueId = url.searchParams.get('leagueId')
    ?? MAJOR_LEAGUES.find((l) => l.key === 'epl').knownId;
  // v2 key: busts pools cached by the pre-fix build (appearances all null).
  const cacheKey = `https://cache.golbegol.local/fantasy/v2/${encodeURIComponent(leagueId)}`;
  const cached = await cacheGet(cacheKey);
  if (cached && Array.isArray(cached.players)) return json(cached);

  const rows = await fetchStandingsRows(env, ctx, leagueId);
  const teamKeys = new Map((rows ?? []).map((r) => [teamKey(r.team.name), r.team]).filter(([k]) => k));
  const ttl = 6 * 3600;
  const [ratingData, goalsData, assistsData] = await Promise.all([
    upstreamSoft(env, ctx, '/players/top/rating?limit=100', ttl),
    upstreamSoft(env, ctx, '/players/top/goals?limit=100', ttl),
    upstreamSoft(env, ctx, '/players/top/assists?limit=100', ttl),
  ]);

  const byId = new Map();
  const mergeTop = (data, stat) => {
    if (data == null) return;
    for (const p of normalizeTopPlayers(data, stat)) {
      if (!p.id || !teamKeys.has(teamKey(p.team.name))) continue;
      const existing = byId.get(p.id) ?? {
        id: p.id, name: p.name, image: p.image, team: p.team,
        position: p.position, number: p.number, appearances: p.appearances,
        rating: null, goals: null, assists: null,
      };
      existing.image = existing.image ?? p.image;
      existing.position = existing.position ?? p.position;
      existing.appearances = existing.appearances ?? p.appearances;
      if (stat === 'rating') existing.rating = p.value;
      if (stat === 'goals') existing.goals = toInt(p.value);
      if (stat === 'assists') existing.assists = toInt(p.value);
      byId.set(p.id, existing);
    }
  };
  mergeTop(ratingData, 'rating');
  mergeTop(goalsData, 'goals');
  mergeTop(assistsData, 'assists');
  let source = 'goal-api top rating/goals/assists filtered by league teams';

  if (byId.size < 15 && rows && rows.length > 0) {
    // Fallback: squads (base price by position, stats when the squad row
    // carries them). Cap teams to keep first-build quota bounded.
    const teams = rows.slice(0, 20).map((r) => r.team).filter((t) => t.id);
    const squads = await Promise.all(teams.map(async (team) => ({
      team,
      data: await upstreamSoft(env, ctx, `/teams/${encodeURIComponent(team.id)}/players?limit=100`, 3600),
    })));
    for (const { team, data } of squads) {
      if (data == null) continue;
      for (const p of normalizeSquad(data)) {
        if (!p.id || byId.has(p.id)) continue;
        byId.set(p.id, {
          id: p.id, name: p.name, image: p.image,
          team: { id: team.id, name: team.name, nameFa: team.nameFa, logo: team.logo ?? null },
          position: p.position, number: p.number, appearances: null,
          rating: p.rating, goals: p.goals, assists: p.assists,
        });
      }
    }
    source += ' + league squads';
  }

  if (byId.size === 0 && rows == null && ratingData == null) {
    return errorJson(502, 'upstream', 'fantasy pool upstream failed');
  }
  const players = [...byId.values()]
    .map((p) => ({ ...p, ...fantasyPrice(p) }))
    .sort((a, b) => b.price - a.price || (b.rating ?? 0) - (a.rating ?? 0))
    .slice(0, 200);
  const body = {
    leagueId,
    players,
    meta: {
      priceFormula: FANTASY_PRICE_FORMULA,
      currency: 'virtual',
      source,
    },
  };
  if (players.length > 0) await cachePut(cacheKey, body, 12 * 3600, ctx);
  return json(body);
}

const API_FEATURES = [
  'fixtures', 'live', 'leagues', 'league', 'team', 'standings-form-zones',
  'match-events-lineups-coach-commentary-h2h', 'search-ranked',
  'player', 'players-top', 'news-espn-rss', 'news-transfers-filtered',
  'fantasy-pool-virtual-prices', 'ws-token', 'webhooks-fcm',
];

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
    // Version + news do not need the GOAL key (news is ESPN RSS).
    if ((path === '/v1/version' || path === '/v1/news') && request.method === 'GET') {
      if (rateLimited(request)) return errorJson(429, 'rate_limited', 'too many requests, slow down');
      if (path === '/v1/version') return json({ apiVersion: 2, configured, features: API_FEATURES });
      return handleNews(env, ctx, url);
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
        case '/v1/player': return await handlePlayer(env, ctx, url);
        case '/v1/players/top': return await handleTopPlayers(env, ctx, url);
        case '/v1/fantasy/pool': return await handleFantasyPool(env, ctx, url);
        default: return errorJson(404, 'not_found', 'unknown route');
      }
    } catch (err) {
      if (err instanceof UpstreamError) return errorJson(502, 'upstream', err.message);
      return errorJson(500, 'internal', 'internal error');
    }
  },
};
