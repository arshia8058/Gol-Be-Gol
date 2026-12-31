import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/format.dart';
import '../core/strings.dart';
import 'models.dart';

/// Preference keys. The background worker reads the same keys directly, so
/// keep names stable.
abstract final class PrefKeys {
  static const lang = 'lang';
  static const themeMode = 'themeMode';
  static const notifEnabled = 'notifEnabled';
  static const notifGoal = 'notifGoal';
  static const notifKickoff = 'notifKickoff';
  static const notifFulltime = 'notifFulltime';
  static const tzId = 'tzId';
  static const textScale = 'textScale';
  static const spoilerFree = 'spoilerFree';
  static const jalali = 'jalali';
  static const liveSocket = 'liveSocket';
  static const favTeams = 'favTeams'; // JSON list of TeamRef
  static const favLeagues = 'favLeagues'; // JSON list of LeagueRef
  static const notifyMatches = 'notifyMatches'; // JSON list of Match
  static const matchSnapshots = 'matchSnapshots'; // JSON map id -> "h-a-status"
  static const fixturesCachePrefix =
      'fixturesCache:'; // + yyyy-MM-dd -> raw JSON
  static const fixturesCacheAt = 'fixturesCacheAt:'; // + yyyy-MM-dd -> epoch ms
  // v2 keys (new names; existing keys above are unchanged).
  static const favPlayers = 'favPlayers'; // JSON list of PlayerRef
  static const recentSearches = 'recentSearches'; // JSON list of strings
  static const searchCache = 'searchCache'; // JSON map query -> results
  static const newsCachePrefix = 'newsCache:'; // + topic -> raw JSON
  static const newsCacheAt = 'newsCacheAt:'; // + topic -> epoch ms
  static const notifRedCard = 'notifRedCard';
  static const autoUpdateCheck = 'autoUpdateCheck';
  static const lastUpdateCheck = 'lastUpdateCheck'; // epoch ms
  static const profileName = 'profileName';
  static const profileColor = 'profileColor'; // ARGB int
  static const profileFavTeam = 'profileFavTeam'; // JSON TeamRef
  static const profileFavPlayer = 'profileFavPlayer'; // JSON PlayerRef
  static const fantasyStatePrefix = 'fantasyState:'; // + leagueId -> JSON
  static const fantasyLeagueCode = 'fantasyLeagueCode';
  static const lineupBuilder = 'lineupBuilder'; // JSON
}

/// App-wide state: settings, favorites, spoiler reveals. Persisted to
/// SharedPreferences; widgets listen via ListenableBuilder.
class AppState extends ChangeNotifier {
  AppState(this._prefs) {
    _load();
  }

  final SharedPreferences _prefs;

  static Future<AppState> load() async =>
      AppState(await SharedPreferences.getInstance());

  // Settings ---------------------------------------------------------------
  String lang = 'fa';
  ThemeMode themeMode = ThemeMode.dark;
  bool notifEnabled = true;
  bool notifGoal = true;
  bool notifKickoff = true;
  bool notifFulltime = true;
  String tzId = 'tehran';
  double textScale = 1.0;
  bool spoilerFree = false;
  bool jalali = true;
  bool liveSocket = false;
  bool notifRedCard = true;
  bool autoUpdateCheck = true;

  // Local profile (device-only, no account) -------------------------------
  String profileName = '';
  int profileColor = 0xFF00E65C;
  TeamRef? profileFavTeam;
  PlayerRef? profileFavPlayer;

  bool get fa => lang == 'fa';
  S get s => S.of(lang);
  TzOption get tz => tzById(tzId);

  // Favorites --------------------------------------------------------------
  final List<TeamRef> favTeams = [];
  final List<LeagueRef> favLeagues = [];
  final List<PlayerRef> favPlayers = [];
  final List<String> recentSearches = [];

  /// Matches the user asked to be notified about (full Match snapshots so the
  /// favorites screen and background worker work offline).
  final List<Match> notifyMatches = [];

  bool isFavTeam(String id) => favTeams.any((t) => t.id == id);
  bool isFavLeague(String id) => favLeagues.any((l) => l.id == id);
  bool isFavPlayer(String id) => favPlayers.any((p) => p.id == id);
  bool isNotifyMatch(String id) => notifyMatches.any((m) => m.id == id);

  // Spoiler-free -----------------------------------------------------------
  final Set<String> _revealed = {};

  /// True when the score of [matchId] must be hidden right now.
  bool scoreHidden(String matchId) =>
      spoilerFree && !_revealed.contains(matchId);

