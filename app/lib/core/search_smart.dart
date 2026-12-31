/// Smart search helpers: Persian/Arabic + Latin normalization, a fa<->en
/// alias dictionary for major teams/players/leagues, typo-tolerant fuzzy
/// re-ranking (Levenshtein) and autocomplete suggestions. Pure Dart.
library;

/// Normalizes text for comparison:
/// - Arabic ي/ك/ة/ؤ/إ/أ/آ -> Persian ی/ک/ه/و/ا
/// - strips diacritics (Arabic harakat, Latin accents), tatweel, ZWNJ
/// - Persian/Arabic digits -> ASCII, lowercases, collapses whitespace
String normalizeSearch(String input) {
  var s = input.trim().toLowerCase();
  const map = {
    'ي': 'ی',
    'ك': 'ک',
    'ة': 'ه',
    'ؤ': 'و',
    'إ': 'ا',
    'أ': 'ا',
    'آ': 'ا',
    'ۀ': 'ه',
    'ئ': 'ی',
    'ٰ': '',
    'ـ': '',
    '\u200c': ' ',
    '\u200d': '',
  };
  map.forEach((k, v) => s = s.replaceAll(k, v));
  // Arabic diacritics / harakat.
  s = s.replaceAll(RegExp(r'[\u064b-\u065f\u0670]'), '');
  // Persian + Arabic-Indic digits to ASCII.
  s = s.replaceAllMapped(RegExp(r'[۰-۹٠-٩]'), (m) {
    final c = m[0]!.codeUnitAt(0);
    final d = c >= 0x06f0 ? c - 0x06f0 : c - 0x0660;
    return '$d';
  });
  // Latin accents.
  const accents = {
    'à': 'a',
    'á': 'a',
    'â': 'a',
    'ä': 'a',
    'ã': 'a',
    'å': 'a',
    'è': 'e',
    'é': 'e',
    'ê': 'e',
    'ë': 'e',
    'ì': 'i',
    'í': 'i',
    'î': 'i',
    'ï': 'i',
    'ò': 'o',
    'ó': 'o',
    'ô': 'o',
    'ö': 'o',
    'õ': 'o',
    'ù': 'u',
    'ú': 'u',
    'û': 'u',
    'ü': 'u',
    'ý': 'y',
    'ÿ': 'y',
    'ñ': 'n',
    'ç': 'c',
    'ß': 'ss',
    'ø': 'o',
    'æ': 'ae',
    'œ': 'oe',
    'đ': 'd',
    'ł': 'l',
    'ş': 's',
    'ğ': 'g',
    'ı': 'i',
  };
  accents.forEach((k, v) => s = s.replaceAll(k, v));
  s = s.replaceAll(RegExp(r"[''`’.-]"), ' ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

/// Classic Levenshtein edit distance (bounded inputs only).
int levenshtein(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  var cur = List<int>.filled(b.length + 1, 0);
  for (var i = 1; i <= a.length; i++) {
    cur[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [
        prev[j] + 1,
        cur[j - 1] + 1,
        prev[j - 1] + cost,
      ].reduce((x, y) => x < y ? x : y);
    }
    final tmp = prev;
    prev = cur;
    cur = tmp;
  }
  return prev[b.length];
}

/// Similarity 0..1 between two already-normalized strings, typo tolerant.
/// Compares whole strings and individual words (best word wins).
double fuzzyScore(String query, String candidate) {
  final q = normalizeSearch(query);
  final c = normalizeSearch(candidate);
  if (q.isEmpty || c.isEmpty) return 0;
  if (c == q) return 1;
  if (c.startsWith(q)) return 0.92;
  if (c.contains(q)) return 0.85;
  double sim(String a, String b) {
    final maxLen = a.length > b.length ? a.length : b.length;
    if (maxLen == 0) return 0;
    return 1 - levenshtein(a, b) / maxLen;
  }

  var best = sim(q, c);
  for (final word in c.split(' ')) {
    if (word.isEmpty) continue;
    final s = sim(q, word);
    if (s > best) best = s;
    if (word.startsWith(q) && q.length >= 2) {
      best = best < 0.88 ? 0.88 : best;
    }
  }
  // Multi-word query: average best word match per query word.
  final qWords = q.split(' ').where((w) => w.isNotEmpty).toList();
  if (qWords.length > 1) {
    var sum = 0.0;
    for (final qw in qWords) {
      var wBest = 0.0;
      for (final cw in c.split(' ')) {
        final s = sim(qw, cw);
        if (s > wBest) wBest = s;
      }
      sum += wBest;
    }
    final avg = sum / qWords.length;
    if (avg > best) best = avg;
  }
  return best;
}

/// One alias entry: canonical English search term + known names.
class SearchAlias {
  const SearchAlias(this.en, this.names);
  final String en;

  /// Persian + alternative spellings (any script).
  final List<String> names;
}

/// Major teams / players / leagues fa<->en. Used to translate a Persian
/// query into the English term the backend understands, and for suggestions.
const searchAliases = <SearchAlias>[
  // Iranian clubs
  SearchAlias('Persepolis', ['پرسپولیس', 'پرسپوليس']),
  SearchAlias('Esteghlal', ['استقلال']),
  SearchAlias('Sepahan', ['سپاهان']),
  SearchAlias('Tractor', ['تراکتور', 'تراکتورسازی']),
  SearchAlias('Foolad', ['فولاد']),
  SearchAlias('Zob Ahan', ['ذوب آهن', 'ذوب‌آهن']),
  SearchAlias('Mes Rafsanjan', ['مس رفسنجان']),
  SearchAlias('Gol Gohar', ['گل گهر', 'گل‌گهر']),
  SearchAlias('Malavan', ['ملوان']),
  SearchAlias('Nassaji', ['نساجی']),
  SearchAlias('Aluminium Arak', ['آلومینیوم اراک']),
  SearchAlias('Chadormalu', ['چادرملو']),
  SearchAlias('Shams Azar', ['شمس آذر']),
  SearchAlias('Kheybar', ['خیبر']),
  SearchAlias('Esteghlal Khuzestan', ['استقلال خوزستان']),
  SearchAlias('Havadar', ['هوادار']),
  // England
  SearchAlias('Arsenal', ['آرسنال', 'ارسنال']),
  SearchAlias('Manchester City', ['منچسترسیتی', 'منچستر سیتی', 'سیتی']),
  SearchAlias('Manchester United', [
    'منچستریونایتد',
    'منچستر یونایتد',
    'یونایتد',
  ]),
  SearchAlias('Liverpool', ['لیورپول']),
  SearchAlias('Chelsea', ['چلسی']),
  SearchAlias('Tottenham', ['تاتنهام', 'اسپرز']),
  SearchAlias('Newcastle', ['نیوکاسل']),
  SearchAlias('Aston Villa', ['استون ویلا']),
  SearchAlias('West Ham', ['وستهم', 'وست هم']),
  SearchAlias('Brighton', ['برایتون']),
  SearchAlias('Everton', ['اورتون']),
  SearchAlias('Leeds United', ['لیدز']),
  // Spain
  SearchAlias('Real Madrid', ['رئال مادرید', 'رئال', 'ريال مدريد']),
  SearchAlias('Barcelona', ['بارسلونا', 'بارسا']),
  SearchAlias('Atletico Madrid', ['اتلتیکو مادرید', 'اتلتیکو']),
  SearchAlias('Sevilla', ['سویا', 'سویل']),
  SearchAlias('Valencia', ['والنسیا']),
  SearchAlias('Villarreal', ['ویارئال']),
  SearchAlias('Real Sociedad', ['رئال سوسیداد', 'سوسیداد']),
  SearchAlias('Athletic Bilbao', ['اتلتیک بیلبائو', 'بیلبائو']),
  // Italy
  SearchAlias('Inter', ['اینتر', 'اینتر میلان']),
  SearchAlias('AC Milan', ['میلان', 'آث میلان']),
  SearchAlias('Juventus', ['یوونتوس', 'یووه']),
  SearchAlias('Napoli', ['ناپولی']),
  SearchAlias('Roma', ['رم', 'آاس رم']),
  SearchAlias('Lazio', ['لاتزیو']),
  SearchAlias('Atalanta', ['آتالانتا']),
  // Germany / France / others
  SearchAlias('Bayern Munich', ['بایرن مونیخ', 'بایرن']),
  SearchAlias('Borussia Dortmund', ['دورتموند', 'بروسیا دورتموند']),
  SearchAlias('Bayer Leverkusen', ['لورکوزن', 'بایر لورکوزن']),
  SearchAlias('RB Leipzig', ['لایپزیگ', 'لایپزیش']),
  SearchAlias('Paris Saint Germain', [
    'پاری سن ژرمن',
    'پاریس',
    'پی اس جی',
    'psg',
  ]),
  SearchAlias('Marseille', ['مارسی']),
  SearchAlias('Monaco', ['موناکو']),
  SearchAlias('Ajax', ['آژاکس']),
  SearchAlias('PSV', ['پی اس وی', 'آیندهوون']),
  SearchAlias('Porto', ['پورتو']),
  SearchAlias('Benfica', ['بنفیکا']),
  SearchAlias('Sporting CP', ['اسپورتینگ']),
  SearchAlias('Celtic', ['سلتیک']),
  SearchAlias('Rangers', ['رنجرز']),
  SearchAlias('Galatasaray', ['گالاتاسرای']),
  SearchAlias('Fenerbahce', ['فنرباغچه', 'فنرباحچه']),
  SearchAlias('Al Hilal', ['الهلال']),
  SearchAlias('Al Nassr', ['النصر']),
  SearchAlias('Al Ittihad', ['الاتحاد']),
  SearchAlias('Inter Miami', ['اینتر میامی']),
  // National teams
  SearchAlias('Iran', ['ایران', 'تیم ملی ایران']),
  SearchAlias('Argentina', ['آرژانتین']),
  SearchAlias('Brazil', ['برزیل']),
  SearchAlias('France', ['فرانسه']),
  SearchAlias('England', ['انگلیس']),
  SearchAlias('Germany', ['آلمان']),
  SearchAlias('Spain', ['اسپانیا']),
  SearchAlias('Portugal', ['پرتغال']),
  SearchAlias('Netherlands', ['هلند']),
  SearchAlias('Italy', ['ایتالیا']),
  // Leagues
  SearchAlias('Premier League', ['لیگ برتر انگلیس', 'پریمیر لیگ']),
  SearchAlias('Persian Gulf Pro League', [
    'لیگ برتر خلیج فارس',
    'لیگ برتر ایران',
  ]),
  SearchAlias('La Liga', ['لالیگا']),
  SearchAlias('Serie A', ['سری آ']),
  SearchAlias('Bundesliga', ['بوندس لیگا', 'بوندسلیگا']),
  SearchAlias('Ligue 1', ['لیگ یک فرانسه']),
  SearchAlias('Champions League', ['لیگ قهرمانان اروپا', 'چمپیونز لیگ']),
  // Players
  SearchAlias('Lionel Messi', ['مسی', 'لیونل مسی']),
  SearchAlias('Cristiano Ronaldo', [
    'رونالدو',
    'کریستیانو رونالدو',
    'کریس رونالدو',
  ]),
  SearchAlias('Kylian Mbappe', ['امباپه', 'کیلیان امباپه']),
  SearchAlias('Erling Haaland', ['هالند', 'ارلینگ هالند']),
  SearchAlias('Lamine Yamal', ['لامین یامال', 'یامال']),
  SearchAlias('Jude Bellingham', ['بلینگام', 'جود بلینگام']),
  SearchAlias('Vinicius Junior', ['وینیسیوس', 'وینی']),
  SearchAlias('Mohamed Salah', ['صلاح', 'محمد صلاح']),
  SearchAlias('Kevin De Bruyne', ['دی بروینه', 'دبروینه']),
  SearchAlias('Bukayo Saka', ['ساکا', 'بوکایو ساکا']),
  SearchAlias('Phil Foden', ['فودن']),
  SearchAlias('Rodri', ['رودری']),
  SearchAlias('Harry Kane', ['هری کین', 'کین']),
  SearchAlias('Robert Lewandowski', ['لواندوفسکی', 'لوا']),
  SearchAlias('Neymar', ['نیمار']),
  SearchAlias('Mehdi Taremi', ['طارمی', 'مهدی طارمی']),
  SearchAlias('Sardar Azmoun', ['آزمون', 'سردار آزمون']),
  SearchAlias('Alireza Jahanbakhsh', ['جهانبخش', 'علیرضا جهانبخش']),
  SearchAlias('Saman Ghoddos', ['قدوس', 'سامان قدوس']),
  SearchAlias('Ehsan Hajsafi', ['حاج صفی', 'احسان حاج صفی']),
  SearchAlias('Alireza Beiranvand', ['بیرانوند', 'علیرضا بیرانوند']),
  SearchAlias('Vahid Amiri', ['امیری', 'وحید امیری']),
  SearchAlias('Omid Ebrahimi', ['ابراهیمی', 'امید ابراهیمی']),
];

/// Resolves a user query to the best backend search term. If the query
/// matches (exactly, by prefix, or fuzzily) a known alias, returns the
/// canonical English name; otherwise returns the query unchanged.
String resolveSearchQuery(String query) {
  final q = normalizeSearch(query);
  if (q.isEmpty) return query.trim();
  SearchAlias? best;
  var bestScore = 0.0;
  for (final alias in searchAliases) {
    for (final name in [alias.en, ...alias.names]) {
      final n = normalizeSearch(name);
      double score;
      if (n == q) {
        score = 1;
      } else if (n.startsWith(q) && q.length >= 3) {
        score = 0.9;
      } else if (q.startsWith(n) && n.length >= 3) {
        score = 0.85;
      } else {
        score = fuzzyScore(q, n);
      }
      if (score > bestScore) {
        bestScore = score;
        best = alias;
      }
    }
  }
  // Only translate when confident; otherwise search what the user typed.
  if (best != null && bestScore >= 0.82) return best.en;
  return query.trim();
}

/// Autocomplete suggestions for [input] from recent searches, aliases and
/// cached result names. Returns display strings, de-duplicated.
List<String> searchSuggestions(
  String input, {
  List<String> recent = const [],
  List<String> cachedNames = const [],
  bool fa = true,
  int limit = 8,
}) {
  final q = normalizeSearch(input);
  final out = <String>[];
  final seen = <String>{};
  void add(String s) {
    final key = normalizeSearch(s);
    if (key.isEmpty || !seen.add(key)) return;
    if (out.length < limit) out.add(s);
  }

  bool matches(String s) {
    if (q.isEmpty) return true;
    final n = normalizeSearch(s);
    return n.contains(q) || fuzzyScore(q, n) >= 0.7;
  }

  for (final r in recent) {
    if (matches(r)) add(r);
  }
  for (final alias in searchAliases) {
    final names = [alias.en, ...alias.names];
    if (names.any(matches)) {
      // Suggest in the user's language first.
      final faName = alias.names.firstWhere(
        (n) => RegExp(r'[\u0600-\u06ff]').hasMatch(n),
        orElse: () => alias.en,
      );
      add(fa ? faName : alias.en);
    }
    if (out.length >= limit) break;
  }
  for (final c in cachedNames) {
    if (matches(c)) add(c);
  }
  return out;
}

/// Re-ranks [items] by fuzzy relevance to [query] (best first), keeping
/// original order for ties. [nameOf] returns all names to match against.
List<T> rankByRelevance<T>(
  List<T> items,
  String query,
  List<String> Function(T) nameOf,
) {
  final scored = <(int, double, T)>[
    for (var i = 0; i < items.length; i++)
      (
        i,
        nameOf(items[i])
            .map((n) => fuzzyScore(query, n))
            .fold(0.0, (a, b) => a > b ? a : b),
        items[i],
      ),
  ];
  scored.sort((a, b) {
    final byScore = b.$2.compareTo(a.$2);
    return byScore != 0 ? byScore : a.$1.compareTo(b.$1);
  });
  return [for (final s in scored) s.$3];
}

/// De-duplicates by normalized name (backend sometimes returns the same
/// team under several ids); keeps the first occurrence.
List<T> dedupeByName<T>(List<T> items, String Function(T) nameOf) {
  final seen = <String>{};
  return [
    for (final item in items)
      if (seen.add(normalizeSearch(nameOf(item)))) item,
  ];
}
