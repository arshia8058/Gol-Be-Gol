/// All user-facing strings, Persian and English. One class, two instances;
/// [S.of] picks by language code. Adding a string means adding it to both.
class S {
  const S._(this.fa);
  final bool fa;
  static S of(String lang) => S._(lang == 'fa');

  String get appName => fa ? 'گل‌به‌گل' : 'Gol-Be-Gol';
  String get tagline => fa ? 'نتیجه زنده فوتبال' : 'Live football scores';

  // Navigation
  String get home => fa ? 'خانه' : 'Home';
  String get search => fa ? 'جستجو' : 'Search';
  String get favorites => fa ? 'علاقه‌مندی‌ها' : 'Favorites';
  String get settings => fa ? 'تنظیمات' : 'Settings';

  // Home
  String get liveNow => fa ? 'در حال برگزاری' : 'Live now';
  String get favoriteMatches => fa ? 'بازی‌های مورد علاقه' : 'Favorite matches';
  String get today => fa ? 'امروز' : 'Today';
  String get yesterday => fa ? 'دیروز' : 'Yesterday';
  String get tomorrow => fa ? 'فردا' : 'Tomorrow';
  String get allLeagues => fa ? 'همه لیگ‌ها' : 'All leagues';
  String get pickDate => fa ? 'انتخاب تاریخ' : 'Pick a date';
  String get noMatches =>
      fa ? 'برای این روز بازی‌ای نیست' : 'No matches on this day';
  String get noMatchesHint => fa
      ? 'یک روز دیگر را انتخاب کن یا بعداً دوباره سر بزن.'
      : 'Try another day or check back later.';
  String get noLive =>
      fa ? 'الان بازی زنده‌ای نیست' : 'No live matches right now';
  String get savedData =>
      fa ? 'داده ذخیره‌شده (آفلاین)' : 'Saved data (offline)';
  String get lastUpdated => fa ? 'آخرین بروزرسانی' : 'Last updated';
  String get online => fa ? 'آنلاین' : 'Online';
  String get offline => fa ? 'آفلاین' : 'Offline';
  String get retry => fa ? 'تلاش دوباره' : 'Retry';
  String get loadError => fa ? 'بارگذاری نشد' : 'Could not load';
  String get loadErrorHint => fa
      ? 'اتصال اینترنت را بررسی کن و دوباره تلاش کن.'
      : 'Check your connection and try again.';

  // Match status
  String get stScheduled => fa ? 'برنامه‌ریزی‌شده' : 'Scheduled';
  String get stLive => fa ? 'زنده' : 'Live';
  String get stHalftime => fa ? 'پایان نیمه اول' : 'Half time';
  String get stFinished => fa ? 'تمام‌شده' : 'Full time';
  String get stPostponed => fa ? 'به تعویق افتاده' : 'Postponed';
  String get stCancelled => fa ? 'لغو شده' : 'Cancelled';
  String get stUnknown => fa ? 'نامشخص' : 'Unknown';
  String get minuteMark => fa ? '′' : "'";

