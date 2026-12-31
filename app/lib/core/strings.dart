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

  // v2 navigation / tools
  String get news => fa ? 'خبرها' : 'News';
  String get fantasy => fa ? 'فانتزی' : 'Fantasy';
  String get tools => fa ? 'ابزارها' : 'Tools';
  String get lineupBuilder => fa ? 'ترکیب‌ساز' : 'Lineup builder';
  String get comparePlayers => fa ? 'مقایسه بازیکنان' : 'Compare players';
  String get compare => fa ? 'مقایسه' : 'Compare';
  String get profile => fa ? 'پروفایل' : 'Profile';
  String get overview => fa ? 'نمای کلی' : 'Overview';
  String get timeline => fa ? 'خط زمانی' : 'Timeline';
  String get commentary => fa ? 'گزارش لحظه‌ای' : 'Commentary';
  String get coach => fa ? 'سرمربی' : 'Coach';
  String get rating => fa ? 'امتیاز' : 'Rating';
  String get form => fa ? 'فرم' : 'Form';
  String get recentSearches => fa ? 'جستجوهای اخیر' : 'Recent searches';
  String get clearAll => fa ? 'پاک کردن همه' : 'Clear all';
  String get suggestions => fa ? 'پیشنهادها' : 'Suggestions';
  String get cachedResults => fa ? 'نتیجه ذخیره‌شده' : 'Saved results';

  // Player page
  String get shirtNumber => fa ? 'شماره پیراهن' : 'Shirt number';
  String get seasonStats => fa ? 'آمار فصل' : 'Season stats';
  String get appearances => fa ? 'بازی' : 'Appearances';
  String get minutes => fa ? 'دقیقه' : 'Minutes';
  String get yellowCards => fa ? 'کارت زرد' : 'Yellow cards';
  String get redCards => fa ? 'کارت قرمز' : 'Red cards';
  String get cleanSheets => fa ? 'کلین‌شیت' : 'Clean sheets';
  String get saves => fa ? 'مهار' : 'Saves';
  String get shots => fa ? 'شوت' : 'Shots';
  String get keyPasses => fa ? 'پاس کلیدی' : 'Key passes';
  String get tackles => fa ? 'تکل' : 'Tackles';
  String get perMatch => fa ? 'عملکرد بازی‌به‌بازی' : 'Match by match';
  String get noPlayerStats => fa
      ? 'آمار فصلی این بازیکن هنوز از سرور نمی‌آید.'
      : 'Season stats for this player are not available from the server yet.';
  String get favPlayer => fa ? 'بازیکن مورد علاقه' : 'Favorite player';
  String get favPlayers => fa ? 'بازیکنان مورد علاقه' : 'Favorite players';
  String get pickPlayer => fa ? 'انتخاب بازیکن' : 'Pick a player';
  String get pickTeam => fa ? 'انتخاب تیم' : 'Pick a team';
  String get playerA => fa ? 'بازیکن اول' : 'Player one';
  String get playerB => fa ? 'بازیکن دوم' : 'Player two';
  String get compareHint => fa
      ? 'دو بازیکن انتخاب کن تا آمار واقعی‌شان کنار هم بیاید.'
      : 'Pick two players to compare their real stats side by side.';
  String get compareMissing => fa
      ? 'برای مقایسه، آمار هر دو بازیکن لازم است و فعلاً کامل نیست.'
      : 'Comparison needs stats for both players, which are not complete yet.';

  // News
  String get newsAll => fa ? 'همه خبرها' : 'All news';
  String get newsTransfers => fa ? 'نقل‌وانتقالات' : 'Transfers';
  String get newsSourceNote => fa
      ? 'منبع خبرها ESPN است و متن خبرها به انگلیسی منتشر می‌شود.'
      : 'News source: ESPN. Articles are published in English.';
  String get newsEmpty => fa ? 'خبری در دسترس نیست' : 'No news available';
  String get openArticle => fa ? 'باز کردن خبر' : 'Open article';

  // Fantasy
  String get fantasyTitle => fa ? 'فانتزی گل‌به‌گل' : 'Gol-Be-Gol Fantasy';
  String get fantasyLocalNote => fa
      ? 'تیم فانتزی روی همین گوشی ذخیره می‌شود؛ لیگ چندنفره آنلاین هنوز فعال نیست.'
      : 'Your fantasy team is stored on this device; online multiplayer leagues are not available yet.';
  String get budget => fa ? 'بودجه' : 'Budget';
  String get remaining => fa ? 'مانده' : 'Left';
  String get virtualPrice => fa ? 'قیمت مجازی' : 'Virtual price';
  String get captain => fa ? 'کاپیتان' : 'Captain';
  String get makeCaptain => fa ? 'کاپیتان کن' : 'Make captain';
  String get formation => fa ? 'چیدمان' : 'Formation';
  String get transfers => fa ? 'تعویض‌ها' : 'Transfers';
  String get transfersLeft =>
      fa ? 'تعویض باقی‌مانده این هفته' : 'Transfers left this week';
  String get totalPoints => fa ? 'امتیاز کل' : 'Total points';
  String get computePoints =>
      fa ? 'محاسبه امتیاز هفته' : 'Compute weekly points';
  String get pointsHistory => fa ? 'سابقه امتیازها' : 'Points history';
  String get scoringFormula => fa
      ? 'امتیازدهی از رویدادهای واقعی بازی‌های اخیر لیگ حساب می‌شود: گل مهاجم ۴، هافبک ۵، مدافع/دروازه‌بان ۶؛ پاس گل ۳؛ کلین‌شیت مدافع/دروازه‌بانِ حاضر در ترکیب ۴؛ کارت زرد ۱-، قرمز ۳-؛ کاپیتان دوبرابر. دقیقه بازی در داده‌ها نیست، پس امتیاز حضور داده نمی‌شود.'
      : 'Points come from real events in recent league matches: goal FWD 4, MID 5, DEF/GK 6; assist 3; clean sheet for a DEF/GK in the lineup 4; yellow -1, red -3; captain doubles. Minutes are not in the data, so there are no appearance points.';
  String get privateLeague =>
      fa ? 'لیگ خصوصی (محلی)' : 'Private league (local)';
  String get leagueCode => fa ? 'کد لیگ' : 'League code';
  String get shareInvite => fa ? 'اشتراک دعوت' : 'Share invite';
  String get localLeagueNote => fa
      ? 'این لیگ فعلاً فقط روی گوشی توست و جدولش فقط تیم خودت را نشان می‌دهد؛ رقیب ساختگی نداریم.'
      : 'This league currently lives only on your device and its table shows only your team; there are no fake opponents.';
  String get myTeam => fa ? 'تیم من' : 'My team';
  String get teamOfWeek => fa ? 'تیم هفته' : 'Team of the week';
  String get totwByRating =>
      fa ? 'بر اساس امتیاز بازیکنان' : 'Based on player ratings';
  String get totwByGoals => fa ? 'بر اساس گلزنی' : 'Based on goals scored';
  String get pickFromPool =>
      fa ? 'انتخاب از لیست بازیکنان' : 'Pick from player pool';
  String get poolEmpty => fa
      ? 'لیست بازیکنان فانتزی این لیگ هنوز از سرور نمی‌آید.'
      : 'The fantasy player pool for this league is not available from the server yet.';
  String get overBudget => fa ? 'بودجه کافی نیست' : 'Not enough budget';
  String get alreadyPicked =>
      fa ? 'این بازیکن قبلاً انتخاب شده' : 'Already picked';
  String get squadIncomplete => fa
      ? 'ترکیب کامل نیست؛ همه خانه‌ها را پر کن.'
      : 'Squad is incomplete; fill every slot.';
  String get priceFormula => fa ? 'فرمول قیمت مجازی' : 'Virtual price formula';
  String get goalkeeper => fa ? 'دروازه‌بان' : 'Goalkeeper';
  String get defenders => fa ? 'مدافعان' : 'Defenders';
  String get midfielders => fa ? 'هافبک‌ها' : 'Midfielders';
  String get forwards => fa ? 'مهاجمان' : 'Forwards';
  String get removePlayer => fa ? 'حذف بازیکن' : 'Remove player';
  String get tapSlotToPick =>
      fa ? 'برای انتخاب بازیکن روی خانه بزن' : 'Tap a slot to pick a player';

  // Lineup builder
  String get builderHint => fa
      ? 'چیدمان را انتخاب کن، روی هر خانه بزن و بازیکن را از جستجو یا علاقه‌مندی‌ها بردار. ترکیب روی گوشی ذخیره می‌شود.'
      : 'Pick a formation, tap a slot and choose a player from search or favorites. Your lineup is saved on this device.';
  String get shareLineup => fa ? 'اشتراک ترکیب' : 'Share lineup';
  String get resetLineup => fa ? 'پاک کردن ترکیب' : 'Clear lineup';
  String get manualName => fa ? 'نام دستی' : 'Manual name';
  String get manualNameHint =>
      fa ? 'نام بازیکن را بنویس' : 'Type a player name';
  String get add => fa ? 'افزودن' : 'Add';
  String get emptySlot => fa ? 'خالی' : 'Empty';

  // Profile
  String get localProfile => fa ? 'پروفایل محلی' : 'Local profile';
  String get localProfileNote => fa
      ? 'این پروفایل فقط روی همین گوشی است؛ حساب کاربری و ورود نداریم.'
      : 'This profile lives only on this device; there is no account or sign-in.';
  String get yourName => fa ? 'نام تو' : 'Your name';
  String get avatarColor => fa ? 'رنگ آواتار' : 'Avatar color';
  String get favoriteTeam => fa ? 'تیم محبوب' : 'Favorite team';
  String get favoritePlayer => fa ? 'بازیکن محبوب' : 'Favorite player';
  String get notSet => fa ? 'انتخاب نشده' : 'Not set';
  String get save => fa ? 'ذخیره' : 'Save';

  // Updater
  String get checkUpdates => fa ? 'بررسی به‌روزرسانی' : 'Check for updates';
  String get autoUpdateCheck =>
      fa ? 'بررسی خودکار به‌روزرسانی' : 'Auto-check for updates';
  String get updateAvailable => fa ? 'نسخه جدید هست' : 'Update available';
  String get upToDate => fa ? 'آخرین نسخه را داری' : 'You are up to date';
  String get updateCheckFailed => fa
      ? 'بررسی به‌روزرسانی انجام نشد؛ اینترنت را بررسی کن.'
      : 'Update check failed; check your connection.';
  String get downloadUpdate => fa ? 'دانلود و نصب' : 'Download & install';
  String get downloading => fa ? 'در حال دانلود…' : 'Downloading…';
  String get cancel => fa ? 'لغو' : 'Cancel';
  String get later => fa ? 'بعداً' : 'Later';
  String get changelog => fa ? 'تغییرات این نسخه' : 'What changed';
  String get verifying => fa ? 'در حال بررسی صحت فایل…' : 'Verifying file…';
  String get updateVerifyFailed => fa
      ? 'صحت فایل دانلودشده تأیید نشد؛ نصب انجام نمی‌شود.'
      : 'The downloaded file could not be verified; it will not be installed.';
  String get updateDownloadFailed => fa
      ? 'دانلود کامل نشد؛ دوباره تلاش کن.'
      : 'Download did not complete; please try again.';
  String get installPermissionNote => fa
      ? 'برای نصب، اندروید ممکن است اجازه «نصب از این برنامه» بخواهد؛ آن را فعال کن و دوباره بزن.'
      : 'Android may ask to allow installs from this app; enable it and try again.';
  String get notifRedCard => fa ? 'کارت قرمز' : 'Red cards';

  // Advanced match data (shot map / momentum / ratings / heatmap)
  String get shotMap => fa ? 'نقشه شوت' : 'Shot map';
  String get momentum => fa ? 'مومنتوم' : 'Momentum';
  String get playerRatings => fa ? 'امتیاز بازیکنان' : 'Player ratings';
  String get heatmap => fa ? 'هیت‌مپ' : 'Heatmap';
  String get allShots => fa ? 'همه' : 'All';
  String get expectedGoals =>
      fa ? 'گل مورد انتظار (xG)' : 'Expected goals (xG)';
  String get shotGoal => fa ? 'گل' : 'Goal';
  String get shotOnTarget => fa ? 'در چارچوب' : 'On target';
  String get shotOffTarget => fa ? 'خارج از چارچوب' : 'Off target';
  String get shotBlocked => fa ? 'بلاک‌شده' : 'Blocked';
  String get shotSaved => fa ? 'مهار شده' : 'Saved';
  String get shotOther => fa ? 'شوت' : 'Shot';
  String get shotMapHint => fa
      ? 'اندازه هر نقطه بر اساس xG همان شوت است؛ روی نقطه یا ردیف بزن تا جزئیاتش بیاید.'
      : 'Dot size follows each shot\'s xG; tap a dot or a row for detail.';
  String get noShots => fa
      ? 'هنوز شوتی برای این بازی ثبت نشده'
      : 'No shots recorded for this match yet';
  String get momentumHint => fa
      ? 'فشار حمله در هر دقیقه؛ ستون سبز یعنی فشار تیم میزبان و ستون نارنجی یعنی فشار تیم مهمان.'
      : 'Attacking pressure per minute; green bars are home pressure, orange bars away pressure.';
  String get noMomentum => fa
      ? 'داده مومنتوم برای این بازی نیست'
      : 'No momentum data for this match';
  String get noRatings => fa
      ? 'امتیاز بازیکنان برای این بازی نیست'
      : 'No player ratings for this match';
  String get heatmapTeam => fa ? 'کل تیم' : 'Whole team';
  String get heatmapNote => fa
      ? 'هیت‌مپ داده بعد از بازی است و ممکن است چند ساعت بعد از پایان بازی منتشر شود؛ زنده نیست.'
      : 'Heatmaps are post-match data and may appear hours after full time; they are not live.';
  String get heatmapAfterMatch => fa
      ? 'هیت‌مپ بعد از پایان بازی می‌آید و ممکن است چند ساعت طول بکشد.'
      : 'The heatmap arrives after the match and may take a few hours.';
  String get heatmapNotYet => fa
      ? 'هیت‌مپ این بازی هنوز منتشر نشده؛ ممکن است چند ساعت بعد از پایان بازی بیاید.'
      : 'This match\'s heatmap is not published yet; it may appear hours after full time.';
  String get attackingDirection =>
      fa ? 'جهت حمله: از چپ به راست' : 'Attacking left to right';
  String get advancedNotConfigured => fa
      ? 'منبع داده پیشرفته هنوز وصل نشده'
      : 'Advanced data source not connected yet';
  String get advancedNotConfiguredHint => fa
      ? 'نقشه شوت، مومنتوم، امتیاز بازیکنان و هیت‌مپ وقتی منبع داده وصل شود اینجا می‌آیند.'
      : 'Shot map, momentum, player ratings and heatmap will appear here once the data source is connected.';
  String get advancedNoMatch => fa
      ? 'این بازی در منبع داده پیشرفته پیدا نشد'
      : 'This match was not found in the advanced data source';
  String get advancedUnsupportedLeague => fa
      ? 'داده پیشرفته برای این لیگ در دسترس نیست'
      : 'Advanced data is not available for this league';
  String get advancedUnsupportedHint => fa
      ? 'منبع‌های نقشه شوت و هیت‌مپ این لیگ را پوشش نمی‌دهند؛ بقیه بخش‌های بازی مثل همیشه کار می‌کنند.'
      : 'The shot-map and heatmap sources do not cover this league; the rest of the match page works as usual.';
  String get advancedNotStarted =>
      fa ? 'بازی هنوز شروع نشده' : 'The match has not started yet';
  String get advancedNotStartedHint => fa
      ? 'نقشه شوت و مومنتوم از شروع بازی اینجا می‌آیند.'
      : 'The shot map and momentum will appear here once the match starts.';
  String get advancedSpoilerHint => fa
      ? 'حالت بدون اسپویل روشن است؛ این بخش نتیجه بازی را لو می‌دهد.'
      : 'Spoiler-free mode is on; this section would reveal the result.';
  String get dataFrom => fa ? 'منبع داده' : 'Data from';

  // Notifications (also used by the background worker)
  String goalNotifTitle(String team) => fa ? 'گل! $team' : 'Goal! $team';
  String kickoffNotifTitle(String match) =>
      fa ? 'بازی شروع شد: $match' : 'Kick-off: $match';
  String fulltimeNotifTitle(String match) =>
      fa ? 'پایان بازی: $match' : 'Full time: $match';
  String redCardNotifTitle(String match) =>
      fa ? 'کارت قرمز در بازی $match' : 'Red card in $match';
}
