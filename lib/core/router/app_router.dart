import '../../features/percolate/percolate_api.dart';
import '../../features/percolate/percolate_providers.dart';
import '../../features/percolate/percolate_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/connect_server_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/state/session_controller.dart';
import '../../features/auth/state/session_state.dart';
import '../../features/downloads/downloads_screen.dart';
import '../../features/ebook/comic_reader_screen.dart';
import '../../features/ebook/epub_reader_screen.dart';
import '../../features/ebook/pdf_reader_screen.dart';
import '../../features/library/home_shell_screen.dart';
import '../../features/library/item_detail_screen.dart';
import '../../features/library/library_detail_screens.dart';
import '../../features/library/library_grid_screen.dart';
import '../../features/library/search_screen.dart';
import '../../features/library/series_detail_screen.dart';
import '../../features/library/to_be_read_screen.dart';
import '../../features/localmedia/local_media_screen.dart';
import '../../features/player/now_playing_navigation.dart';
import '../../features/player/now_playing_screen.dart';
import '../../features/podcasts/recent_episodes_screen.dart';
import '../../models/library_series.dart';
import '../../features/settings/account_screen.dart';
import '../../features/settings/appearance_screen.dart';
import '../../features/settings/change_password_screen.dart';
import '../../features/settings/logs_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/stats/history_screen.dart';
import '../../features/stats/stats_screen.dart';
import '../../features/stats/year_in_review_screen.dart';
import 'go_router_refresh_notifier.dart';
import 'root_navigator_key.dart';
import 'splash_screen.dart';