  // Match detail
  String get events => fa ? 'اتفاقات بازی' : 'Match events';
  String get lineups => fa ? 'ترکیب‌ها' : 'Lineups';
  String get stats => fa ? 'آمار بازی' : 'Match stats';
  String get table => fa ? 'جدول لیگ' : 'League table';
  String get h2h => fa ? 'رویارویی‌های قبلی' : 'Head to head';
  String get substitutes => fa ? 'نیمکت' : 'Substitutes';
  String get noEvents => fa ? 'هنوز اتفاقی ثبت نشده' : 'No events yet';
  String get noLineups => fa ? 'ترکیب اعلام نشده' : 'Lineups not announced yet';
  String get noStats =>
      fa ? 'آماری برای این بازی نیست' : 'No stats for this match';
  String get noH2h =>
      fa ? 'سابقه رویارویی ثبت نشده' : 'No previous meetings recorded';
  String get goal => fa ? 'گل' : 'Goal';
  String get card => fa ? 'کارت' : 'Card';
  String get substitution => fa ? 'تعویض' : 'Substitution';
  String get venue => fa ? 'ورزشگاه' : 'Venue';
  String get referee => fa ? 'داور' : 'Referee';
  String get shareResult => fa ? 'اشتراک نتیجه' : 'Share result';
  String get notifyMatch => fa ? 'خبرم کن' : 'Notify me';
  String get notifyOn =>
      fa ? 'اعلان این بازی روشن شد' : 'Notifications on for this match';
  String get notifyOff =>
      fa ? 'اعلان این بازی خاموش شد' : 'Notifications off for this match';
  String get tapToReveal => fa ? 'برای دیدن نتیجه بزن' : 'Tap to reveal score';
  String get spoilerHidden => fa ? 'نتیجه پنهان است' : 'Score hidden';

  // Standings
  String get team => fa ? 'تیم' : 'Team';
  String get played => fa ? 'بازی' : 'P';
  String get won => fa ? 'برد' : 'W';
  String get drawn => fa ? 'مساوی' : 'D';
  String get lost => fa ? 'باخت' : 'L';
  String get goalsFor => fa ? 'زده' : 'GF';
  String get goalsAgainst => fa ? 'خورده' : 'GA';
  String get goalDiff => fa ? 'تفاضل' : 'GD';
  String get points => fa ? 'امتیاز' : 'Pts';
  String get noStandings =>
      fa ? 'جدولی برای این لیگ نیست' : 'No table for this league';

  // League / team pages
  String get fixtures => fa ? 'بازی‌ها' : 'Fixtures';
  String get results => fa ? 'نتایج' : 'Results';
  String get upcoming => fa ? 'بازی‌های پیش رو' : 'Upcoming';
  String get past => fa ? 'بازی‌های گذشته' : 'Past matches';
  String get topScorers => fa ? 'گلزنان برتر' : 'Top scorers';
  String get assists => fa ? 'پاس گل' : 'Assists';
  String get goals => fa ? 'گل' : 'Goals';
  String get squad => fa ? 'بازیکنان' : 'Squad';
  String get follow => fa ? 'دنبال کردن' : 'Follow';
  String get following => fa ? 'دنبال می‌کنی' : 'Following';
  String get founded => fa ? 'تأسیس' : 'Founded';
  String get country => fa ? 'کشور' : 'Country';
  String get age => fa ? 'سن' : 'Age';
  String get position => fa ? 'پست' : 'Position';
  String get nationality => fa ? 'ملیت' : 'Nationality';
  String get noData => fa ? 'داده‌ای در دسترس نیست' : 'No data available';
  String get noDataHint => fa
      ? 'این بخش هنوز از سرور داده نمی‌گیرد؛ بعداً دوباره امتحان کن.'
      : 'The server has no data for this section yet; try again later.';
  String get performance => fa ? 'عملکرد' : 'Performance';

  // Search
  String get searchHint =>
      fa ? 'تیم، بازیکن یا لیگ…' : 'Team, player or league…';
  String get teams => fa ? 'تیم‌ها' : 'Teams';
  String get players => fa ? 'بازیکنان' : 'Players';
  String get leagues => fa ? 'لیگ‌ها' : 'Leagues';
  String get searchEmpty => fa ? 'چیزی پیدا نشد' : 'Nothing found';
  String get searchStart => fa
      ? 'نام تیم، بازیکن یا لیگ را بنویس'
      : 'Type a team, player or league name';
  String get playerInfo => fa ? 'اطلاعات بازیکن' : 'Player info';
  String get playerInfoHint => fa
      ? 'جزئیات بیشتر بازیکن فعلاً در دسترس نیست.'
      : 'More player detail is not available yet.';

