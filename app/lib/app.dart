import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'core/nav.dart';
import 'core/theme.dart';
import 'data/store.dart';
import 'data/updater.dart';
import 'ui/fantasy_page.dart';
import 'ui/favorites_page.dart';
import 'ui/home_page.dart';
import 'ui/news_page.dart';
import 'ui/search_page.dart';
import 'ui/update_dialog.dart';

class GolBeGolApp extends StatelessWidget {
  const GolBeGolApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          return MaterialApp(
            title: state.s.appName,
            debugShowCheckedModeBanner: false,
            navigatorKey: navigatorKey,
            theme: golTheme(dark: false),
            darkTheme: golTheme(dark: true),
            themeMode: state.themeMode,
            locale: Locale(state.lang),
            supportedLocales: const [Locale('fa'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, child) {
              // Respect the user's text-size setting on top of the OS scale.
              final media = MediaQuery.of(context);
              return MediaQuery(
                data: media.copyWith(
                  textScaler: TextScaler.linear(
                    media.textScaler.scale(1) * state.textScale,
                  ),
                ),
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const _Shell(),
          );
        },
      ),
    );
  }
}

/// Bottom-navigation shell: Home, News, Fantasy, Search, Favorites.
/// Settings and the local profile live behind the home header icons, so
/// five tabs stay uncrowded. Pages stay alive in an IndexedStack so
/// scroll position and loaded data survive tab switches.
class _Shell extends StatefulWidget {
  const _Shell();
  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // Throttled (12h) in-app update check on launch.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final release = await updater.checkOnLaunch();
      if (release == null || !mounted) return;
      unawaited(showUpdateDialog(context, release));
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.app.s;
    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: IndexedStack(
          key: const ValueKey('shell'),
          index: _index,
          children: const [
            HomePage(),
            NewsPage(),
            FantasyPage(),
            SearchPage(),
            FavoritesPage(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: s.home,
          ),
          NavigationDestination(
            icon: const Icon(Icons.newspaper_outlined),
            selectedIcon: const Icon(Icons.newspaper_rounded),
            label: s.news,
          ),
          NavigationDestination(
            icon: const Icon(Icons.emoji_events_outlined),
            selectedIcon: const Icon(Icons.emoji_events_rounded),
            label: s.fantasy,
          ),
          NavigationDestination(
            icon: const Icon(Icons.search_rounded),
            label: s.search,
          ),
          NavigationDestination(
            icon: const Icon(Icons.star_border_rounded),
            selectedIcon: const Icon(Icons.star_rounded),
            label: s.favorites,
          ),
        ],
      ),
    );
  }
}