  void reveal(String matchId) {
    if (_revealed.add(matchId)) notifyListeners();
  }

  // Loading / saving -------------------------------------------------------
  void _load() {
    lang = _prefs.getString(PrefKeys.lang) ?? 'fa';
    themeMode = switch (_prefs.getString(PrefKeys.themeMode)) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
    notifEnabled = _prefs.getBool(PrefKeys.notifEnabled) ?? true;
    notifGoal = _prefs.getBool(PrefKeys.notifGoal) ?? true;
    notifKickoff = _prefs.getBool(PrefKeys.notifKickoff) ?? true;
    notifFulltime = _prefs.getBool(PrefKeys.notifFulltime) ?? true;
    tzId = _prefs.getString(PrefKeys.tzId) ?? 'tehran';
    textScale = _prefs.getDouble(PrefKeys.textScale) ?? 1.0;
    spoilerFree = _prefs.getBool(PrefKeys.spoilerFree) ?? false;
    jalali = _prefs.getBool(PrefKeys.jalali) ?? true;
    liveSocket = _prefs.getBool(PrefKeys.liveSocket) ?? false;
    notifRedCard = _prefs.getBool(PrefKeys.notifRedCard) ?? true;
    autoUpdateCheck = _prefs.getBool(PrefKeys.autoUpdateCheck) ?? true;
    profileName = _prefs.getString(PrefKeys.profileName) ?? '';
    profileColor = _prefs.getInt(PrefKeys.profileColor) ?? 0xFF00E65C;
    profileFavTeam = _decodeOne(PrefKeys.profileFavTeam, TeamRef.fromJson);
    profileFavPlayer = _decodeOne(
      PrefKeys.profileFavPlayer,
      PlayerRef.fromJson,
    );
    recentSearches
      ..clear()
      ..addAll(_decodeStrings(PrefKeys.recentSearches));

    favTeams
      ..clear()
      ..addAll(_decodeList(PrefKeys.favTeams, TeamRef.fromJson));
    favLeagues
      ..clear()
      ..addAll(_decodeList(PrefKeys.favLeagues, LeagueRef.fromJson));
    notifyMatches
      ..clear()
      ..addAll(_decodeList(PrefKeys.notifyMatches, Match.fromJson));
    favPlayers
      ..clear()
      ..addAll(_decodeList(PrefKeys.favPlayers, PlayerRef.fromJson));
  }

  T? _decodeOne<T>(String key, T Function(Map<String, dynamic>) fromJson) {
    try {
      final raw = _prefs.getString(key);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map
          ? fromJson(Map<String, dynamic>.from(decoded))
          : null;
    } catch (_) {
      return null;
    }
  }

  List<String> _decodeStrings(String key) {
    try {
      final raw = _prefs.getString(key);
      if (raw == null || raw.isEmpty) return const [];
      final list = jsonDecode(raw);
      return list is List ? [for (final e in list) '$e'] : const [];
    } catch (_) {
      return const [];
    }
  }

