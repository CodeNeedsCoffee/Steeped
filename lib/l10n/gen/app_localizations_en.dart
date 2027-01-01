// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Steeped';

  @override
  String get connectToServer => 'Connect to Server';

  @override
  String get serverAddress => 'Server address';

  @override
  String get audiobookshelfExampleCom => 'books.example.com';

  @override
  String get continueLabel => 'Continue';

  @override
  String get logIn => 'Log In';

  @override
  String get username => 'Username';

  @override
  String get password => 'Password';

  @override
  String get deleteAllDownloadsTitle => 'Delete all downloads?';

  @override
  String get thisRemovesEveryDownloadedBook =>
      'This removes every downloaded book and episode from this device. They remain on the server and can be downloaded again.';

  @override
  String get cancel => 'Cancel';

  @override
  String get deleteAll => 'Delete All';

  @override
  String get downloads => 'Downloads';

  @override
  String get deleteAllDownloadsTooltip => 'Delete all downloads';

  @override
  String failedToLoad(Object error) {
    return 'Failed to load: $error';
  }

  @override
  String get noDownloadsYet => 'No downloads yet.';

  @override
  String get deleteDownload => 'Delete download';

  @override
  String get storageIsRunningLowDelete =>
      'Storage is running low. Delete a download to free up space.';

  @override
  String get tableOfContents => 'Table of Contents';

  @override
  String get readingSettingsTooltip => 'Reading settings';

  @override
  String get downloadingBook => 'Downloading book…';

  @override
  String get readingSettings => 'Reading Settings';

  @override
  String get font => 'Font';

  @override
  String get sans => 'Sans';

  @override
  String get serif => 'Serif';

  @override
  String get bold => 'Bold';

  @override
  String get fontSize => 'Font size';

  @override
  String get lineSpacing => 'Line spacing';

  @override
  String get theme => 'Theme';

  @override
  String get light => 'Light';

  @override
  String get dark => 'Dark';

  @override
  String get black => 'Black';

  @override
  String get downloading => 'Downloading…';

  @override
  String get noLibrariesOnThisServer => 'No libraries on this server.';

  @override
  String failedToLoadLibraries(Object error) {
    return 'Failed to load libraries: $error';
  }

  @override
  String get retry => 'Retry';

  @override
  String get viewDownloads => 'View Downloads';

  @override
  String get search => 'Search';

  @override
  String get settings => 'Settings';

  @override
  String get latestEpisodes => 'Latest Episodes';

  @override
  String failedToLoadHomeShelves(Object error) {
    return 'Failed to load home shelves: $error';
  }

  @override
  String get nothingToShowYet => 'Nothing to show yet.';

  @override
  String failedToLoadSeries(Object error) {
    return 'Failed to load series: $error';
  }

  @override
  String get noSeriesInThisLibrary => 'No series in this library.';

  @override
  String bookCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books',
      one: '1 book',
    );
    return '$_temp0';
  }

  @override
  String get canTReachTheServer =>
      'Can\'t reach the server. Showing downloaded content.';

  @override
  String get continueListening => 'Continue Listening';

  @override
  String get noDownloadedContentYet => 'No downloaded content yet.';

  @override
  String browsingNeedsAConnection(Object label) {
    return '$label browsing needs a connection.';
  }

  @override
  String get moreActions => 'More actions';

  @override
  String get discardProgressButton => 'Discard progress';

  @override
  String get play => 'Play';

  @override
  String get read => 'Read';

  @override
  String get readAgain => 'Read again';

  @override
  String narratedBy(Object join) {
    return 'Narrated by $join';
  }

  @override
  String isnTSupportedYetNo(Object format) {
    return '.$format isn\'t supported yet — no pure-Dart RAR decoder exists for CBR.';
  }

  @override
  String downloadSeries(Object name) {
    return 'Download series: $name';
  }

  @override
  String get download => 'Download';

  @override
  String get downloaded => 'Downloaded';

  @override
  String get name => 'Name';

  @override
  String couldNotLoadPlaylists(Object e) {
    return 'Could not load playlists: $e';
  }

  @override
  String get addToPlaylist => 'Add to playlist';

  @override
  String get newPlaylistEllipsis => 'New playlist…';

  @override
  String addedTo(Object name) {
    return 'Added to \"$name\"';
  }

  @override
  String couldNotCreatePlaylist(Object e) {
    return 'Could not create playlist: $e';
  }

  @override
  String itemCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String playlistUpdateFailed(Object e) {
    return 'Playlist update failed: $e';
  }

  @override
  String couldNotLoadCollections(Object e) {
    return 'Could not load collections: $e';
  }

  @override
  String get addToCollection => 'Add to collection';

  @override
  String get newCollectionEllipsis => 'New collection…';

  @override
  String couldNotCreateCollection(Object e) {
    return 'Could not create collection: $e';
  }

  @override
  String books(Object count) {
    return '$count books';
  }

  @override
  String collectionUpdateFailed(Object e) {
    return 'Collection update failed: $e';
  }

  @override
  String get goToAuthor => 'Go to author';

  @override
  String get goToSeries => 'Go to series';

  @override
  String get details => 'Details';

  @override
  String get downloadStarted => 'Download started';

  @override
  String downloadFailed(Object e) {
    return 'Download failed: $e';
  }

  @override
  String get markFinished => 'Mark finished';

  @override
  String couldNotUpdate(Object e) {
    return 'Could not update: $e';
  }

  @override
  String get notAvailableForThisItem => 'Not available for this item';

  @override
  String couldNotOpen(Object e) {
    return 'Could not open: $e';
  }

  @override
  String failedToLoadAuthors(Object e) {
    return 'Failed to load authors: $e';
  }

  @override
  String get noAuthorsInThisLibrary => 'No authors in this library.';

  @override
  String failedToLoadCollections(Object e) {
    return 'Failed to load collections: $e';
  }

  @override
  String get newCollection => 'New collection';

  @override
  String get noCollectionsYet => 'No collections yet.';

  @override
  String bookCountDuration(num count, String duration) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books',
      one: '1 book',
    );
    return '$_temp0 · $duration';
  }

  @override
  String failedToLoadPlaylists(Object e) {
    return 'Failed to load playlists: $e';
  }

  @override
  String get newPlaylist => 'New playlist';

  @override
  String get noPlaylistsYet => 'No playlists yet.';

  @override
  String itemCountDuration(num count, String duration) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0 · $duration';
  }

  @override
  String failedToLoadAuthor(Object e) {
    return 'Failed to load author: $e';
  }

  @override
  String get rename => 'Rename';

  @override
  String get delete => 'Delete';

  @override
  String failedToLoadCollection(Object e) {
    return 'Failed to load collection: $e';
  }

  @override
  String get playAll => 'Play all';

  @override
  String get downloadAll => 'Download all';

  @override
  String queuedDownloads(Object n) {
    return 'Queued $n downloads';
  }

  @override
  String get thisCollectionIsEmpty => 'This collection is empty.';

  @override
  String get removeFromCollection => 'Remove from collection';

  @override
  String couldNotReorder(Object e) {
    return 'Could not reorder: $e';
  }

  @override
  String failedToLoadPlaylist(Object e) {
    return 'Failed to load playlist: $e';
  }

  @override
  String get thisPlaylistIsEmpty => 'This playlist is empty.';

  @override
  String get remove => 'Remove';

  @override
  String libraryLabel(Object total) {
    return 'Library ($total)';
  }

  @override
  String get sort => 'Sort';

  @override
  String get filter => 'Filter';

  @override
  String get clearAll => 'Clear all';

  @override
  String couldNotLoadFilters(Object e) {
    return 'Could not load filters: $e';
  }

  @override
  String get filterBy => 'Filter by';

  @override
  String get back => 'Back';

  @override
  String get nothingToFilterOn => 'Nothing to filter on.';

  @override
  String get searchBooksSeriesAuthors => 'Search books, series, authors…';

  @override
  String get noResults => 'No results.';

  @override
  String get searchInBook => 'Search in book';

  @override
  String get searchInBookHint => 'Type at least 2 letters';

  @override
  String timeLeftInBook(String duration) {
    return '$duration left';
  }

  @override
  String searchFailed(Object error) {
    return 'Search failed: $error';
  }

  @override
  String get searchThisLibrary => 'Search this library.';

  @override
  String get recentSearches => 'Recent searches';

  @override
  String get clear => 'Clear';

  @override
  String get seriesUnavailable => 'Series unavailable.';

  @override
  String get localMedia => 'Local Media';

  @override
  String get importAFile => 'Import a file';

  @override
  String imported(Object title) {
    return 'Imported \"$title\"';
  }

  @override
  String get noLocalMediaYetTap =>
      'No local media yet. Tap + to import an audio file from this device — these never touch the server.';

  @override
  String get discardProgressTitle => 'Discard progress?';

  @override
  String allListeningProgressForWill(Object title) {
    return 'All listening progress for \"$title\" will be removed. The book itself is not affected.';
  }

  @override
  String get discard => 'Discard';

  @override
  String get progressDiscarded => 'Progress discarded';

  @override
  String couldNotDiscardProgress(Object e) {
    return 'Could not discard progress: $e';
  }

  @override
  String get expand => 'Expand';

  @override
  String rewindSeconds(Object jumpBackSeconds) {
    return 'Rewind $jumpBackSeconds seconds';
  }

  @override
  String forwardSeconds(Object jumpForwardSeconds) {
    return 'Forward $jumpForwardSeconds seconds';
  }

  @override
  String get close => 'Close';

  @override
  String get stopPlayback => 'Stop and close player';

  @override
  String get queue => 'Queue';

  @override
  String get timeDisplayTooltip => 'Time display';

  @override
  String get sleepTimer => 'Sleep Timer';

  @override
  String get timeDisplayMenu => 'Time Display';

  @override
  String get markAsFinished => 'Mark as Finished';

  @override
  String get discardProgressMenu => 'Discard Progress';

  @override
  String get bookmarks => 'Bookmarks';

  @override
  String get chapters => 'Chapters';

  @override
  String get tracks => 'Tracks';

  @override
  String minutes(Object minutes) {
    return '$minutes minutes';
  }

  @override
  String get endOfChapter => 'End of chapter';

  @override
  String get cancelTimer => 'Cancel timer';

  @override
  String get cancelDownload => 'Cancel download';

  @override
  String get queueFinished => 'Queue finished.';

  @override
  String queueNamed(Object name) {
    return 'Queue: $name';
  }

  @override
  String get removeFromQueue => 'Remove from queue';

  @override
  String get noBookmarksYet => 'No bookmarks yet';

  @override
  String get deleteBookmarkTooltip => 'Delete bookmark';

  @override
  String get addBookmarkAtCurrentPosition => 'Add bookmark at current position';

  @override
  String get addBookmark => 'Add Bookmark';

  @override
  String get note => 'Note';

  @override
  String get add => 'Add';

  @override
  String get failedToAddBookmark => 'Failed to add bookmark';

  @override
  String get deleteBookmarkTitle => 'Delete bookmark?';

  @override
  String thisRemovesFromTheServer(Object title) {
    return 'This removes \"$title\" from the server.';
  }

  @override
  String get failedToDeleteBookmark => 'Failed to delete bookmark';

  @override
  String get playbackSpeed => 'Playback Speed';

  @override
  String get exactSpeed => 'Exact speed';

  @override
  String get setLabel => 'Set';

  @override
  String get resetTo1x => 'Reset to 1x';

  @override
  String get restart => 'Restart';

  @override
  String min(Object sleepExtendMinutes) {
    return '+$sleepExtendMinutes min';
  }

  @override
  String get dismiss => 'Dismiss';

  @override
  String syncWaitingTooltip(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count progress updates',
      one: '1 progress update',
    );
    return '$_temp0 waiting to sync — tap to retry';
  }

  @override
  String get chapter => 'Chapter';

  @override
  String get book => 'Book';

  @override
  String get noEpisodesYet => 'No episodes yet.';

  @override
  String get downloadEpisode => 'Download episode';

  @override
  String get deleteDownloadedEpisode => 'Delete downloaded episode';

  @override
  String get noRecentEpisodes => 'No recent episodes.';

  @override
  String get account => 'Account';

  @override
  String get server => 'Server';

  @override
  String get downloadsAllowed => 'Downloads allowed';

  @override
  String get uploadsAllowed => 'Uploads allowed';

  @override
  String get updatesAllowed => 'Updates allowed';

  @override
  String get deletesAllowed => 'Deletes allowed';

  @override
  String get changePassword => 'Change Password';

  @override
  String get logOut => 'Sign out';

  @override
  String get appearance => 'Appearance';

  @override
  String get skin => 'Skin';

  @override
  String get passwordChanged => 'Password changed.';

  @override
  String get currentPassword => 'Current password';

  @override
  String get newPassword => 'New password';

  @override
  String atLeastCharacters(Object minPasswordLength) {
    return 'At least $minPasswordLength characters';
  }

  @override
  String get confirmNewPassword => 'Confirm new password';

  @override
  String get changingYourPasswordSignsYou =>
      'Changing your password signs you out on your other devices. This one stays signed in.';

  @override
  String get appUpdates => 'App updates';

  @override
  String get appUpdatesUnavailable =>
      'Built without Shorebird: no over-the-air updates';

  @override
  String get appUpdatesStoreBuild => 'Store build, no patch installed';

  @override
  String appUpdatesPatch(int number) {
    return 'Patch $number';
  }

  @override
  String appUpdatesPatchReady(int current, int next) {
    return 'Patch $current, patch $next applies on next launch';
  }

  @override
  String appUpdatesStorePatchReady(int next) {
    return 'Store build, patch $next applies on next launch';
  }

  @override
  String get logs => 'Logs';

  @override
  String get clearLogs => 'Clear logs';

  @override
  String get noLogEntriesYet => 'No log entries yet.';

  @override
  String get stats => 'Stats';

  @override
  String get history => 'History';

  @override
  String get rssFeeds => 'RSS Feeds';

  @override
  String get adminNotYetImplemented => 'Admin tools will be added later';

  @override
  String get jumpBack => 'Jump back';

  @override
  String get jumpForward => 'Jump forward';

  @override
  String get allowSeekingOnLockScreen =>
      'Allow seeking on lock-screen controls';

  @override
  String get showADraggableProgressBar =>
      'Show a draggable progress bar in the notification and lock screen';

  @override
  String get autoRewindOnResume => 'Auto-rewind on resume';

  @override
  String get stepBackALittleWhen => 'Step back a little when you press play';

  @override
  String get rewindFurtherAfterLongPauses => 'Rewind further after long pauses';

  @override
  String get autoRewindScaleHint => '2x after 5 minutes, 3x after an hour';

  @override
  String get scaleElapsedTimeBySpeed => 'Scale elapsed time by speed';

  @override
  String get showNowPlayingSTime =>
      'Show Now Playing\'s time as real-world minutes at your current speed';

  @override
  String get showTracksTab => 'Show Tracks tab';

  @override
  String get onNowPlayingAddA =>
      'On Now Playing, add a toggle to switch between chapters and a multi-file book\'s raw audio-file tracks';

  @override
  String get defaultDuration => 'Default duration';

  @override
  String get extendBy => 'Extend by';

  @override
  String get fadeOutBeforePausing => 'Fade out before pausing';

  @override
  String get fadeLength => 'Fade length';

  @override
  String get sleepChimeBeforePausing => 'Chime 30 seconds before pausing';

  @override
  String get startAutomaticallyAtNight => 'Start automatically at night';

  @override
  String get beginTheDefaultTimerWhen =>
      'Begin the default timer when playback starts inside the window';

  @override
  String get treatMeteredWiFiLike => 'Treat metered Wi-Fi like cellular';

  @override
  String get applyTheChoicesAboveTo =>
      'Apply the choices above to metered Wi-Fi, such as a phone hotspot';

  @override
  String get rememberLibrarySection => 'Remember library section';

  @override
  String get reopenOnBooksAuthorsCollections =>
      'Reopen on Books, Authors, Collections or Playlists, whichever you used last';

  @override
  String get collapseSeries => 'Collapse series';

  @override
  String get showEachSeriesAsA =>
      'Show each series as a single tile in the Books grid';

  @override
  String get maskServerAddress => 'Mask server address';

  @override
  String get hideTheAddressOnThe =>
      'Hide the address on the Account and login screens until tapped';

  @override
  String get hapticFeedback => 'Haptic feedback';

  @override
  String get keepScreenAwakeWhilePlaying => 'Keep screen awake while playing';

  @override
  String get lockToPortrait => 'Lock to portrait';

  @override
  String get language => 'Language';

  @override
  String get englishTheOnlyLanguageTranslated =>
      'English is the only language for now. More languages will be added later.';

  @override
  String get english => 'English';

  @override
  String get itemsPerList => 'Items per list';

  @override
  String get howManyEntriesEachBrowse =>
      'How many entries each browse list shows';

  @override
  String get newestBookFirstInA => 'Newest book first in a series';

  @override
  String get otherwiseBooksListInReading =>
      'Otherwise books list in reading order';

  @override
  String get showSyncFailedIndicator => 'Show sync-failed indicator';

  @override
  String get badgeOnThePlayerWhile =>
      'Badge on the player while progress updates are waiting to sync';

  @override
  String get importOnDeviceAudioFiles =>
      'Import on-device audio files that never came from the server';

  @override
  String get unrestrictedBackgroundPlayback =>
      'Unrestricted background playback';

  @override
  String get progressSync => 'Progress sync';

  @override
  String get retryNow => 'Retry now';

  @override
  String get always => 'Always';

  @override
  String get ask => 'Ask';

  @override
  String get never => 'Never';

  @override
  String historyWithCount(Object total) {
    return 'History ($total)';
  }

  @override
  String get noListeningHistoryYet => 'No listening history yet.';

  @override
  String get yearInReview => 'Year in Review';

  @override
  String get last7Days => 'Last 7 Days';

  @override
  String get recentSessions => 'Recent Sessions';

  @override
  String inReview(Object year) {
    return '$year in Review';
  }

  @override
  String get noListeningActivityYetThis =>
      'No listening activity yet this year.';

  @override
  String listenedIn(Object year) {
    return 'listened in $year';
  }

  @override
  String get topItems => 'Top Items';

  @override
  String get byDayOfWeek => 'By day of week';

  @override
  String get markedFinished => 'Marked finished';

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '${hours}h ${minutes}m';
  }

  @override
  String durationMinutes(int minutes) {
    return '${minutes}m';
  }

  @override
  String durationHoursDecimal(String hours) {
    return '${hours}h';
  }

  @override
  String get finished => 'Finished';

  @override
  String percentComplete(int percent) {
    return '$percent% complete';
  }

  @override
  String percentCompleteTimeLeft(int percent, String time) {
    return '$percent% complete · $time left';
  }

  @override
  String chaptersCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters',
      one: '1 chapter',
    );
    return '$_temp0';
  }

  @override
  String allBooksAlreadyDownloaded(String series) {
    return 'Every book in \"$series\" is already downloaded.';
  }

  @override
  String downloadingBooksFromSeries(num count, String series) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Downloading $count books from \"$series\".',
      one: 'Downloading 1 book from \"$series\".',
    );
    return '$_temp0';
  }

  @override
  String get downloadingEllipsis => 'Downloading…';

  @override
  String get episodes => 'Episodes';

  @override
  String episodesCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes',
      one: '1 episode',
    );
    return '$_temp0';
  }

  @override
  String episodesCountIncomplete(num count, int incomplete) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes',
      one: '1 episode',
    );
    return '$_temp0 · $incomplete incomplete';
  }

  @override
  String percentPlayed(int percent) {
    return '$percent% played';
  }

  @override
  String percentPlayedDuration(int percent, String duration) {
    return '$percent% played · $duration';
  }

  @override
  String downloadedWithSize(String size) {
    return 'Downloaded · $size';
  }

  @override
  String get calculatingStorage => 'Calculating storage used…';

  @override
  String downloadsUse(String used) {
    return 'Downloads use $used';
  }

  @override
  String downloadsUseWithFree(String used, String free) {
    return 'Downloads use $used · $free free';
  }

  @override
  String get extractingPages => 'Extracting pages…';

  @override
  String pageOfTotal(Object page, Object total) {
    return '$page / $total';
  }

  @override
  String chapterNumber(int number) {
    return 'Chapter $number';
  }

  @override
  String get sectionPlayback => 'Playback';

  @override
  String get sectionSleepTimer => 'Sleep Timer';

  @override
  String get sectionData => 'Data';

  @override
  String get sectionLibrary => 'Library';

  @override
  String get sectionUserInterface => 'User Interface';

  @override
  String get sectionEreader => 'Ereader';

  @override
  String get sectionLinkedBooks => 'Linked books';

  @override
  String get sectionStreaks => 'Streaks';

  @override
  String get showStreakChip => 'Show streak on Home';

  @override
  String get showStreakChipHint =>
      'A flame with your current streak in the Home bar';

  @override
  String get streakBar => 'Daily bar';

  @override
  String get streakBarHint =>
      'How much listening and reading counts as an active day';

  @override
  String get streakBarAny => 'Any activity';

  @override
  String streakBarMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get streakForgive => 'Forgive a missed day';

  @override
  String get streakForgiveHint =>
      'One missed day is bridged, at most once a week';

  @override
  String get streakWeekly => 'Weekly streak';

  @override
  String get streakWeeklyHint =>
      'Count weeks with at least one active day instead of days';

  @override
  String streakWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks',
      one: '1 week',
    );
    return '$_temp0';
  }

  @override
  String get streakAtRisk => 'Listen or read today to keep it going';

  @override
  String streakSavedDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count missed days forgiven',
      one: '1 missed day forgiven',
    );
    return '$_temp0';
  }

  @override
  String get longestStreak => 'Longest streak';

  @override
  String get streakReminder => 'Daily reminder';

  @override
  String get streakReminderHint =>
      'A notification in the evening if you have a streak and have not listened or read yet';

  @override
  String get streakReminderTime => 'Reminder time';

  @override
  String get streakReminderTest => 'Send a test reminder';

  @override
  String get streakReminderTestHint => 'Shows one in a few seconds';

  @override
  String get streakReminderQuiet => 'Quiet hours';

  @override
  String get streakReminderQuietHint => 'No reminders between 10 pm and 8 am';

  @override
  String get streakReminderAskTitle => 'Turn on reminders?';

  @override
  String get streakReminderAskBody =>
      'Steeped will send one notification a day, only when you have a streak going and have not listened or read yet. It is created on this phone; nothing is sent to a server. You can turn it off here at any time.';

  @override
  String get streakReminderAskTurnOn => 'Turn on';

  @override
  String get streakReminderDenied =>
      'Notifications are turned off for Steeped. Allow them in the system settings to get reminders.';

  @override
  String get reminderChannelName => 'Streak reminders';

  @override
  String get reminderTitle => 'Steeped';

  @override
  String streakBanner(String unit) {
    return 'Keep your $unit streak going: listen or read today';
  }

  @override
  String streakMilestone(String unit) {
    return '$unit in a row. Nicely done!';
  }

  @override
  String get linkSyncToAudio => 'Ebook to audiobook';

  @override
  String get linkSyncToEbook => 'Audiobook to ebook';

  @override
  String get switchToAudiobook => 'Switch to audiobook';

  @override
  String get listenWhileReading => 'Listen while reading';

  @override
  String get showPlayer => 'Show player';

  @override
  String get hidePlayer => 'Hide player';

  @override
  String get switchToEbook => 'Switch to ebook';

  @override
  String get readAlong => 'Read along';

  @override
  String get linkSwitchBehaviour => 'When switching';

  @override
  String get linkSwitchAsk => 'Ask';

  @override
  String get linkSwitchSwitch => 'Switch';

  @override
  String get linkSwitchBoth => 'Both';

  @override
  String get linkFollowSetting => 'Follow the audio while reading';

  @override
  String get linkDockSetting => 'Player strip in the reader';

  @override
  String get followAudio => 'Follow';

  @override
  String get followingAudio => 'Following audio';

  @override
  String get playFromHere => 'Play from here';

  @override
  String get expandPlayer => 'Expand player';

  @override
  String timeLeftShort(String time) {
    return '$time left';
  }

  @override
  String get linkSyncOff => 'Off';

  @override
  String get linkSyncEstimated => 'Estimated';

  @override
  String get linkSyncPrecise => 'Precise';

  @override
  String get linkSyncPreciseHint =>
      'Listens to the audio on this phone to find the exact words (uses the microphone permission; nothing leaves the device)';

  @override
  String get preciseFinding => 'Finding your place…';

  @override
  String get preciseListening => 'Listening to the audiobook…';

  @override
  String preciseListeningStep(int step, int of) {
    return 'Listening to the audiobook… check $step of $of';
  }

  @override
  String get preciseTakesAMoment => 'This can take up to a minute';

  @override
  String get preciseApproximate =>
      'Approximate spot - couldn\'t match the words';

  @override
  String get preciseNeedsPermission =>
      'Precise needs the microphone permission to run speech recognition (the microphone is not used)';

  @override
  String get preciseNeedsSpeechPermission =>
      'Precise needs the speech recognition permission (it runs on this iPhone; nothing is sent to Apple or the server)';

  @override
  String get precisePreparingModel => 'Preparing speech model';

  @override
  String get precisePreparingModelHint =>
      'Downloading Apple\'s on-device speech model. This happens once.';

  @override
  String get preciseModelFailed =>
      'Couldn\'t install the speech model. Check your connection and storage, then try again.';

  @override
  String get preciseDownloadFirst =>
      'On iPhone, Precise works on downloaded audiobooks. Download the audiobook to use it.';

  @override
  String get preciseUnavailable =>
      'This phone has no on-device speech recognition for Precise';

  @override
  String get linkSyncOffHint =>
      'Switching opens the other format where you left it';

  @override
  String get linkSyncEstimatedHint =>
      'Switching jumps to the matching chapter and spot';

  @override
  String get linkedEbook => 'Linked ebook';

  @override
  String get linkedAudiobook => 'Linked audiobook';

  @override
  String get linkBook => 'Link ebook or audiobook';

  @override
  String get linkBookNone => 'No matching book found';

  @override
  String get linkBookSearch => 'Search by title';

  @override
  String get linkBookPick => 'Link to this book?';

  @override
  String linkBookMatchedBy(String reason) {
    return 'Matched by $reason';
  }

  @override
  String get linkReasonAsin => 'ASIN';

  @override
  String get linkReasonIsbn => 'ISBN';

  @override
  String get linkReasonAuthorTitle => 'author and title';

  @override
  String get unlinkBook => 'Unlink';

  @override
  String get listenLinked => 'Listen';

  @override
  String get readLinked => 'Read';

  @override
  String get sectionAndroidAuto => 'Android Auto';

  @override
  String get sectionAdvanced => 'Advanced';

  @override
  String get autoRewindOff => 'Off';

  @override
  String secondsShort(int seconds) {
    return '${seconds}s';
  }

  @override
  String get progressSyncAllSynced => 'Everything is synced';

  @override
  String updatesWaitingToSync(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count updates waiting to sync',
      one: '1 update waiting to sync',
    );
    return '$_temp0';
  }

  @override
  String get batteryExempt =>
      'Exempt from battery optimization — audio won\'t be throttled while the phone is locked';

  @override
  String get batteryRecommended =>
      'Recommended — keeps audio from stalling while the phone is locked. Opens Android\'s battery list: find Steeped and choose Don\'t optimize';

  @override
  String get sortTitle => 'Title';

  @override
  String get sortAuthor => 'Author';

  @override
  String get sortDateAdded => 'Date added';

  @override
  String get sortPublishedYear => 'Published year';

  @override
  String get sortDuration => 'Duration';

  @override
  String get sortLastPlayed => 'Last played';

  @override
  String get sortRandom => 'Random';

  @override
  String get filterGenre => 'Genre';

  @override
  String get filterTag => 'Tag';

  @override
  String get filterAuthor => 'Author';

  @override
  String get filterNarrator => 'Narrator';

  @override
  String get filterSeries => 'Series';

  @override
  String get filterLanguage => 'Language';

  @override
  String get filterProgress => 'Progress';

  @override
  String get filterEbook => 'Ebook';

  @override
  String get progressInProgress => 'In progress';

  @override
  String get progressFinished => 'Finished';

  @override
  String get progressNotStarted => 'Not started';

  @override
  String get progressNotFinished => 'Not finished';

  @override
  String get ebookHas => 'Has ebook';

  @override
  String get ebookNone => 'No ebook';

  @override
  String get sectionBooks => 'Books';

  @override
  String get sectionAuthors => 'Authors';

  @override
  String get sectionCollections => 'Collections';

  @override
  String get sectionPlaylists => 'Playlists';

  @override
  String get themeSystem => 'Follow system';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeBlack => 'Black';

  @override
  String get themeSystemShort => 'System';

  @override
  String get skinGlassModernName => 'Glass Modern';

  @override
  String get skinGlassModernDescription =>
      'Frosted glass surfaces over a deep dark background, translucent cards.';

  @override
  String get skinBookshelfName => 'Bookshelf';

  @override
  String get skinBookshelfDescription =>
      'Warm wood and paper tones with book-spine styled covers.';

  @override
  String get sortAscending => 'Ascending';

  @override
  String get sortDescending => 'Descending';

  @override
  String get showEveryBook => 'Show every book';

  @override
  String get collapseSeriesTooltip => 'Collapse series';

  @override
  String get listView => 'List view';

  @override
  String get gridView => 'Grid view';

  @override
  String skinSelectedSuffix(String skin) {
    return '$skin, selected';
  }

  @override
  String get tabHome => 'Home';

  @override
  String get tabSeries => 'Series';

  @override
  String get tabLibrary => 'Library';

  @override
  String get live => 'Live';

  @override
  String get connecting => 'Connecting';

  @override
  String get authFailed => 'Auth failed';

  @override
  String get offline => 'Offline';

  @override
  String get author => 'Author';

  @override
  String get collection => 'Collection';

  @override
  String get playlist => 'Playlist';

  @override
  String get renameCollection => 'Rename collection';

  @override
  String get deleteCollectionTitle => 'Delete collection?';

  @override
  String deleteCollectionMessage(String name) {
    return '\"$name\" will be deleted for everyone on this server.';
  }

  @override
  String get renamePlaylist => 'Rename playlist';

  @override
  String get deletePlaylistTitle => 'Delete playlist?';

  @override
  String deletePlaylistMessage(String name) {
    return '\"$name\" will be deleted.';
  }

  @override
  String get save => 'Save';

  @override
  String get create => 'Create';

  @override
  String get narrators => 'Narrators';

  @override
  String get genres => 'Genres';

  @override
  String get tags => 'Tags';

  @override
  String get nothingMatchesFilter => 'Nothing matches this filter.';

  @override
  String get libraryIsEmpty => 'This library is empty.';

  @override
  String get pause => 'Pause';

  @override
  String sleepTimerTooltipActive(String time) {
    return 'Sleep timer: $time';
  }

  @override
  String get sleepTimerTooltip => 'Sleep timer';

  @override
  String get chapterLabel => 'Chapter';

  @override
  String get bookLabel => 'Book';

  @override
  String trackNumber(int number) {
    return 'Track $number';
  }

  @override
  String speedInputError(Object min, Object max) {
    return 'Enter a number between $min and $max.';
  }

  @override
  String get hideExactSpeed => 'Hide exact speed';

  @override
  String get enterExactSpeed => 'Enter exact speed';

  @override
  String get startTimer => 'Start timer';

  @override
  String get sleepTimerEnded => 'Sleep timer ended';

  @override
  String chapterEndsIn(String time) {
    return 'Chapter ends in $time';
  }

  @override
  String sleepIn(String time) {
    return 'Sleep in $time';
  }

  @override
  String get dailyAverage => 'Daily average';

  @override
  String get bestDay => 'Best day';

  @override
  String get daysListened => 'Days listened';

  @override
  String get currentStreak => 'Current streak';

  @override
  String get thisWeek => 'This week';

  @override
  String get itemsFinished => 'Items finished';

  @override
  String streakDays(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get daysActive => 'Days active';

  @override
  String streakDaysShort(int count) {
    return '${count}d';
  }

  @override
  String logEntrySubtitle(String tag, String when) {
    return '$tag · $when';
  }

  @override
  String logEntrySubtitleRepeated(String tag, String when, int count) {
    return '$tag · $when · ×$count';
  }

  @override
  String get enterServerAddress => 'Enter a server address.';

  @override
  String get serverNotInitialized =>
      'This server has no admin account set up yet — finish setup in a browser first.';

  @override
  String get somethingWentWrong => 'Something went wrong. Try again.';

  @override
  String get couldntReachCheckConnection =>
      'Couldn\'t reach that server — check the address and your connection.';

  @override
  String get couldntConnectCheckServer =>
      'Couldn\'t connect. Check the address and that the server is online.';

  @override
  String serverRespondedWithError(Object code) {
    return 'Server responded with an error ($code). Check the address.';
  }

  @override
  String get couldntReachTryAgain =>
      'Couldn\'t reach that server. Check the address and try again.';

  @override
  String get enterUsername => 'Enter a username.';

  @override
  String get incorrectCredentials => 'Incorrect username or password.';

  @override
  String get lostConnection => 'Lost connection to the server.';

  @override
  String get loginFailed => 'Login failed. Try again.';

  @override
  String get couldntChangePasswordCheckCurrent =>
      'Couldn\'t change your password. Check your current password.';

  @override
  String get passwordChangeNotAllowed =>
      'Your account isn\'t allowed to change its password.';

  @override
  String get tooManyAttempts =>
      'Too many attempts. Wait a minute and try again.';

  @override
  String get couldntChangePassword =>
      'Couldn\'t change your password. Try again.';

  @override
  String get pwEnterCurrent => 'Enter your current password.';

  @override
  String get pwEnterNew => 'Enter a new password.';

  @override
  String pwTooShort(int min) {
    return 'New password must be at least $min characters.';
  }

  @override
  String get pwSame => 'New password must be different from your current one.';

  @override
  String get pwMismatch => 'New passwords don\'t match.';

  @override
  String get cellularStreamTitle => 'Stream over cellular?';

  @override
  String get cellularDownloadTitle => 'Download over cellular?';

  @override
  String get cellularStreamBody =>
      'You\'re on a mobile connection. Streaming will use your data. Your choice is remembered until the app restarts.';

  @override
  String get cellularDownloadBody =>
      'You\'re on a mobile connection. Downloading will use your data. Your choice is remembered until the app restarts.';

  @override
  String get notNow => 'Not now';

  @override
  String get streamAction => 'Stream';

  @override
  String get downloadAction => 'Download';

  @override
  String get cellularStreamBlocked =>
      'Streaming over cellular is off in Settings → Data.';

  @override
  String get cellularDownloadBlocked =>
      'Downloading over cellular is off in Settings → Data.';

  @override
  String get switchAccountTitle => 'Switch account?';

  @override
  String switchAccountWhilePlaying(String server) {
    return 'Playback will stop. Switch to $server?';
  }

  @override
  String get switchAction => 'Switch';

  @override
  String removeAccountTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String removeAccountMessage(String server) {
    return 'Signs out of $server on this device. Downloads from it can be kept or deleted.';
  }

  @override
  String get removeAndDeleteDownloads => 'Remove and delete downloads';

  @override
  String get removeKeepDownloads => 'Remove, keep downloads';

  @override
  String get accounts => 'Accounts';

  @override
  String get menu => 'Menu';

  @override
  String get addServerOrAccount => 'Add server or account';

  @override
  String get manageAccounts => 'Manage accounts';

  @override
  String continueAsAccount(String name) {
    return 'Continue as $name';
  }

  @override
  String get savedAccounts => 'Saved accounts';

  @override
  String get sectionAccount => 'Account';

  @override
  String get askBeforeSwitching => 'Ask before switching while playing';

  @override
  String get askBeforeSwitchingHint =>
      'Switching servers or accounts stops playback';

  @override
  String get showOtherServerDownloads => 'Show downloads from other servers';

  @override
  String get showOtherServerDownloadsHint =>
      'Keep downloaded books from your other servers in the Downloads list';

  @override
  String downloadsFromServer(String server) {
    return 'Downloads from $server';
  }

  @override
  String accountOnServer(String name, String server) {
    return '$name on $server';
  }

  @override
  String get addAccountTitle => 'Add server or account';

  @override
  String get more => 'More';

  @override
  String get readingProgress => 'Reading progress';

  @override
  String get highlight => 'Highlight';

  @override
  String get bookmarkThisPage => 'Bookmark this page';

  @override
  String get bookmarksAndHighlights => 'Bookmarks and highlights';

  @override
  String get highlights => 'Highlights';

  @override
  String get noHighlightsYet =>
      'No highlights yet. Select text and choose Highlight.';

  @override
  String get epubReadingMode => 'Books (EPUB)';

  @override
  String get pdfReadingMode => 'PDF';

  @override
  String get comicReadingMode => 'Comics';

  @override
  String get pagedMode => 'Pages';

  @override
  String get scrollMode => 'Scroll';

  @override
  String get tapToTurnPages => 'Tap screen edges to turn pages';

  @override
  String get keepScreenOn => 'Keep screen on while reading';

  @override
  String get brightness => 'Brightness';

  @override
  String get justifyText => 'Justify text';

  @override
  String get margins => 'Margins';

  @override
  String get marginsSides => 'Left and right margins';

  @override
  String get marginsTopBottom => 'Top and bottom margins';

  @override
  String readingPercent(int percent) {
    return 'Continue reading ($percent%)';
  }

  @override
  String get percolateWhere => 'Where is your library?';

  @override
  String get percolateAddress => 'Server address';

  @override
  String get percolateSignIn => 'Sign in';

  @override
  String get percolateEmail => 'Email';

  @override
  String get percolateEmailCode => 'Email me a code';

  @override
  String get percolateCheckEmail => 'Check your email';

  @override
  String get percolateCode => 'Code';

  @override
  String get percolateSearch => 'Search';

  @override
  String get percolateNoBooks => 'No books to show yet.';

  @override
  String get percolateWentWrong => 'Something went wrong. Try again.';

  @override
  String get percolatePlay => 'Play';

  @override
  String get percolatePause => 'Pause';

  @override
  String get percolateSignOut => 'Sign out';

  @override
  String get percolateDeleteAccount => 'Delete account';

  @override
  String get percolateDeleteTitle => 'Delete your account?';

  @override
  String get percolateDeleteBody =>
      'Your account, your uploaded books and your listening history are removed for good. This can\'t be undone.';

  @override
  String get percolateDeleteChildren =>
      'These child accounts will be deleted too:';

  @override
  String get percolateDelete => 'Delete';

  @override
  String get percolateDeleted => 'Your account was deleted.';

  @override
  String get percolateListen => 'Listen';

  @override
  String get percolateDownload => 'Download';

  @override
  String get percolateRemoveDownload => 'Remove download';

  @override
  String get percolateRead => 'Read';

  @override
  String get percolateReviews => 'Reviews';

  @override
  String get percolateNothingToOpen =>
      'Nothing here can be opened in the app yet.';

  @override
  String get percolateTwoFactor => 'Enter the code from your authenticator app';

  @override
  String get percolateLibrary => 'Library';

  @override
  String get percolateTogether => 'Together';

  @override
  String get percolateFriends => 'Friends';

  @override
  String get percolateCircles => 'Circles';

  @override
  String get percolateWishes => 'Wish list';

  @override
  String get percolateAdd => 'Add';

  @override
  String get percolateFindFriend => 'Add a friend by username';

  @override
  String get percolateRequestMaybe =>
      'If someone has that username, they’ll get your request.';

  @override
  String get percolateRequestSent => 'Request sent.';

  @override
  String get percolateAccept => 'Accept';

  @override
  String get percolateDecline => 'Remove';

  @override
  String get percolateWaiting => 'Waiting for their answer';

  @override
  String get percolateWantsFriend => 'Wants to be friends';

  @override
  String get percolateNoFriends => 'No friends yet.';

  @override
  String get percolateDiscoverable => 'Let others find me by username';

  @override
  String get percolateNewCircle => 'New circle';

  @override
  String get percolateCircleName => 'Name';

  @override
  String get percolateOpenCircle => 'Anyone on this server can join';

  @override
  String get percolateJoin => 'Join';

  @override
  String get percolateJoinByCode => 'Join with an invite code';

  @override
  String get percolateLeave => 'Leave';

  @override
  String get percolateDeleteCircle => 'Delete circle';

  @override
  String get percolateInviteCode => 'Make an invite code';

  @override
  String get percolatePost => 'Write a post';

  @override
  String get percolateInviteFriends => 'Invite friends';

  @override
  String get percolateNoFriendsToInvite =>
      'Add friends first, or give someone an invite code.';

  @override
  String get percolateAlreadyIn => 'Already in';

  @override
  String get percolateAlreadyAsked => 'Invited, waiting for an answer';

  @override
  String get percolateSendInvites => 'Send invites';

  @override
  String percolateInvitesSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count invites sent',
      one: 'Invite sent',
      zero: 'No new invites',
    );
    return '$_temp0';
  }

  @override
  String get percolateInviteCodeBody =>
      'For someone who isn’t your friend here yet';

  @override
  String percolateCircleAsk(String name, String circle) {
    return '$name invited you to join $circle';
  }

  @override
  String get percolateDeclineInvite => 'Decline';

  @override
  String percolateNoticeJoined(String name, String circle) {
    return '$name joined $circle';
  }

  @override
  String get percolateAlertCircles => 'Circle invites and new members';

  @override
  String get percolateNoPosts => 'No posts yet.';

  @override
  String get percolateRemove => 'Delete';

  @override
  String get percolateNoReviews => 'No reviews yet.';

  @override
  String percolateRating(String stars) {
    return 'Rating: $stars';
  }

  @override
  String get percolateReviewText => 'What did you think?';

  @override
  String get percolateSpoiler => 'Contains spoilers';

  @override
  String get percolateFriendsOnly => 'Friends only';

  @override
  String get percolateSave => 'Save';

  @override
  String get percolateNoWishes => 'Nothing on the list yet.';

  @override
  String get percolateWishTitle => 'Title';

  @override
  String get percolateWishAuthor => 'Author';

  @override
  String get percolateShareWish => 'Let friends see it';

  @override
  String get percolateAudiobook => 'Audiobook';

  @override
  String get percolateEbook => 'Ebook';

  @override
  String get percolatePrint => 'Print';

  @override
  String get percolateComic => 'Comic';

  @override
  String get percolateGot => 'Got it';

  @override
  String get percolateShareBooks => 'Share all my books';

  @override
  String get bookmarkAdded => 'Bookmark added';

  @override
  String get percolateListenTogether => 'Listen together';

  @override
  String get percolateOnlyIControl => 'Only I can pause and skip';

  @override
  String get percolateStartTogether => 'Start';

  @override
  String get percolateTogetherNow => 'Listening together';

  @override
  String percolateInvited(String name) {
    return '$name (invited)';
  }

  @override
  String get percolateInviteListen => 'Invite';

  @override
  String get percolateMessage => 'Message';

  @override
  String get percolateEndTogether => 'End for everyone';

  @override
  String percolateInvitedYou(String name) {
    return '$name invited you to listen';
  }

  @override
  String get percolateNotYourBook => 'You don\'t have this book.';

  @override
  String get percolateReadTogether => 'Read together';

  @override
  String get percolateReadInvite => 'Invited you to read together';

  @override
  String percolatePercent(int percent) {
    return '$percent%';
  }

  @override
  String get percolatePickBook => 'Choose a book for this circle';

  @override
  String get percolateCheckpointName => 'Checkpoint name';

  @override
  String get percolateCheckpointAt => 'How far in, from 0 to 100';

  @override
  String get percolateHideUntil => 'Hide until readers reach my place';

  @override
  String get percolateNotices => 'Notifications';

  @override
  String get percolateNoNotices => 'Nothing new.';

  @override
  String percolateNoticeFriendRequest(String name) {
    return '$name wants to be friends';
  }

  @override
  String percolateNoticeFriendAccepted(String name) {
    return '$name accepted your friend request';
  }

  @override
  String percolateNoticeTandem(String name, String title) {
    return '$name invited you to read $title together';
  }

  @override
  String percolateNoticeCheckpoint(String circle, String label) {
    return 'New checkpoint in $circle: $label';
  }

  @override
  String percolateNoticeAnnounced(String title) {
    return 'Announced: $title';
  }

  @override
  String percolateNoticeOut(String title) {
    return 'Out now: $title';
  }

  @override
  String percolateNoticeWish(String title) {
    return 'From your wish list: $title is here';
  }

  @override
  String get percolateNoticeServerDown => 'The server has stopped answering';

  @override
  String get percolateStayHere => 'Stay where I was';

  @override
  String get percolateJumpThere => 'Jump there';

  @override
  String percolateContinueFromReading(int percent) {
    return 'You\'ve read to $percent% since you last listened. Start listening from there?';
  }

  @override
  String percolateContinueFromListening(int percent) {
    return 'You\'ve listened to $percent% since you last read. Start reading from there?';
  }

  @override
  String get percolateKindle => 'Save a copy for Kindle';

  @override
  String get percolateKindleSaved =>
      'Saved. Open it with the Kindle app, or upload it at amazon.com/sendtokindle.';

  @override
  String get percolateStats => 'Stats';

  @override
  String get percolateHoursThisYear => 'Time spent reading this year';

  @override
  String get percolateHoursAllTime => 'Time spent reading all time';

  @override
  String get percolateStreak => 'Days in a row';

  @override
  String get percolateFinishedThisYear => 'Books finished this year';

  @override
  String percolateGoal(int done, int goal) {
    return '$done of $goal books';
  }

  @override
  String get percolateSetGoal => 'Set a goal for this year';

  @override
  String get percolateGoalQuestion => 'Books to finish this year';

  @override
  String get percolateReadElsewhere => 'I\'ve read some on paper';

  @override
  String get percolateReport => 'Report';

  @override
  String get percolateReportWhy => 'What\'s wrong with it?';

  @override
  String get percolateReported => 'Reported. Thank you.';

  @override
  String percolateBlock(String name) {
    return 'Block $name';
  }

  @override
  String get percolateBlockBody =>
      'You won\'t see each other\'s posts or anything shared, and your friendship ends.';

  @override
  String get percolateBlocked => 'Blocked';

  @override
  String get percolateBlockedPerson => 'Someone';

  @override
  String get percolateUnblock => 'Unblock';

  @override
  String get percolateLoading => 'Loading';

  @override
  String get percolateAlerts => 'Notification settings';

  @override
  String get percolateAlertFriends => 'Friend requests and replies';

  @override
  String get percolateAlertJams => 'Invitations to listen together';

  @override
  String get percolateAlertTandem => 'Invitations to read together';

  @override
  String get percolateAlertCheckpoints => 'New checkpoints in your circles';

  @override
  String get percolateAlertWishes => 'Books you wished for arrive';

  @override
  String get percolateAlertReleases => 'Releases you are waiting for';

  @override
  String get percolateAlertRatings => 'Rating suggestions for your books';

  @override
  String get percolateAlertServer => 'Your server stops answering';

  @override
  String get percolateAlertsBlocked =>
      'Allow notifications for Steeped in your phone\'s settings first.';

  @override
  String get percolateAlertsUnavailable =>
      'This copy of Steeped can\'t receive notifications.';

  @override
  String get percolatePrivacy => 'Privacy and data';

  @override
  String get percolateYourName => 'Your name';

  @override
  String get percolateAllowRequests => 'Let people send me friend requests';

  @override
  String get percolateYourData => 'Your data';

  @override
  String get percolateExport => 'Export my data';

  @override
  String get percolateExportBody =>
      'Save a copy of everything the server keeps about you.';

  @override
  String get percolateExported => 'Your data was saved.';

  @override
  String get percolateErase => 'Erase listening history';

  @override
  String get percolateEraseBody =>
      'Removes your places, listening time and stats. Books, notes and reviews stay.';

  @override
  String get percolateEraseConfirm =>
      'Your places in every book and your listening stats are removed for good.';

  @override
  String get percolateEraseAction => 'Erase';

  @override
  String get percolateErased => 'Your history was erased.';

  @override
  String get percolateBeforeLeaving => 'Before you leave';

  @override
  String get percolateOfferBooks => 'Offer my books to the admin';

  @override
  String get percolateOfferBooksBody =>
      'Books the admin accepts stay on the server when you delete your account.';

  @override
  String percolateOfferedCount(int offered, int total) {
    return '$offered of $total offered. Any not accepted are deleted with your account.';
  }

  @override
  String get percolateCopied => 'Copied';

  @override
  String get percolateSecurity => 'Two-step sign-in';

  @override
  String get percolateRecoveryKeep =>
      'Save these codes somewhere safe. Each works once if you lose your authenticator, and they won\'t be shown again.';

  @override
  String get percolateCopyCodes => 'Copy codes';

  @override
  String get percolateSavedCodes => 'I\'ve saved them';

  @override
  String get percolateTwoFactorOff =>
      'Two-step sign-in is off. Turn it on to need a code from an authenticator app when you sign in. Admins and guardians need it.';

  @override
  String get percolateTwoFactorOn => 'Turn on two-step sign-in';

  @override
  String get percolateAuthenticatorSteps =>
      'Scan this code with your authenticator app, or copy the key into it, then enter the code it shows.';

  @override
  String get percolateCopyKey => 'Copy key';

  @override
  String get percolateTwoFactorIsOn => 'Two-step sign-in is on.';

  @override
  String get percolateNewCodes => 'Make new recovery codes';

  @override
  String get percolateTwoFactorOff2 => 'Turn off two-step sign-in';

  @override
  String get percolateTwoFactorOffBody =>
      'Signing in will only need an emailed code.';

  @override
  String get percolateUseRecovery => 'Use a recovery code';

  @override
  String get percolateRecoveryCode => 'Recovery code';

  @override
  String get percolateRecoveryUsed =>
      'Two-step sign-in was removed. Set it up again when you can.';

  @override
  String get percolateInvites => 'Invite people';

  @override
  String get percolateInviteAnyone => 'You can invite anyone.';

  @override
  String percolateInvitesLeft(int count) {
    return 'Invites you have left: $count';
  }

  @override
  String get percolateNoInvitesLeft =>
      'You have no invites left. Ask your admin for more.';

  @override
  String get percolateInviteLasts => 'Each code works once and lasts 7 days.';

  @override
  String get percolateMakeInvite => 'Make an invite';

  @override
  String get percolateInviteReady => 'Send them this';

  @override
  String percolateInviteMessage(String server, String code) {
    return 'Join me on Percolate. In Steeped, use the server $server and the invite code $code';
  }

  @override
  String get percolateCopy => 'Copy';

  @override
  String get percolateDone => 'Done';

  @override
  String get percolateInviteUsed => 'Used';

  @override
  String get percolateInviteCancelled => 'Cancelled';

  @override
  String get percolateInviteExpired => 'Expired';

  @override
  String percolateInviteOpen(String date) {
    return 'Waiting, works until $date';
  }

  @override
  String get percolateSharing => 'Sharing';

  @override
  String get percolateNoSharing =>
      'Your admin hasn\'t turned on sharing for you. You can still block people from a book.';

  @override
  String get percolateGroups => 'Groups';

  @override
  String percolatePeopleCount(int count) {
    return 'People: $count';
  }

  @override
  String get percolateNewGroup => 'New group';

  @override
  String get percolateName => 'Name';

  @override
  String get percolateCollections => 'Collections';

  @override
  String percolateBooksCount(int count) {
    return 'Books: $count';
  }

  @override
  String get percolateNewCollection => 'New collection';

  @override
  String get percolateRemoveGroup => 'Delete group';

  @override
  String get percolateRemoveGroupBody =>
      'Books shared with this group stop being shared with its members.';

  @override
  String get percolateSharedWith => 'Shared with';

  @override
  String get percolateBooksHeading => 'Books';

  @override
  String get percolateNoOwnBooks => 'You haven\'t uploaded any books.';

  @override
  String get percolateRemoveCollection => 'Delete collection';

  @override
  String get percolateRemoveCollectionBody =>
      'Your books stay. People lose the access this collection gave them.';

  @override
  String get percolateWhoCanSee => 'Who can see this';

  @override
  String get percolateAllowed => 'Allowed';

  @override
  String get percolateAsUsual => 'As usual';

  @override
  String get percolateReleases => 'New releases';

  @override
  String get percolateComingOut => 'Coming out';

  @override
  String get percolateNoReleases => 'Nothing announced for what you follow.';

  @override
  String get percolateDateUnknown => 'Date not announced';

  @override
  String get percolateFollowing => 'Following';

  @override
  String get percolateNotFollowing =>
      'Open a book to follow its author or series.';

  @override
  String get percolateNoneToFollow =>
      'This book has no author or series to follow.';

  @override
  String get percolateUnfollow => 'Unfollow';

  @override
  String get percolateMostWanted => 'Most wanted';

  @override
  String get percolateNothingWanted =>
      'Nobody has shared a wish list with everyone yet.';

  @override
  String get percolateAboutBook => 'About this book';

  @override
  String get percolateNoRatings => 'No ratings yet.';

  @override
  String get percolateMembers => 'Members';

  @override
  String get percolateNewReleases => 'New releases by this author';

  @override
  String percolateFollow(String name) {
    return 'Follow $name';
  }

  @override
  String get percolateShareProgress => 'Show my place to';

  @override
  String get percolateEditDetails => 'Edit details';

  @override
  String get percolateKindleAllowed => 'Others may send it to Kindle';

  @override
  String get percolateDeleteBook => 'Delete book';

  @override
  String get percolateDeleteBookBody =>
      'It\'s hidden now and removed for good after 30 days.';

  @override
  String get percolateDeletedBooks => 'Deleted books';

  @override
  String get percolateDeletedKept => 'Deleted books are kept for 30 days.';

  @override
  String get percolateNoDeleted => 'Nothing deleted.';

  @override
  String get percolateRestore => 'Restore';

  @override
  String percolateAge(int age) {
    return 'Ages $age and up';
  }

  @override
  String get percolateNoWarnings => 'No content warnings added.';

  @override
  String percolateSuggested(String what) {
    return 'A reader suggests: $what';
  }

  @override
  String get percolateSuggest => 'Suggest a warning or spice level';

  @override
  String get percolateSuggestionSent => 'Sent to the book\'s owner.';

  @override
  String get percolateScopeMe => 'Only me';

  @override
  String get percolateScopeFriends => 'Friends';

  @override
  String get percolateScopeEveryone => 'Everyone';

  @override
  String get percolateShare => 'Share';

  @override
  String get percolateCheckDetails =>
      'A title is needed, and the age must be from 0 to 18.';

  @override
  String get percolateTitleField => 'Title';

  @override
  String get percolateSubtitleField => 'Subtitle';

  @override
  String get percolateDescriptionField => 'Description';

  @override
  String get percolateLanguageField => 'Language';

  @override
  String get percolateAudienceField => 'Audience';

  @override
  String get percolateSpiceField => 'Spice';

  @override
  String get percolateAgeField => 'Youngest age (leave empty to work it out)';

  @override
  String get percolateTagsField => 'Tags, separated by commas';

  @override
  String get percolateWarnings => 'Content warnings';

  @override
  String get percolateNotSaid => 'Not said';

  @override
  String get percolateSpice0 => 'No spice';

  @override
  String get percolateSpice1 => 'Spice 1: kissing';

  @override
  String get percolateSpice2 => 'Spice 2: closed door';

  @override
  String get percolateSpice3 => 'Spice 3: some open door';

  @override
  String get percolateSpice4 => 'Spice 4: explicit';

  @override
  String get percolateSpice5 => 'Spice 5: very explicit';

  @override
  String get percolateAudienceChildren => 'Children';

  @override
  String get percolateAudienceMiddle => 'Middle grade';

  @override
  String get percolateAudienceYoung => 'Young adult';

  @override
  String get percolateAudienceNew => 'New adult';

  @override
  String get percolateAudienceAdult => 'Adult';

  @override
  String get percolateHome => 'Home';

  @override
  String get percolateDownloaded => 'Downloaded';

  @override
  String get percolateSeries => 'Series';

  @override
  String get percolateAuthors => 'Authors';

  @override
  String get percolateContinue => 'Also in progress';

  @override
  String get percolateNewForYou => 'New for you';

  @override
  String get percolateRecentlyAdded => 'Recently added';

  @override
  String get percolateFriendsReading => 'Friends are reading';

  @override
  String get percolateArrange => 'Edit Home';

  @override
  String get percolateMoveUp => 'Move up';

  @override
  String get percolateMoveDown => 'Move down';

  @override
  String get percolateShelves => 'Shelves';

  @override
  String get percolateDismiss => 'Got it';

  @override
  String get percolateReadShelf => 'Read';

  @override
  String get percolateShelvesHint =>
      'Shelves are your own playlists, or groups of books put together any way you like.';

  @override
  String get percolateShelfIcon => 'Choose an icon';

  @override
  String get percolateChangeIcon => 'Change icon';

  @override
  String percolateShelfIconName(String icon) {
    String _temp0 = intl.Intl.selectLogic(icon, {
      'bookmark': 'Bookmark',
      'favorite': 'Heart',
      'star': 'Star',
      'fire': 'Flame',
      'rocket': 'Rocket',
      'moon': 'Moon',
      'book': 'Book',
      'stories': 'Open book',
      'headphones': 'Headphones',
      'music': 'Music',
      'mic': 'Microphone',
      'radio': 'Radio',
      'other': 'Shelf',
    });
    return '$_temp0';
  }

  @override
  String get percolateReadShelfEmpty => 'Books you finish show up here.';

  @override
  String get percolateNewShelf => 'New shelf';

  @override
  String get percolateNothingShared => 'Nothing shared with you yet.';

  @override
  String get percolateUpload => 'Upload';

  @override
  String get percolateWrongType =>
      'Choose an M4B, M4A, MP3, FLAC, EPUB, PDF, CBZ or CBR file.';

  @override
  String get percolateUploadStopped =>
      'What was sent is kept. Try again to carry on.';

  @override
  String get percolateNoUpload =>
      'Your admin hasn\'t turned on uploading for you.';

  @override
  String percolateStorageUsed(String used) {
    return '$used used';
  }

  @override
  String percolateStorageOf(String used, String limit) {
    return '$used of $limit used';
  }

  @override
  String get percolateChooseFile => 'Choose a file';

  @override
  String get percolateTitleOptional => 'Title (from the file name if empty)';

  @override
  String get percolateUploading => 'Uploading';

  @override
  String get percolateCarryOnUpload => 'Carry on uploading';

  @override
  String get percolateUploadPrivate =>
      'A new book is visible only to you until you share it.';

  @override
  String get percolateGuardian => 'Children';

  @override
  String get percolateNoChildren =>
      'You don\'t look after any child accounts. Your admin creates them.';

  @override
  String get percolateGuardianNeedsFactor =>
      'Turn on two-step sign-in and sign in with it to change limits.';

  @override
  String get percolateOldestAge => 'Books up to age';

  @override
  String get percolateNoAgeLimit => 'No age limit';

  @override
  String get percolateMostSpice => 'Most spice allowed';

  @override
  String get percolateHideUnrated => 'Hide books with no rating';

  @override
  String get percolateBlockedContent => 'Never show books with';

  @override
  String get percolateSocialOpen => 'Social features fully on';

  @override
  String get percolateSocialOpenBody =>
      'When off, they only see the friends and circles you tick.';

  @override
  String get percolateApprovedBooks => 'Books you\'ve approved anyway';

  @override
  String get percolateApproveBook => 'Approve a book';

  @override
  String get percolateDevice => 'Their device';

  @override
  String get percolatePairCode => 'Make a sign-in code';

  @override
  String get percolatePairCodeBody =>
      'Type it on their device within 10 minutes.';

  @override
  String get percolateGuardianCode => 'Code from your guardian';

  @override
  String get percolateUseGuardianCode => 'Use a code from your guardian';

  @override
  String get percolateLent =>
      'Lent to you while you listen together. It can\'t be downloaded or sent on.';

  @override
  String get percolateOwner => 'Owner';

  @override
  String get percolateModerator => 'Moderator';

  @override
  String percolateRemoveMember(String name) {
    return 'Remove $name?';
  }

  @override
  String get percolateRemoveMemberBody =>
      'They leave the circle and can\'t see its posts.';

  @override
  String get percolateReports => 'Reports to handle';

  @override
  String get percolateNoReports => 'Nothing to handle.';

  @override
  String get percolateContentGone => 'You can\'t see what was reported.';

  @override
  String percolateReportedBecause(String reason) {
    return 'Reported: $reason';
  }

  @override
  String get percolateHandled => 'Mark handled';

  @override
  String get percolateShareProgressCircle => 'Share your progress?';

  @override
  String get percolateShareProgressCircleBody =>
      'Let this circle\'s members see how far you are in its books.';

  @override
  String get percolateTakeOut => 'Remove';

  @override
  String get highContrast => 'High contrast';

  @override
  String get percolateRemovePost => 'Remove post';

  @override
  String get percolateRemovePostBody =>
      'It is deleted for everyone in the circle.';

  @override
  String get percolateMakeModerator => 'Make moderator';

  @override
  String get percolateMakeMember => 'Make a member again';

  @override
  String get percolateRemoveContent => 'Remove what was reported';

  @override
  String get percolateRemoveContentBody =>
      'It is deleted for everyone and the report is closed.';

  @override
  String get percolateAuthorsField => 'Authors, one per line';

  @override
  String get percolateNarratorsField => 'Narrators, one per line';

  @override
  String get percolateSeriesField => 'Series name';

  @override
  String get percolateSeriesNumber => 'Number in the series';

  @override
  String get percolateEreaders => 'E-readers';

  @override
  String get percolateNoEreaders =>
      'This server has nothing for e-readers yet.';

  @override
  String get percolateKindleHeading => 'Kindle';

  @override
  String get percolateKindleAddress => 'Your Kindle\'s email address';

  @override
  String get percolateKindleAddressWrong => 'That should end in @kindle.com.';

  @override
  String percolateKindleApprove(String address) {
    return 'In your Amazon account, add $address to the approved senders.';
  }

  @override
  String get percolateKindleEmail => 'Send to my Kindle';

  @override
  String percolateKindleOnItsWay(String address) {
    return 'On its way. Amazon only accepts it if $address is an approved sender.';
  }

  @override
  String get percolateDeliverySent => 'Sent';

  @override
  String get percolateDeliveryQueued => 'Waiting to be sent';

  @override
  String percolateDeliveryFailed(String reason) {
    return 'Not sent: $reason';
  }

  @override
  String get percolateKoreader => 'KOReader';

  @override
  String get percolateAddReader => 'Add an e-reader';

  @override
  String get percolateReaderName => 'Name of the e-reader';

  @override
  String percolateReaderLogin(String server, String username, String password) {
    return 'In KOReader, set the sync server to $server, then choose Login (not Register).\n\nUsername: $username\nPassword: $password\n\nThis password is shown only now.';
  }

  @override
  String percolateRemoveReader(String name) {
    return 'Remove $name?';
  }

  @override
  String get percolateRemoveReaderBody =>
      'It stops syncing your reading place.';

  @override
  String get percolateConvert => 'Prepare this comic for reading';

  @override
  String get percolateConverted => 'Ready. Open the book again to read it.';

  @override
  String get percolateConverting =>
      'Converting the comic. Open the book again in a few minutes.';

  @override
  String get percolateLookUp => 'Look up details';

  @override
  String get percolateNothingFound => 'Nothing found.';

  @override
  String percolateNoticeJobFailed(String kind) {
    return 'A server job failed: $kind';
  }

  @override
  String get percolateNoticeTest => 'Test notice from your server.';

  @override
  String get percolateContact => 'Contact and complaints';

  @override
  String get percolateQrLabel => 'QR code for your authenticator app';

  @override
  String get percolateInviteSignedIn =>
      'You\'re already signed in, so the invite wasn\'t used.';

  @override
  String percolateInviteLink(String link, String server, String code) {
    return 'Join me on Percolate: $link\nIf that doesn\'t open, use the server $server and the invite code $code in Steeped.';
  }

  @override
  String get percolateSync => 'Switching between audio and ebook';

  @override
  String get dyslexiaFont => 'Dyslexia-friendly font';

  @override
  String get percolateUnreachable => 'Can\'t reach your library';

  @override
  String get percolateUnreachableBody =>
      'The server isn\'t answering. Books you downloaded still play.';

  @override
  String get percolateDidntLoad => 'This didn\'t load';

  @override
  String get percolateTryAgain => 'Try again';

  @override
  String get percolateResume => 'Resume';

  @override
  String percolateTimeLeft(String time) {
    return '$time left';
  }

  @override
  String percolateLeftInBook(String time) {
    return '$time left in book';
  }

  @override
  String percolateChapterOf(int now, int all) {
    return 'Chapter $now of $all';
  }

  @override
  String get percolateOfflineBook =>
      'You\'re offline. The rest of this page needs your server.';

  @override
  String get percolateDownloadedHeading => 'Downloaded';

  @override
  String percolateDownloadDone(String title) {
    return '$title is downloaded.';
  }

  @override
  String percolateDownloading(int percent) {
    return 'Downloading, $percent%';
  }

  @override
  String get percolateSharedWithYou => 'shared with you';

  @override
  String percolateReadingAt(String title, int percent) {
    return '$title, $percent%';
  }

  @override
  String get percolateSeeAll => 'See all';

  @override
  String get percolateNoBooksYet => 'No books yet';

  @override
  String get percolateNoBooksBody =>
      'Books shared with you, and your own uploads, show up here.';

  @override
  String get percolatePickFirst => 'Pick your first book';

  @override
  String get percolatePickFirstBody =>
      'Once you start one, it waits here for you.';

  @override
  String get percolateBrowse => 'Browse the library';

  @override
  String get percolateArrangeBody => 'The book you\'re in stays on top.';

  @override
  String get percolateAudio => 'Audio';

  @override
  String get percolateShow => 'Show';

  @override
  String get percolateHide => 'Hide';

  @override
  String get percolateFilter => 'Filter';

  @override
  String percolateFilterOn(int count) {
    return 'Filter ($count)';
  }

  @override
  String get percolateSort => 'Sort';

  @override
  String get percolateClear => 'Clear';

  @override
  String get percolateShowBooks => 'Show books';

  @override
  String get percolateInProgress => 'In progress';

  @override
  String get percolateNotStarted => 'Not started';

  @override
  String get percolateFinished => 'Finished';

  @override
  String percolateFinishedCount(int count) {
    return '$count finished';
  }

  @override
  String get percolateEbooks => 'Ebooks';

  @override
  String get percolateComics => 'Comics';

  @override
  String get percolateYoungAndUnder => 'Young adult and under';

  @override
  String get percolateSpiceAny => 'Spice: any';

  @override
  String percolateSpiceBetween(int low, int high) {
    return 'Spice $low to $high';
  }

  @override
  String get percolateSpiceUnrated => 'Include books with no spice rating';

  @override
  String get percolateLengthAny => 'Length: any';

  @override
  String percolateLengthOver(String hours) {
    return 'Length: $hours hours or more';
  }

  @override
  String percolateLengthBetween(String low, String high) {
    return 'Length: $low to $high hours';
  }

  @override
  String get percolateDateAdded => 'Date added';

  @override
  String get percolateLength => 'Length';

  @override
  String get percolateShowList => 'Show as a list';

  @override
  String get percolateShowCovers => 'Show as covers';

  @override
  String get percolateSearchHint => 'Title, author, series, narrator or tag';

  @override
  String get percolateCloseSearch => 'Close search';

  @override
  String percolateFindToWish(String words) {
    return 'Add “$words” to your wish list';
  }

  @override
  String get percolateNoMatches =>
      'Nothing matches. Remove a filter or try fewer words.';

  @override
  String get percolateNoCollections => 'No collections yet.';

  @override
  String get percolateOpenPlayer => 'Opens the player';

  @override
  String get percolateMore => 'More';

  @override
  String get percolateSpeed => 'Speed';

  @override
  String get percolateSleep => 'Sleep';

  @override
  String get percolateBookmark => 'Bookmark';

  @override
  String get percolateChat => 'Chat';

  @override
  String get percolateFull => 'Everyone\'s listening';

  @override
  String get percolateFullBody =>
      'Your server is at its limit. Try again soon, or download the book first.';

  @override
  String get percolateStopped => 'The sound stopped';

  @override
  String get percolateStoppedBody =>
      'The book didn\'t load. Check your connection and try again.';

  @override
  String get percolateHostEnded =>
      'The host ended the session. Your place is saved.';

  @override
  String get percolateWriteReview => 'Write a review';

  @override
  String get percolateChangeReview => 'Change your review';

  @override
  String get percolateRevealSpoiler => 'Show spoiler';

  @override
  String get percolateYou => 'You';

  @override
  String percolateAgeShort(int age) {
    return '$age+';
  }

  @override
  String percolateSpiceLevel(int level) {
    return 'Spice $level';
  }

  @override
  String get percolateWarningsShort => 'Warnings';

  @override
  String get percolateAbout => 'About';

  @override
  String get percolateNotes => 'Notes';

  @override
  String get percolateMine => 'Mine';

  @override
  String get percolateOthers => 'Others';

  @override
  String get percolateNoNotes => 'No highlights or notes yet.';

  @override
  String get percolateBothHidden => 'Both are hidden.';

  @override
  String percolateYours(String scope) {
    return 'Yours. $scope';
  }

  @override
  String percolateMoreIn(String series) {
    return 'More in $series';
  }

  @override
  String percolateBookNumber(String number) {
    return 'Book $number';
  }

  @override
  String percolateFromHere(String average, int count) {
    return '$average from $count here.';
  }

  @override
  String percolateFromSource(String source, String average, int count) {
    return '$source: $average from $count.';
  }

  @override
  String get percolateThisBook => 'This book';

  @override
  String get percolateOn => 'on';

  @override
  String get percolateOff => 'off';

  @override
  String get percolateAddToShelf => 'Add to a shelf';

  @override
  String get percolateShareMyProgress => 'Share my progress';

  @override
  String get percolateLending => 'Lending in listen together';

  @override
  String get percolateInviteAsk => 'Invite code';

  @override
  String get percolateUsernameAsk => 'Choose a username';

  @override
  String get percolateUsername => 'Username';

  @override
  String get percolateUsernameRule =>
      '3 to 30 letters, numbers or underscores. Friends use it to find you.';

  @override
  String get percolateUsernameTaken => 'Someone already has that username.';

  @override
  String get percolateHaveInvite => 'I have an invite code';

  @override
  String get percolateAddFriend => 'Add a friend';

  @override
  String get percolateRefuse => 'Decline';

  @override
  String get percolateReadWithSomeone => 'Read with someone';

  @override
  String get percolateReadWithSomeoneBody =>
      'Start a circle for a few people, or add a friend.';

  @override
  String get percolateNoFriendsBody =>
      'Friends can share books and see how far you\'ve each read.';

  @override
  String get percolateNoCircleBook => 'No book chosen yet';

  @override
  String get percolateOwnerPicks => 'The circle\'s owner chooses what to read.';

  @override
  String get percolatePick => 'Choose a book';

  @override
  String percolateEnds(String date) {
    return 'ends $date';
  }

  @override
  String percolateDates(String from, String to) {
    return '$from to $to';
  }

  @override
  String get percolateWishesBody => 'Yours, and what friends hope for';

  @override
  String get percolateWherePeopleAre => 'Where people are';

  @override
  String get percolateNotSharingHere =>
      'This circle can\'t see how far you are.';

  @override
  String percolateNoticeShare(String title, String circle) {
    return 'Share how far you are in $title with $circle';
  }

  @override
  String percolatePlaceTime(String percent, String at, String total) {
    return '$percent · $at of $total';
  }

  @override
  String percolatePlacePage(String percent, int page, int pages) {
    return '$percent · page $page of $pages';
  }

  @override
  String percolateRemoveCircleBook(String title) {
    return 'Remove $title';
  }

  @override
  String percolateTickAll(int count) {
    return 'Tick all $count';
  }

  @override
  String get percolateStopAtCheckpoints => 'Stop at circle checkpoints';

  @override
  String get percolateStopAtCheckpointsHint =>
      'Pauses listening, and tells you while reading';

  @override
  String get percolateCheckpointReachedTitle => 'You\'ve reached a checkpoint';

  @override
  String get percolateAllFriends => 'All friends';

  @override
  String get percolateAllFriendsHint => 'Including friends you add later';

  @override
  String get percolateNotShared => 'Hasn\'t shared their place';

  @override
  String get percolateDiscussion => 'Discussion';

  @override
  String get percolatePostAction => 'Post';

  @override
  String get percolateNextCheckpoint => 'Next checkpoint';

  @override
  String get percolateCheckpoints => 'Checkpoints';

  @override
  String get percolateNoCheckpoints => 'No checkpoints yet.';

  @override
  String percolateReached(int percent) {
    return 'At $percent%. You\'ve passed it.';
  }

  @override
  String percolateYouAreAt(int percent, int mine) {
    return 'At $percent%. You\'re at $mine%.';
  }

  @override
  String percolateAheadOfYou(int percent, int mine) {
    return 'About $percent% in. You\'re at $mine%.';
  }

  @override
  String get percolateShowAnyway => 'Show anyway';

  @override
  String get percolateDeleteCircleBody =>
      'Its posts and checkpoints are removed for everyone.';

  @override
  String get percolateViewProfile => 'View your profile';

  @override
  String get percolateDownloads => 'Downloads';

  @override
  String get percolateNoDownloads => 'Nothing is downloaded yet.';

  @override
  String percolateOnThisDevice(String size) {
    return '$size on this device';
  }

  @override
  String get percolateNoStreak => 'No streak yet';

  @override
  String percolateStreakNotToday(int days) {
    return '$days day streak, nothing yet today';
  }

  @override
  String get percolatePairCodeTitle => 'Sign-in code';

  @override
  String get percolateSyncTitle => 'Audio and ebook';

  @override
  String get percolateUnread => 'Unread';

  @override
  String get percolateNewWish => 'Add to your wish list';

  @override
  String get percolateReadingNow => 'Reading now';

  @override
  String get percolateInvitesMade => 'Invites you\'ve made';

  @override
  String get percolateChange => 'Change';

  @override
  String get percolateRemoveShelf => 'Delete this shelf?';

  @override
  String percolateRemoveShelfBody(String name) {
    return '$name goes away. Its books stay in your library.';
  }

  @override
  String percolateNoticesNew(int count) {
    return 'Notifications, $count new';
  }

  @override
  String get percolateWhereBody =>
      'Enter your server\'s address, or paste your invite link.';

  @override
  String get percolateSignInBody => 'No password. We\'ll email you a code.';

  @override
  String percolateCheckEmailBody(String email) {
    return 'We sent a code to $email.';
  }

  @override
  String get percolateOtherEmail => 'Use another email';

  @override
  String percolateMatches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count match',
      one: '1 match',
    );
    return '$_temp0';
  }

  @override
  String percolateBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books',
      one: '1 book',
    );
    return '$_temp0';
  }

  @override
  String percolateChapterCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters',
      one: '1 chapter',
    );
    return '$_temp0';
  }

  @override
  String percolateDayStreak(int days) {
    return '$days day streak';
  }

  @override
  String get accountInUse => 'In use';

  @override
  String get notAKnownServer =>
      'There\'s no Audiobookshelf or Percolate server at that address.';

  @override
  String get percolateAccounts => 'Servers and accounts';

  @override
  String removePercolateMessage(String server) {
    return 'This signs you out of $server on this device. Kept downloads are there again once you sign back in.';
  }

  @override
  String get percolateHistory => 'History';

  @override
  String get percolateNoHistory => 'Nothing listened to yet.';

  @override
  String percolatePublished(String year) {
    return 'Published $year';
  }

  @override
  String get percolateYearField => 'Year published';

  @override
  String percolateNewPosts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new posts',
      one: '1 new post',
    );
    return '$_temp0';
  }

  @override
  String percolateIsListening(String name, String title) {
    return '$name is listening to $title';
  }

  @override
  String get percolateShareListening => 'Share what I’m listening to';

  @override
  String get percolateShareListeningBody =>
      'Friends can see the book you’re playing and join you';

  @override
  String get percolateBookmarked => 'Bookmarked';

  @override
  String percolateBookmarkAt(String time) {
    return 'Bookmark at $time';
  }

  @override
  String get percolateNarrators => 'Narrators';

  @override
  String get percolateNarrator => 'Narrator';

  @override
  String get percolateChangeNarrator => 'Change narrator';

  @override
  String get percolateReportProblem => 'Report a problem';

  @override
  String get percolateProblemWhat => 'What is wrong with this book?';

  @override
  String get percolateTellAdmin => 'Tell the admin';

  @override
  String get percolateProblemSent => 'Sent to the server’s admin';

  @override
  String get percolateWithApple => 'Continue with Apple';

  @override
  String get percolateWithGoogle => 'Continue with Google';

  @override
  String get percolateNotMember =>
      'That account isn’t a member of this server. Sign in with your invited email, or ask the admin for an invite.';

  @override
  String get percolateSwitchServer => 'Switch server or account';

  @override
  String percolateSignOutTitle(String server) {
    return 'Sign out of $server?';
  }

  @override
  String get percolateSignOutBody =>
      'You\'ll need a new code to sign in again.';

  @override
  String percolateSignOutBooks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books are',
      one: 'One book is',
    );
    return '$_temp0 downloaded here. Kept downloads are there again once you sign back in.';
  }

  @override
  String get percolateSignOutKeep => 'Sign out, keep downloads';

  @override
  String get percolateSignOutDelete => 'Sign out and delete downloads';

  @override
  String get percolateSlower => 'Slower';

  @override
  String get percolateFaster => 'Faster';

  @override
  String percolateSleepLonger(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes more minutes',
      one: 'One more minute',
    );
    return '$_temp0';
  }

  @override
  String get percolateSleepOther => 'Another length…';

  @override
  String get percolateSleepMinutes => 'Minutes';

  @override
  String get percolateSleepWrong => 'Enter between 1 minute and 12 hours.';

  @override
  String get percolateUndo => 'Undo';

  @override
  String get percolateNotReached => 'Couldn\'t reach the server.';

  @override
  String get percolateNotAServer => 'That address isn\'t a Percolate server.';

  @override
  String get percolateNotDownloaded => 'Couldn\'t download the file.';

  @override
  String get percolateNotEveryChild => 'Couldn\'t read every child account.';

  @override
  String get percolateUploadUnfinished => 'The upload didn\'t finish.';

  @override
  String percolateDownloadedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books downloaded',
      one: 'One book downloaded',
    );
    return '$_temp0';
  }

  @override
  String get percolateToBeRead => 'To be Read';

  @override
  String get percolateToBeReadAdd => 'Add to To be Read';

  @override
  String get percolateToBeReadRemove => 'Take off To be Read';

  @override
  String get percolateToBeReadTop => 'Read next';

  @override
  String get percolateToBeReadAdded => 'On your To be Read list';

  @override
  String get percolateToBeReadRemoved => 'Off your To be Read list';

  @override
  String get percolateMarkFinished => 'Mark finished';

  @override
  String get percolateMarkUnfinished => 'Mark not finished';

  @override
  String get percolateMarkedFinished => 'Marked finished';

  @override
  String get percolateMarkedUnfinished => 'Marked not finished';

  @override
  String get percolateStartOver => 'Start over';

  @override
  String get percolateStartOverTitle => 'Start over?';

  @override
  String percolateStartOverBody(String title) {
    return 'Your place in $title goes back to the start.';
  }

  @override
  String get percolateStartedOver => 'Back at the start';

  @override
  String get percolateShelvesExplained =>
      'A shelf is a list of books you name yourself. Audiobookshelf calls these playlists and collections.';

  @override
  String get percolateCancelDownload => 'Cancel download';

  @override
  String percolateDownloadSize(String title, String size) {
    return '$title takes up $size.';
  }

  @override
  String percolateRemoveDownloadBody(String title) {
    return '$title stays in your library. To listen offline again you\'d have to download it again.';
  }

  @override
  String get percolateLastPlayed => 'Last opened';

  @override
  String get percolateSortAgain => 'Tap again to turn it round';

  @override
  String get percolateReversed => 'Reversed';

  @override
  String percolateToBeReadCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books added to To be Read',
      one: 'One book added to To be Read',
    );
    return '$_temp0';
  }

  @override
  String get percolateAddSeriesRest => 'Add the rest to To be Read';

  @override
  String get percolateDownloadAll => 'Download all';

  @override
  String get percolateAllDownloaded => 'They\'re all downloaded already.';

  @override
  String percolateDownloadCount(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books',
      one: 'One book',
    );
    return '$_temp0, $size in all.';
  }

  @override
  String get percolateDownloadStarted => 'Downloading';

  @override
  String percolateContinueWith(String title) {
    return 'Continue with $title';
  }

  @override
  String percolateStartWith(String title) {
    return 'Start with $title';
  }

  @override
  String get percolateWithOthers => 'With others';

  @override
  String percolateDownloadOf(String size) {
    return 'Download ($size)';
  }

  @override
  String get percolateCodeResent =>
      'A new code is on its way. The old one no longer works.';

  @override
  String get percolateCodeAgain => 'Send the code again';

  @override
  String percolateCodeAgainIn(int seconds) {
    return 'Send the code again in $seconds s';
  }

  @override
  String percolateFinishedTitle(String title) {
    return 'You finished $title';
  }

  @override
  String percolateNextInSeries(String series) {
    return 'Next in $series';
  }

  @override
  String get percolateNextToBeRead => 'Next on your To be Read list';

  @override
  String get percolateRateIt => 'Rate it';

  @override
  String get percolateReviewSaved => 'Your review is saved.';

  @override
  String get percolateDeleteReview => 'Delete your review';

  @override
  String get percolateDeleteReviewBody =>
      'Your stars and your words go away for everyone.';

  @override
  String get percolateNoStars => 'Choose your stars';

  @override
  String get percolateStarsLabel => 'Stars';

  @override
  String get percolateHalfStars => 'Tap a star again for half a star less.';

  @override
  String get percolateDeviceSettings => 'Playing and reading';

  @override
  String percolateRemoveFriend(String name) {
    return 'Remove $name?';
  }

  @override
  String get percolateRemoveFriendBody =>
      'What you share with each other stops. Either of you can ask again.';

  @override
  String get percolateWantThis => 'I want this too';

  @override
  String percolateGotIt(String title) {
    return '$title is in your library.';
  }

  @override
  String percolateRemoved(String title) {
    return '$title is gone.';
  }

  @override
  String percolateOnWishList(String title) {
    return '$title is on your wish list.';
  }

  @override
  String get percolateChangeWish => 'Change your wish';

  @override
  String get percolateFinishBy => 'Finish by';

  @override
  String get percolateNoEndDate => 'No end date';

  @override
  String get percolateRemoveOwnPostBody =>
      'Nobody in the circle sees it any more.';

  @override
  String get percolateClosePlayer => 'Close the player';

  @override
  String get percolateBookmarkRemoved => 'Bookmark removed';

  @override
  String get percolateBookmarkNote => 'Note';

  @override
  String get percolateAddFiles => 'Add more files';

  @override
  String get percolateCancelUpload => 'Stop';

  @override
  String get percolateFilesOneBook =>
      'Every file here becomes part of one book, played in the order of their names.';

  @override
  String percolateUploadPart(int n, int count) {
    return 'File $n of $count';
  }

  @override
  String get percolateUploadPaused =>
      'Stopped. What has arrived is kept, so you can carry on.';

  @override
  String get percolateChooseFailed => 'Those files couldn\'t be opened.';

  @override
  String get percolateNextUp => 'Next up';

  @override
  String get percolateHowAbout => 'How about this one?';

  @override
  String get percolateAnotherOne => 'Another one';

  @override
  String get percolatePickForMe => 'Pick one for me';

  @override
  String get percolateToBeReadEmpty => 'Nothing lined up yet';

  @override
  String get percolateToBeReadEmptyBody =>
      'Put the books you want to read next here. They leave the list when you finish them.';

  @override
  String get percolateShelfEmpty => 'This shelf is empty';

  @override
  String get percolateAddFromLibrary => 'Add from your library';

  @override
  String get percolateAddBooks => 'Add books';

  @override
  String percolateAddCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count books',
      one: 'Add 1 book',
    );
    return '$_temp0';
  }

  @override
  String percolateToListenTo(String time) {
    return '$time to listen to';
  }

  @override
  String get percolateMoveToTop => 'Move to the top';

  @override
  String get percolateRename => 'Rename';

  @override
  String get playNext => 'Play next';

  @override
  String get upNext => 'Up next';

  @override
  String playsNext(String title) {
    return '$title plays next';
  }

  @override
  String get startedOver => 'Back at the start';

  @override
  String signOutUnsent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Your place in $count books hasn’t',
      one: 'Your place in one book hasn’t',
    );
    return '$_temp0 reached the server yet and would be lost.';
  }

  @override
  String get finishedAndOffList => 'Finished, and off your To be Read list';

  @override
  String get putBack => 'Put back';

  @override
  String get toBeReadHow =>
      'Use the To be Read button on a book’s page, or hold a book’s cover.';

  @override
  String nextOnList(String title) {
    return 'Next on your To be Read list: $title';
  }

  @override
  String get nothingToAdd =>
      'Everything left in this series is already on the list.';

  @override
  String get inviteLinkHere =>
      'Audiobookshelf or Percolate. Invite links work too.';

  @override
  String get percolateOrEmail => 'or use your email';

  @override
  String get percolateManageBook => 'Manage this book';

  @override
  String get percolateYourReading => 'Your reading';

  @override
  String get percolateShareLater =>
      'Saved. It couldn\'t be shared just now: share it from the book\'s Notes tab.';

  @override
  String get percolateAlertsAsk => 'What should we tell you about?';

  @override
  String get percolateAlertsAskBody => 'All off until you choose.';

  @override
  String get percolateAlertsSkip => 'Continue without';

  @override
  String get percolateAlertsOn => 'Turn these on';

  @override
  String get percolateMoreReactions => 'More reactions';

  @override
  String get percolatePairScan =>
      'Scan this with the camera on their phone, with Steeped installed. Or type the code there.';

  @override
  String get percolatePairQr => 'Pairing code as a QR';

  @override
  String get percolatePairConfirm => 'Set up a child\'s account?';

  @override
  String percolatePairConfirmBody(String server) {
    return 'This phone will be signed in to $server as a child, with a guardian\'s code. Only carry on if a guardian is showing you this.';
  }

  @override
  String get percolatePairSetUp => 'Set up this phone';

  @override
  String get percolateSearchSettings => 'Search settings';

  @override
  String get percolateDaysListened => 'Days you listened or read';

  @override
  String get percolateLongestStreak => 'Longest streak';

  @override
  String get percolateBusiestMonth => 'Busiest month';

  @override
  String get percolateMostHeard => 'Most listened to';

  @override
  String get percolateServerOld =>
      'Your server needs an update before this app can use it. Ask whoever runs it to update. Books you downloaded still play.';

  @override
  String get percolateSignedOut =>
      'You were signed out. Please sign in again; your downloads are still here.';

  @override
  String get percolateUploadFull =>
      'Not enough space for this upload. Remove one of your books, or ask your admin for more room.';

  @override
  String get percolateProfile => 'Profile';

  @override
  String percolateMemberSince(String username, String when) {
    return '@$username · Member since $when';
  }

  @override
  String get percolateFinishedAll => 'Books finished all time';

  @override
  String get percolateEditProfile => 'Edit profile';

  @override
  String get percolateWhoSees => 'Who can see what';

  @override
  String get percolateOwnProfileNote =>
      'You see everything here. Others see only what you share.';

  @override
  String get percolateAboutYou => 'About you';

  @override
  String get percolatePicture => 'Picture';

  @override
  String get percolateYourInitial => 'Your initial';

  @override
  String get percolateColor => 'Color';

  @override
  String percolateColorNumber(int number) {
    return 'Color $number';
  }

  @override
  String get percolateOnProfile => 'Show on your profile';

  @override
  String get percolateHideNote =>
      'Hiding a section only tidies your page. Who can see the things in it is set under Who can see what.';

  @override
  String get percolateSeesStats => 'Reading stats on your profile';

  @override
  String get percolateSeesReviews => 'New reviews';

  @override
  String get percolateSeesShelves => 'New shelves';

  @override
  String get percolateSeesWishes => 'New wishes';

  @override
  String get percolateShareAllTitle => 'Change the ones you have too?';

  @override
  String percolateShareAllBody(String who) {
    return 'Everything you already have here would be seen by: $who. Cancel changes only new ones.';
  }

  @override
  String get percolateShareAll => 'Change them all';

  @override
  String get percolateStatTime => 'Time spent reading';

  @override
  String get percolateStatPages => 'Pages read';

  @override
  String get percolateStatFinished => 'Books finished';

  @override
  String get percolateStatBestStreak => 'Longest streak';

  @override
  String get percolateStatDays => 'Days read';

  @override
  String get percolateStatPerDay => 'A day, on average';

  @override
  String get percolateStatAuthors => 'Authors read';

  @override
  String get percolateStatLongest => 'Longest book, pages';

  @override
  String percolateLastDays(int days) {
    return 'Last $days days';
  }

  @override
  String get percolateAllTime => 'All time';

  @override
  String get percolateThisYear => 'This year';

  @override
  String get percolateStatRange => 'Count over';

  @override
  String get percolateChooseStats => 'Choose stats to show';

  @override
  String get percolatePickThree => 'Pick up to three';

  @override
  String percolateAboutPages(int count) {
    return 'about $count pages';
  }

  @override
  String percolatePageCount(int count) {
    return '$count pages';
  }

  @override
  String get percolatePagesField => 'Pages';

  @override
  String get percolatePagesThisYear => 'Pages read this year';

  @override
  String get percolatePagesAllTime => 'Pages read all time';

  @override
  String get percolatePaper => 'Paper';

  @override
  String get percolatePaperBook => 'Paper book';

  @override
  String get percolateAddPaper => 'Add a paper book';

  @override
  String get percolateAddPaperCopy => 'I have it on paper';

  @override
  String get percolatePaperSearch => 'Title, author or ISBN';

  @override
  String get percolatePaperSearchHint =>
      'Type a title and author, or the number by the barcode.';

  @override
  String get percolateInYourLibrary => 'In your library';

  @override
  String get percolateCirclesRead => 'Your circles are reading';

  @override
  String get percolateOpenLibrary => 'Open Library';

  @override
  String get percolateSearchOpenLibrary => 'Search Open Library';

  @override
  String get percolateLookupLimited =>
      'Looking books up online is off for this account. You can still type it in.';

  @override
  String get percolateNotListed => 'Not here? Add it to your wish list';

  @override
  String get percolateTypeItIn => 'Type it in myself';

  @override
  String get percolateHaveOnPaper => 'You have it on paper';

  @override
  String percolateYouHaveThe(String format) {
    return 'You have the $format';
  }

  @override
  String get percolateSameStory => 'Is this the same story?';

  @override
  String percolateSameStoryYes(String title) {
    return 'Yes, same as $title';
  }

  @override
  String get percolateSameStoryNo => 'No, a different book';

  @override
  String get percolateLastPage => 'Last page of the story';

  @override
  String get percolateLastPageHint =>
      'Leave out notes and previews at the back';

  @override
  String get percolatePageNow => 'Page you\'re on, if you\'ve started';

  @override
  String get percolateSharePlace => 'Show how far you are';

  @override
  String get percolateSharePlaceSame =>
      'To the people who see it in this title already';

  @override
  String percolateSharePlaceCircle(String circle) {
    return 'To $circle';
  }

  @override
  String percolatePaperAdded(String title) {
    return '$title added';
  }

  @override
  String get percolateLogPages => 'Log pages';

  @override
  String get percolateByPage => 'Page';

  @override
  String get percolateByPercent => 'Percent';

  @override
  String get percolateByToday => 'Today';

  @override
  String get percolatePageReached => 'Page you\'ve reached';

  @override
  String get percolatePercentReached => 'Percent you\'ve read';

  @override
  String get percolatePagesToday => 'Pages read today';

  @override
  String get percolateMinutesSpent => 'Minutes spent, if you like';

  @override
  String percolateLastTimePage(int page, int pages, String when) {
    return 'Last time: page $page of $pages, $when';
  }

  @override
  String percolateLastTimePercent(String percent, String when) {
    return 'Last time: $percent, $when';
  }

  @override
  String percolatePageOf(int page, int pages) {
    return 'Page $page of $pages';
  }

  @override
  String percolateNextMark(String label, String percent) {
    return 'Next checkpoint: $label, $percent';
  }

  @override
  String percolateNextMarkPage(String label, int page) {
    return 'Next checkpoint: $label, about page $page';
  }

  @override
  String get percolateIFinished => 'I finished it';

  @override
  String percolatePlaceSaved(String percent) {
    return 'Saved. You\'re at $percent.';
  }

  @override
  String get percolatePagesInCopy => 'Pages in my copy';

  @override
  String get percolateJoinTitle => 'Same story as another book';

  @override
  String get percolateLinkBook => 'Link to a book in your library';

  @override
  String get percolateLinkBookHint =>
      'So people listening to it or reading it on screen are on the same book';

  @override
  String get percolateLinkBookChosen =>
      'Your paper copy will be the same book as this';

  @override
  String get percolateMainCopy => 'Choose the main copy';

  @override
  String get percolateSplitTitle => 'Not the same story';

  @override
  String get percolateSplitTitleBody =>
      'This copy becomes a title of its own, apart from the others.';

  @override
  String get percolateSplit => 'Separate';

  @override
  String get percolateReadThisFar => 'I\'ve read this far';

  @override
  String get percolateScanIsbn => 'Scan the barcode';

  @override
  String get percolateScanHint =>
      'Point the camera at the barcode on the back of the book';

  @override
  String get percolateScanCancel => 'Cancel';

  @override
  String get percolateScanDenied =>
      'To scan, allow the camera for this app in your phone\'s Settings.';

  @override
  String percolateOnPaper(String place) {
    return '$place, on paper';
  }

  @override
  String percolateAboutPageYours(int page) {
    return 'About page $page in your copy';
  }

  @override
  String get percolateFindBooks => 'Find books';

  @override
  String get percolateEverything => 'Everything';

  @override
  String get percolateAnyForm => 'Any format';

  @override
  String get percolatePaperback => 'Paperback';

  @override
  String get percolateHardcover => 'Hardcover';

  @override
  String get percolateWhichForm => 'Which would you like?';

  @override
  String get percolateWhichFormHint => 'Pick none, and any will do.';

  @override
  String get percolateAddToWishes => 'Add to wish list';

  @override
  String get percolateOnYourWishes => 'On your wish list';

  @override
  String get percolateTakeOffWishes => 'Take off wish list';

  @override
  String get percolateOpenMine => 'Open it';

  @override
  String percolateDidntAnswer(String names) {
    return '$names didn\'t answer, so some may be missing.';
  }

  @override
  String get percolateEditions => 'Editions';

  @override
  String get percolateEditionsHint => 'Pick one if it matters which.';

  @override
  String get percolateFromOthers => 'From others';

  @override
  String get percolateWishGotten => 'You have these';

  @override
  String get percolateGetOnAppleBooks => 'Get it on Apple Books';
}