  // Favorites
  String get favTeams => fa ? 'تیم‌های مورد علاقه' : 'Favorite teams';
  String get favLeagues => fa ? 'لیگ‌های مورد علاقه' : 'Favorite leagues';
  String get favNotify =>
      fa ? 'بازی‌های با اعلان' : 'Matches with notifications';
  String get favEmpty =>
      fa ? 'هنوز چیزی را دنبال نمی‌کنی' : 'You are not following anything yet';
  String get favEmptyHint => fa
      ? 'روی ستاره کنار تیم یا لیگ بزن تا اینجا بیاید.'
      : 'Tap the star next to a team or league to add it here.';
  String get remove => fa ? 'حذف' : 'Remove';

  // Settings
  String get language => fa ? 'زبان' : 'Language';
  String get persian => 'فارسی';
  String get english => 'English';
  String get theme => fa ? 'ظاهر' : 'Theme';
  String get themeDark => fa ? 'تیره' : 'Dark';
  String get themeLight => fa ? 'روشن' : 'Light';
  String get themeSystem => fa ? 'هماهنگ با گوشی' : 'System';
  String get notifications => fa ? 'اعلان‌ها' : 'Notifications';
  String get notifEnable => fa ? 'فعال‌سازی اعلان‌ها' : 'Enable notifications';
  String get notifGoal => fa ? 'گل' : 'Goals';
  String get notifKickoff => fa ? 'شروع بازی' : 'Kick-off';
  String get notifFulltime => fa ? 'پایان بازی' : 'Full time';
  String get notifHint => fa
      ? 'اعلان‌ها با بررسی دوره‌ای در پس‌زمینه کار می‌کنند و ممکن است چند دقیقه تأخیر داشته باشند.'
      : 'Notifications use periodic background checks and may arrive a few minutes late.';
  String get timezone => fa ? 'منطقه زمانی' : 'Time zone';
  String get textSize => fa ? 'اندازه متن' : 'Text size';
  String get spoilerFree => fa ? 'حالت بدون اسپویل' : 'Spoiler-free mode';
  String get spoilerFreeHint => fa
      ? 'نتیجه‌ها پنهان می‌شوند؛ برای دیدن هر نتیجه روی آن بزن.'
      : 'Scores are hidden; tap a score to reveal it.';
  String get calendar => fa ? 'تقویم' : 'Calendar';
  String get calendarJalali => fa ? 'شمسی' : 'Jalali';
  String get calendarGregorian => fa ? 'میلادی' : 'Gregorian';
  String get liveSocket =>
      fa ? 'سوکت زنده (آزمایشی)' : 'Live socket (experimental)';
  String get liveSocketHint => fa
      ? 'به‌جای بررسی دوره‌ای، اتصال زنده برای صفحه بازی باز می‌کند. ممکن است روی اینترنت ضعیف ناپایدار باشد.'
      : 'Opens a live connection on the match page instead of polling. May be unstable on weak connections.';
  String get about => fa ? 'درباره' : 'About';
  String get version => fa ? 'نسخه' : 'Version';
  String get dataSource => fa ? 'منبع داده' : 'Data source';
  String get dataSourceValue => fa
      ? 'سرور گل‌به‌گل (داده فوتبال از GOAL API)'
      : 'Gol-Be-Gol server (football data via GOAL API)';
  String get aboutText => fa
      ? 'گل‌به‌گل نتیجه زنده، برنامه بازی‌ها، جدول لیگ‌ها و جزئیات بازی را به فارسی و انگلیسی نشان می‌دهد.'
      : 'Gol-Be-Gol shows live scores, fixtures, league tables and match detail in Persian and English.';

  // Notifications (also used by the background worker)
  String goalNotifTitle(String team) => fa ? 'گل! $team' : 'Goal! $team';
  String kickoffNotifTitle(String match) =>
      fa ? 'بازی شروع شد: $match' : 'Kick-off: $match';
  String fulltimeNotifTitle(String match) =>
      fa ? 'پایان بازی: $match' : 'Full time: $match';
}