  List<T> _decodeList<T>(
    String key,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    try {
      final raw = _prefs.getString(key);
      if (raw == null || raw.isEmpty) return const [];
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return [
        for (final e in list)
          if (e is Map) fromJson(Map<String, dynamic>.from(e)),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveFavorites() async {
    await _prefs.setString(
      PrefKeys.favTeams,
      jsonEncode([for (final t in favTeams) t.toJson()]),
    );
    await _prefs.setString(
      PrefKeys.favLeagues,
      jsonEncode([for (final l in favLeagues) l.toJson()]),
    );
    await _prefs.setString(
      PrefKeys.notifyMatches,
      jsonEncode([for (final m in notifyMatches) m.toJson()]),
    );
    await _prefs.setString(
      PrefKeys.favPlayers,
      jsonEncode([for (final p in favPlayers) p.toJson()]),
    );
  }

  // Mutations --------------------------------------------------------------
  Future<void> setLang(String v) async {
    lang = v;
    await _prefs.setString(PrefKeys.lang, v);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode v) async {
    themeMode = v;
    await _prefs.setString(PrefKeys.themeMode, v.name);
    notifyListeners();
  }

  Future<void> setNotif({
    bool? enabled,
    bool? goal,
    bool? kickoff,
    bool? fulltime,
    bool? redCard,
  }) async {
    if (enabled != null) {
      notifEnabled = enabled;
      await _prefs.setBool(PrefKeys.notifEnabled, enabled);
    }
    if (goal != null) {
      notifGoal = goal;
      await _prefs.setBool(PrefKeys.notifGoal, goal);
    }
    if (kickoff != null) {
      notifKickoff = kickoff;
      await _prefs.setBool(PrefKeys.notifKickoff, kickoff);
    }
    if (fulltime != null) {
      notifFulltime = fulltime;
      await _prefs.setBool(PrefKeys.notifFulltime, fulltime);
    }
    if (redCard != null) {
      notifRedCard = redCard;
      await _prefs.setBool(PrefKeys.notifRedCard, redCard);
    }
    notifyListeners();
  }

  Future<void> setTz(String v) async {
    tzId = v;
    await _prefs.setString(PrefKeys.tzId, v);
    notifyListeners();
  }

  Future<void> setTextScale(double v) async {
    textScale = v;
    await _prefs.setDouble(PrefKeys.textScale, v);
    notifyListeners();
  }

  Future<void> setSpoilerFree(bool v) async {
    spoilerFree = v;
    if (!v) _revealed.clear();
    await _prefs.setBool(PrefKeys.spoilerFree, v);
    notifyListeners();
  }

  Future<void> setJalali(bool v) async {
    jalali = v;
    await _prefs.setBool(PrefKeys.jalali, v);
    notifyListeners();
  }

  Future<void> setLiveSocket(bool v) async {
    liveSocket = v;
    await _prefs.setBool(PrefKeys.liveSocket, v);
    notifyListeners();
  }

  Future<void> toggleFavTeam(TeamRef team) async {
    if (isFavTeam(team.id)) {
      favTeams.removeWhere((t) => t.id == team.id);
    } else {
      favTeams.add(team);
    }
    await _saveFavorites();
    notifyListeners();
  }

  Future<void> toggleFavLeague(LeagueRef league) async {
    if (isFavLeague(league.id)) {
      favLeagues.removeWhere((l) => l.id == league.id);
    } else {
      favLeagues.add(league);
    }
    await _saveFavorites();
    notifyListeners();
  }

  Future<void> toggleFavPlayer(PlayerRef player) async {
    if (isFavPlayer(player.id)) {
      favPlayers.removeWhere((p) => p.id == player.id);
    } else {
      favPlayers.add(player);
    }
    await _saveFavorites();
    notifyListeners();
  }

  Future<void> setAutoUpdateCheck(bool v) async {
    autoUpdateCheck = v;
    await _prefs.setBool(PrefKeys.autoUpdateCheck, v);
    notifyListeners();
  }

  Future<void> setProfile({
    String? name,
    int? color,
    TeamRef? favTeam,
    bool clearFavTeam = false,
    PlayerRef? favPlayer,
    bool clearFavPlayer = false,
  }) async {
    if (name != null) {
      profileName = name;
      await _prefs.setString(PrefKeys.profileName, name);
    }
    if (color != null) {
      profileColor = color;
      await _prefs.setInt(PrefKeys.profileColor, color);
    }
    if (clearFavTeam) {
      profileFavTeam = null;
      await _prefs.remove(PrefKeys.profileFavTeam);
    } else if (favTeam != null) {
      profileFavTeam = favTeam;
      await _prefs.setString(
        PrefKeys.profileFavTeam,
        jsonEncode(favTeam.toJson()),
      );
    }
    if (clearFavPlayer) {
      profileFavPlayer = null;
      await _prefs.remove(PrefKeys.profileFavPlayer);
    } else if (favPlayer != null) {
      profileFavPlayer = favPlayer;
      await _prefs.setString(
        PrefKeys.profileFavPlayer,
        jsonEncode(favPlayer.toJson()),
      );
    }
    notifyListeners();
  }

  /// Records a search term (most recent first, max 12, de-duplicated).
  Future<void> addRecentSearch(String query) async {
    final q = query.trim();
    if (q.length < 2) return;
    recentSearches
      ..removeWhere((r) => r.toLowerCase() == q.toLowerCase())
      ..insert(0, q);
    if (recentSearches.length > 12) {
      recentSearches.removeRange(12, recentSearches.length);
    }
    await _prefs.setString(PrefKeys.recentSearches, jsonEncode(recentSearches));
    notifyListeners();
  }

  Future<void> clearRecentSearches() async {
    recentSearches.clear();
    await _prefs.remove(PrefKeys.recentSearches);
    notifyListeners();
  }

  /// Cached search results by normalized query (offline / instant repeat).
  Future<void> cacheSearch(String query, SearchResults results) async {
    try {
      final raw = _prefs.getString(PrefKeys.searchCache);
      final map = raw == null
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(jsonDecode(raw) as Map);
      map[query] = results.toJson();
      // Keep the cache small: drop oldest entries beyond 20.
      while (map.length > 20) {
        map.remove(map.keys.first);
      }
      await _prefs.setString(PrefKeys.searchCache, jsonEncode(map));
    } catch (_) {}
  }

  SearchResults? cachedSearch(String query) {
    try {
      final raw = _prefs.getString(PrefKeys.searchCache);
      if (raw == null) return null;
      final map = jsonDecode(raw);
      if (map is! Map) return null;
      final entry = map[query];
      return entry is Map
          ? SearchResults.fromJson(Map<String, dynamic>.from(entry))
          : null;
    } catch (_) {
      return null;
    }
  }

  /// Names from cached searches, for autocomplete suggestions.
  List<String> cachedSearchNames() {
    try {
      final raw = _prefs.getString(PrefKeys.searchCache);
      if (raw == null) return const [];
      final map = jsonDecode(raw);
      if (map is! Map) return const [];
      final names = <String>[];
      for (final entry in map.values) {
        if (entry is! Map) continue;
        final results = SearchResults.fromJson(
          Map<String, dynamic>.from(entry),
        );
        names.addAll([
          for (final t in results.teams) t.display(fa),
          for (final p in results.players) p.display(fa),
          for (final l in results.leagues) l.display(fa),
        ]);
      }
      return names;
    } catch (_) {
      return const [];
    }
  }

  /// Adds/removes a match from the notification list. Returns the new state.
  Future<bool> toggleNotifyMatch(Match match) async {
    final on = isNotifyMatch(match.id);
    if (on) {
      notifyMatches.removeWhere((m) => m.id == match.id);
    } else {
      notifyMatches.add(match);
    }
    await _saveFavorites();
    notifyListeners();
    return !on;
  }

  /// Refreshes a stored notify-match snapshot with fresher data.
  Future<void> updateNotifyMatch(Match match) async {
    final i = notifyMatches.indexWhere((m) => m.id == match.id);
    if (i < 0) return;
    notifyMatches[i] = match;
    await _saveFavorites();
    notifyListeners();
  }
}

/// Inherited access to [AppState].
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found');
    return scope!.notifier!;
  }
}

extension AppStateX on BuildContext {
  AppState get app => AppScope.of(this);
}

/// Offline fixtures cache: last successful response per date, raw JSON.
class FixturesCache {
  FixturesCache(this._prefs);
  final SharedPreferences _prefs;

