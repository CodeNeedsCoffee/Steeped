import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/core/theme/bookshelf_skin.dart';
import 'package:steeped/core/theme/skin.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/features/percolate/percolate_book.dart';
import 'package:steeped/features/percolate/percolate_browse.dart';
import 'package:steeped/features/percolate/percolate_book_edit.dart';
import 'package:steeped/features/percolate/percolate_circles.dart';
import 'package:steeped/features/percolate/percolate_controls.dart';
import 'package:steeped/features/percolate/percolate_guardian.dart';
import 'package:steeped/features/percolate/percolate_home.dart';
import 'package:steeped/features/percolate/percolate_invites.dart';
import 'package:steeped/features/percolate/percolate_library.dart';
import 'package:steeped/features/percolate/percolate_list.dart';
import 'package:steeped/features/percolate/percolate_notices.dart';
import 'package:steeped/features/percolate/percolate_privacy.dart';
import 'package:steeped/features/percolate/percolate_profile.dart';
import 'package:steeped/features/percolate/percolate_readers.dart';
import 'package:steeped/features/percolate/percolate_releases.dart';
import 'package:steeped/features/percolate/percolate_security.dart';
import 'package:steeped/features/percolate/percolate_sharing.dart';
import 'package:steeped/features/percolate/percolate_shelves.dart';
import 'package:steeped/features/percolate/percolate_social.dart';
import 'package:steeped/features/percolate/percolate_stats.dart';
import 'package:steeped/features/percolate/percolate_upload.dart';
import 'package:steeped/features/percolate/percolate_you.dart';

import 'fake_server.dart';

const _long = 'The Extraordinarily Long Title of a Very Patient Book';
const _book = PercolateBook(
  id: 'b',
  title: _long,
  authors: 'A Writer With A Long Name',
  series: 'A Long Running Series',
  hasAudio: true,
  ownerId: 'me',
);

FakeServer _server() => FakeServer({
  '/api/v1/features': {
    'kindle': {'available': true, 'from_address': 'library@a-long-domain.test'},
    'koreader': {'server_path': '/koreader'},
    'lookup': true,
  },
  '/api/v1/koreader': {'readers': <Object>[]},
  '/auth/v1/user': {'factors': <Object>[]},
  '/rest/v1/rpc/my_storage': [
    {'used_bytes': 123456789, 'limit_bytes': 100000000000},
  ],
  '/rest/v1/rpc/my_stats': {
    'total_ms': 360000000,
    'year_ms': 36000000,
    'days': ['2026-12-01', '2026-12-02'],
    'finished': 12,
    'goal': 52,
  },
  '/rest/v1/profiles': [
    {'id': 'them', 'display_name': 'Somebody With A Long Name'},
  ],
  '/rest/v1/books': [
    {'id': 'b', 'title': _long, 'owner_id': 'me', 'spice': 3},
  ],
  '/rest/v1/progress': [
    {
      'user_id': 'me',
      'book_id': 'b',
      'percent': 40,
      'finished_at': null,
      'recorded_at': '2026-12-01T00:00:00Z',
    },
  ],
});

void main() {
  final api = fakeApi(_server());
  final screens = <String, Widget Function()>{
    'home': () => Scaffold(
      body: PercolateHome(api: api, books: const [_book], onOpen: (_) {}),
    ),
    'library': () => Scaffold(
      body: PercolateLibrary(
        api: api,
        books: const [_book],
        downloaded: const {},
        onOpen: (_) {},
      ),
    ),
    'you': () => PercolateYouScreen(
      api: api,
      name: _long,
      streak: 12,
      downloads: 3,
      reports: true,
      onSignOut: () {},
      onDelete: () {},
    ),
    'downloads': () => const PercolateDownloadsScreen(),
    'circle': () => PercolateCircleScreen(
      api: api,
      circle: const PercolateCircle(
        id: 'g',
        name: _long,
        open: false,
        owned: true,
        joined: true,
      ),
    ),
    'wishes': () => PercolateWishesScreen(api: api),
    'find books': () => PercolateBrowseScreen(api: api),
    'a found book': () => PercolateFindScreen(
      api: api,
      wished: PercolateWished(api),
      book: const PercolateFind(
        ref: 'OL1W',
        title: _long,
        author: _long,
        series: _long,
        year: 1999,
      ),
    ),
    'together': () => Scaffold(body: PercolateTogether(api: api)),
    'book': () => PercolateBookScreen(api: api, book: _book),
    'access': () => PercolateBookAccessScreen(api: api, book: _book),
    'members': () => PercolateMembersScreen(
      api: api,
      circle: const PercolateCircle(
        id: 'g',
        name: _long,
        open: false,
        owned: true,
        joined: true,
      ),
    ),
    'progress shares': () =>
        PercolateProgressSharesScreen(api: api, book: _book),
    'follow': () => PercolateFollowScreen(api: api, book: _book),
    'readers': () => PercolateReadersScreen(api: api),
    'privacy': () => PercolatePrivacyScreen(api: api),
    'security': () => PercolateSecurityScreen(api: api),
    'sharing': () => PercolateSharingScreen(api: api),
    'invites': () => PercolateInvitesScreen(api: api),
    'releases': () => PercolateReleasesScreen(api: api),
    'shelves': () => PercolateShelvesScreen(api: api),
    'to be read': () => PercolateListScreen.toBeRead(api: api),
    'pick books': () => PercolatePickBooks(api: api, books: const [_book]),
    'bookmarks': () => PercolateBookmarksScreen(api: api, book: _book),
    'profile': () =>
        PercolateProfileScreen(api: api, person: 'them', name: _long),
    'edit profile': () => PercolateEditProfileScreen(
      api: api,
      card: PercolateProfileCard(
        username: 'them',
        name: _long,
        joined: DateTime(2026),
        bio: _long,
        emoji: '🦊',
        color: 2,
        hidden: const {'wishes'},
        stats: null,
      ),
    ),
    'guardian': () => PercolateGuardianScreen(api: api),
    'child': () => PercolateChildScreen(api: api, id: 'them', name: _long),
    'reports': () => PercolateReportsScreen(api: api),
    'stats': () => PercolateStatsScreen(api: api),
    'notices': () => PercolateNoticesScreen(api: api),
    'upload': () => PercolateUploadScreen(api: api),
  };

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    testWidgets('$name fits a small phone with text twice the size', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        app(
          screen(),
          api: api,
          scale: 2,
          theme: const BookshelfSkin().buildTheme(ThemeVariant.dark),
        ),
      );
      await tester.pumpAndSettle();
      // Scrolling builds the rows below the fold.
      for (var i = 0; i < 4; i++) {
        final list = find.byType(Scrollable);
        if (list.evaluate().isEmpty) break;
        await tester.drag(list.first, const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }
}