/// PLAN.md Phase 1.4 (routes) + Phase 3 (real auth-gated redirects, added
/// once [SessionController] existed to check).
final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    refreshListenable: GoRouterRefreshNotifier(ref, sessionControllerProvider),
    redirect: (context, state) {
      final session = ref.read(sessionControllerProvider);
      final location = state.matchedLocation;
      // An invite link adds an account beside whatever is open.
      if (location == '/percolate' && state.uri.hasQuery) {
        return '/add-percolate?${state.uri.query}';
      }
      final adding = location == '/add-percolate';

      switch (session) {
        case SessionBootstrapping():
          return location == '/' || adding ? null : '/';
        case SessionPercolate():
          // the Audiobookshelf screens have no server to read from
          if (location == '/percolate' ||
              adding ||
              location.startsWith('/add-server') ||
              location == '/settings/appearance' ||
              location == '/logs') {
            return null;
          }
          return '/percolate';
        case SessionUnauthenticated():
          if (adding ||
              location == '/connect-server' ||
              location == '/login') {
            return null;
          }
          return '/connect-server';
        case SessionAuthenticated():
          // `/add-server*` is the signed-in "Add server or account" flow.
          if (location == '/' ||
              location == '/percolate' ||
              location == '/connect-server' ||
              location == '/login') {
            return '/home';
          }
          return null;
      }
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const SplashScreen()),
      GoRoute(
        path: '/connect-server',
        builder: (context, state) => const ConnectServerScreen(),
      ),
      GoRoute(
        path: '/percolate',
        // a fresh screen for each account opened, even where the router would
        // keep the page
        builder: (context, state) => Consumer(
          builder: (context, ref, _) => PercolateScreen(
            key: ObjectKey(ref.watch(percolateAccountProvider)),
          ),
        ),
      ),
      GoRoute(
        path: '/add-percolate',
        builder: (context, state) => PercolateScreen(
          // a second invite link starts the screen again
          key: ValueKey(state.uri.query),
          adding: true,
          found: state.extra is PercolateServer
              ? state.extra as PercolateServer
              : null,
          server: state.uri.queryParameters['server'],
          invite: state.uri.queryParameters['invite'],
          code: state.uri.queryParameters['code'],
          failed: state.uri.queryParameters['error_description'],
          pair: state.uri.queryParameters['pair'],
        ),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) =>
            LoginScreen(serverUrl: state.extra as String),
      ),
      GoRoute(
        path: '/add-server',
        builder: (context, state) => const ConnectServerScreen(addMode: true),
      ),
      GoRoute(
        path: '/add-server/login',
        builder: (context, state) =>
            LoginScreen(serverUrl: state.extra as String, addMode: true),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeShellScreen(),
      ),
      GoRoute(
        path: '/library/:libraryId',
        builder: (context, state) =>
            LibraryGridScreen(libraryId: state.pathParameters['libraryId']!),
      ),
      GoRoute(
        path: '/item/:itemId',
        builder: (context, state) =>
            ItemDetailScreen(itemId: state.pathParameters['itemId']!),
      ),
      GoRoute(
        path: '/author/:authorId',
        builder: (context, state) =>
            AuthorDetailScreen(authorId: state.pathParameters['authorId']!),
      ),
      GoRoute(
        path: '/collection/:collectionId',
        builder: (context, state) => CollectionDetailScreen(
          collectionId: state.pathParameters['collectionId']!,
        ),
      ),
      GoRoute(
        path: '/playlist/:playlistId',
        builder: (context, state) => PlaylistDetailScreen(
          playlistId: state.pathParameters['playlistId']!,
        ),
      ),
      GoRoute(
        path: '/to-be-read/:libraryId',
        builder: (context, state) =>
            ToBeReadScreen(libraryId: state.pathParameters['libraryId']!),
      ),
      GoRoute(
        path: '/series/:seriesId',
        builder: (context, state) => state.extra is LibrarySeries
            ? SeriesDetailScreen(series: state.extra as LibrarySeries)
            : SeriesLoaderScreen(
                seriesId: state.pathParameters['seriesId']!,
                libraryId: state.uri.queryParameters['library'],
                name: state.uri.queryParameters['name'] ?? 'Series',
              ),
      ),
      GoRoute(
        path: '/search/:libraryId',
        builder: (context, state) =>
            SearchScreen(libraryId: state.pathParameters['libraryId']!),
      ),
      GoRoute(
        path: '/now-playing',
        // Slides up from the bottom over whatever's underneath (matching
        // the mini-player's own "expand" chevron) rather than the default
        // platform push transition — and, since Flutter reverses a page
        // transition automatically on pop, closing it (via the AppBar's
        // down-chevron, see NowPlayingScreen) slides back down to match.
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: const NowPlayingScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return SlideTransition(
              position:
                  Tween<Offset>(
                    begin: const Offset(0, 1),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    ),
                  ),
              child: child,
            );
          },
        ),
      ),
      GoRoute(
        path: '/library/:libraryId/recent-episodes',
        builder: (context, state) =>
            RecentEpisodesScreen(libraryId: state.pathParameters['libraryId']!),
      ),
      GoRoute(
        path: '/reader/epub/:itemId',
        builder: (context, state) =>
            EpubReaderScreen(itemId: state.pathParameters['itemId']!),
      ),
      GoRoute(
        path: '/reader/pdf/:itemId',
        builder: (context, state) =>
            PdfReaderScreen(itemId: state.pathParameters['itemId']!),
      ),
      GoRoute(
        path: '/reader/comic/:itemId',
        builder: (context, state) =>
            ComicReaderScreen(itemId: state.pathParameters['itemId']!),
      ),
      GoRoute(
        path: '/downloads',
        builder: (context, state) => const DownloadsScreen(),
      ),
      GoRoute(
        path: '/local-media',
        builder: (context, state) => const LocalMediaScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/settings/appearance',
        builder: (context, state) => const AppearanceScreen(),
      ),
      GoRoute(
        path: '/account',
        builder: (context, state) => const AccountScreen(),
      ),
      GoRoute(
        path: '/account/password',
        builder: (context, state) => const ChangePasswordScreen(),
      ),
      GoRoute(path: '/stats', builder: (context, state) => const StatsScreen()),
      GoRoute(
        path: '/stats/year-in-review',
        builder: (context, state) => const YearInReviewScreen(),
      ),
      GoRoute(
        path: '/history',
        builder: (context, state) => const HistoryScreen(),
      ),
      GoRoute(path: '/logs', builder: (context, state) => const LogsScreen()),
    ],
  );

  // Pages opened over a Percolate account hold its connection, and the router
  // can keep them when one account gives way to another: close them.
  ref.listen(percolateAccountProvider, (previous, next) {
    if (previous != null) {
      rootNavigatorKey.currentState?.popUntil((r) => r.settings is Page);
    }
  });

  // See nowPlayingOpenProvider's doc comment: keeps that flag in sync with
  // the router's real current stack, so it's correct whether `/now-playing`
  // left the stack via a normal pop or via this same `redirect` replacing
  // the stack out from under it (e.g. a forced logout).
  router.routerDelegate.addListener(() {
    final isOpen = router.routerDelegate.currentConfiguration.matches.any(
      (match) => match.matchedLocation == '/now-playing',
    );
    ref.read(nowPlayingOpenProvider.notifier).state = isOpen;
  });

  return router;
});