  static Future<FixturesCache> load() async =>
      FixturesCache(await SharedPreferences.getInstance());

  Future<void> save(String date, List<LeagueGroup> groups) async {
    final raw = jsonEncode({
      'date': date,
      'leagues': [
        for (final g in groups)
          {
            ...g.league.toJson(),
            'matches': [for (final m in g.matches) m.toJson()],
          },
      ],
    });
    await _prefs.setString('${PrefKeys.fixturesCachePrefix}$date', raw);
    await _prefs.setInt(
      '${PrefKeys.fixturesCacheAt}$date',
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  ({List<LeagueGroup> groups, DateTime savedAt})? read(String date) {
    try {
      final raw = _prefs.getString('${PrefKeys.fixturesCachePrefix}$date');
      if (raw == null) return null;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final groups = [
        for (final g in (j['leagues'] as List? ?? const []))
          if (g is Map) LeagueGroup.fromJson(Map<String, dynamic>.from(g)),
      ];
      final at = _prefs.getInt('${PrefKeys.fixturesCacheAt}$date') ?? 0;
      return (groups: groups, savedAt: DateTime.fromMillisecondsSinceEpoch(at));
    } catch (_) {
      return null;
    }
  }
}

/// Offline news cache: last successful feed per topic, raw JSON.
class NewsCache {
  NewsCache(this._prefs);
  final SharedPreferences _prefs;

  static Future<NewsCache> load() async =>
      NewsCache(await SharedPreferences.getInstance());

  Future<void> save(String topic, NewsFeed feed) async {
    await _prefs.setString(
      '${PrefKeys.newsCachePrefix}$topic',
      jsonEncode(feed.toJson()),
    );
    await _prefs.setInt(
      '${PrefKeys.newsCacheAt}$topic',
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  ({NewsFeed feed, DateTime savedAt})? read(String topic) {
    try {
      final raw = _prefs.getString('${PrefKeys.newsCachePrefix}$topic');
      if (raw == null) return null;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final at = _prefs.getInt('${PrefKeys.newsCacheAt}$topic') ?? 0;
      return (
        feed: NewsFeed.fromJson(j),
        savedAt: DateTime.fromMillisecondsSinceEpoch(at),
      );
    } catch (_) {
      return null;
    }
  }
}
