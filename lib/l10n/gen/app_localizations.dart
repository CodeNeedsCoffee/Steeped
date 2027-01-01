import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// The application name.
  ///
  /// In en, this message translates to:
  /// **'Steeped'**
  String get appName;

  /// No description provided for @connectToServer.
  ///
  /// In en, this message translates to:
  /// **'Connect to Server'**
  String get connectToServer;

  /// No description provided for @serverAddress.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get serverAddress;

  /// No description provided for @audiobookshelfExampleCom.
  ///
  /// In en, this message translates to:
  /// **'books.example.com'**
  String get audiobookshelfExampleCom;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @logIn.
  ///
  /// In en, this message translates to:
  /// **'Log In'**
  String get logIn;

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @deleteAllDownloadsTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete all downloads?'**
  String get deleteAllDownloadsTitle;

  /// No description provided for @thisRemovesEveryDownloadedBook.
  ///
  /// In en, this message translates to:
  /// **'This removes every downloaded book and episode from this device. They remain on the server and can be downloaded again.'**
  String get thisRemovesEveryDownloadedBook;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @deleteAll.
  ///
  /// In en, this message translates to:
  /// **'Delete All'**
  String get deleteAll;

  /// No description provided for @downloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get downloads;

  /// No description provided for @deleteAllDownloadsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete all downloads'**
  String get deleteAllDownloadsTooltip;

  /// No description provided for @failedToLoad.
  ///
  /// In en, this message translates to:
  /// **'Failed to load: {error}'**
  String failedToLoad(Object error);

  /// No description provided for @noDownloadsYet.
  ///
  /// In en, this message translates to:
  /// **'No downloads yet.'**
  String get noDownloadsYet;

  /// No description provided for @deleteDownload.
  ///
  /// In en, this message translates to:
  /// **'Delete download'**
  String get deleteDownload;

  /// No description provided for @storageIsRunningLowDelete.
  ///
  /// In en, this message translates to:
  /// **'Storage is running low. Delete a download to free up space.'**
  String get storageIsRunningLowDelete;

  /// No description provided for @tableOfContents.
  ///
  /// In en, this message translates to:
  /// **'Table of Contents'**
  String get tableOfContents;

  /// No description provided for @readingSettingsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Reading settings'**
  String get readingSettingsTooltip;

  /// No description provided for @downloadingBook.
  ///
  /// In en, this message translates to:
  /// **'Downloading book…'**
  String get downloadingBook;

  /// No description provided for @readingSettings.
  ///
  /// In en, this message translates to:
  /// **'Reading Settings'**
  String get readingSettings;

  /// No description provided for @font.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get font;

  /// No description provided for @sans.
  ///
  /// In en, this message translates to:
  /// **'Sans'**
  String get sans;

  /// No description provided for @serif.
  ///
  /// In en, this message translates to:
  /// **'Serif'**
  String get serif;

  /// No description provided for @bold.
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get bold;

  /// No description provided for @fontSize.
  ///
  /// In en, this message translates to:
  /// **'Font size'**
  String get fontSize;

  /// No description provided for @lineSpacing.
  ///
  /// In en, this message translates to:
  /// **'Line spacing'**
  String get lineSpacing;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @black.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get black;

  /// No description provided for @downloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get downloading;

  /// No description provided for @noLibrariesOnThisServer.
  ///
  /// In en, this message translates to:
  /// **'No libraries on this server.'**
  String get noLibrariesOnThisServer;

  /// No description provided for @failedToLoadLibraries.
  ///
  /// In en, this message translates to:
  /// **'Failed to load libraries: {error}'**
  String failedToLoadLibraries(Object error);

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @viewDownloads.
  ///
  /// In en, this message translates to:
  /// **'View Downloads'**
  String get viewDownloads;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @latestEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Latest Episodes'**
  String get latestEpisodes;

  /// No description provided for @failedToLoadHomeShelves.
  ///
  /// In en, this message translates to:
  /// **'Failed to load home shelves: {error}'**
  String failedToLoadHomeShelves(Object error);

  /// No description provided for @nothingToShowYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing to show yet.'**
  String get nothingToShowYet;

  /// No description provided for @failedToLoadSeries.
  ///
  /// In en, this message translates to:
  /// **'Failed to load series: {error}'**
  String failedToLoadSeries(Object error);

  /// No description provided for @noSeriesInThisLibrary.
  ///
  /// In en, this message translates to:
  /// **'No series in this library.'**
  String get noSeriesInThisLibrary;

  /// No description provided for @bookCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 book} other{{count} books}}'**
  String bookCount(num count);

  /// No description provided for @canTReachTheServer.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server. Showing downloaded content.'**
  String get canTReachTheServer;

  /// No description provided for @continueListening.
  ///
  /// In en, this message translates to:
  /// **'Continue Listening'**
  String get continueListening;

  /// No description provided for @noDownloadedContentYet.
  ///
  /// In en, this message translates to:
  /// **'No downloaded content yet.'**
  String get noDownloadedContentYet;

  /// No description provided for @browsingNeedsAConnection.
  ///
  /// In en, this message translates to:
  /// **'{label} browsing needs a connection.'**
  String browsingNeedsAConnection(Object label);

  /// No description provided for @moreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get moreActions;

  /// No description provided for @discardProgressButton.
  ///
  /// In en, this message translates to:
  /// **'Discard progress'**
  String get discardProgressButton;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @read.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get read;

  /// No description provided for @readAgain.
  ///
  /// In en, this message translates to:
  /// **'Read again'**
  String get readAgain;

  /// No description provided for @narratedBy.
  ///
  /// In en, this message translates to:
  /// **'Narrated by {join}'**
  String narratedBy(Object join);

  /// No description provided for @isnTSupportedYetNo.
  ///
  /// In en, this message translates to:
  /// **'.{format} isn\'t supported yet — no pure-Dart RAR decoder exists for CBR.'**
  String isnTSupportedYetNo(Object format);

  /// No description provided for @downloadSeries.
  ///
  /// In en, this message translates to:
  /// **'Download series: {name}'**
  String downloadSeries(Object name);

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @downloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get downloaded;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @couldNotLoadPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Could not load playlists: {e}'**
  String couldNotLoadPlaylists(Object e);

  /// No description provided for @addToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get addToPlaylist;

  /// No description provided for @newPlaylistEllipsis.
  ///
  /// In en, this message translates to:
  /// **'New playlist…'**
  String get newPlaylistEllipsis;

  /// No description provided for @addedTo.
  ///
  /// In en, this message translates to:
  /// **'Added to \"{name}\"'**
  String addedTo(Object name);

  /// No description provided for @couldNotCreatePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Could not create playlist: {e}'**
  String couldNotCreatePlaylist(Object e);

  /// No description provided for @itemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String itemCount(num count);

  /// No description provided for @playlistUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Playlist update failed: {e}'**
  String playlistUpdateFailed(Object e);

  /// No description provided for @couldNotLoadCollections.
  ///
  /// In en, this message translates to:
  /// **'Could not load collections: {e}'**
  String couldNotLoadCollections(Object e);

  /// No description provided for @addToCollection.
  ///
  /// In en, this message translates to:
  /// **'Add to collection'**
  String get addToCollection;

  /// No description provided for @newCollectionEllipsis.
  ///
  /// In en, this message translates to:
  /// **'New collection…'**
  String get newCollectionEllipsis;

  /// No description provided for @couldNotCreateCollection.
  ///
  /// In en, this message translates to:
  /// **'Could not create collection: {e}'**
  String couldNotCreateCollection(Object e);

  /// No description provided for @books.
  ///
  /// In en, this message translates to:
  /// **'{count} books'**
  String books(Object count);

  /// No description provided for @collectionUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Collection update failed: {e}'**
  String collectionUpdateFailed(Object e);

  /// No description provided for @goToAuthor.
  ///
  /// In en, this message translates to:
  /// **'Go to author'**
  String get goToAuthor;

  /// No description provided for @goToSeries.
  ///
  /// In en, this message translates to:
  /// **'Go to series'**
  String get goToSeries;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @downloadStarted.
  ///
  /// In en, this message translates to:
  /// **'Download started'**
  String get downloadStarted;

  /// No description provided for @downloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed: {e}'**
  String downloadFailed(Object e);

  /// No description provided for @markFinished.
  ///
  /// In en, this message translates to:
  /// **'Mark finished'**
  String get markFinished;

  /// No description provided for @couldNotUpdate.
  ///
  /// In en, this message translates to:
  /// **'Could not update: {e}'**
  String couldNotUpdate(Object e);

  /// No description provided for @notAvailableForThisItem.
  ///
  /// In en, this message translates to:
  /// **'Not available for this item'**
  String get notAvailableForThisItem;

  /// No description provided for @couldNotOpen.
  ///
  /// In en, this message translates to:
  /// **'Could not open: {e}'**
  String couldNotOpen(Object e);

  /// No description provided for @failedToLoadAuthors.
  ///
  /// In en, this message translates to:
  /// **'Failed to load authors: {e}'**
  String failedToLoadAuthors(Object e);

  /// No description provided for @noAuthorsInThisLibrary.
  ///
  /// In en, this message translates to:
  /// **'No authors in this library.'**
  String get noAuthorsInThisLibrary;

  /// No description provided for @failedToLoadCollections.
  ///
  /// In en, this message translates to:
  /// **'Failed to load collections: {e}'**
  String failedToLoadCollections(Object e);

  /// No description provided for @newCollection.
  ///
  /// In en, this message translates to:
  /// **'New collection'**
  String get newCollection;

  /// No description provided for @noCollectionsYet.
  ///
  /// In en, this message translates to:
  /// **'No collections yet.'**
  String get noCollectionsYet;

  /// No description provided for @bookCountDuration.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 book} other{{count} books}} · {duration}'**
  String bookCountDuration(num count, String duration);

  /// No description provided for @failedToLoadPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Failed to load playlists: {e}'**
  String failedToLoadPlaylists(Object e);

  /// No description provided for @newPlaylist.
  ///
  /// In en, this message translates to:
  /// **'New playlist'**
  String get newPlaylist;

  /// No description provided for @noPlaylistsYet.
  ///
  /// In en, this message translates to:
  /// **'No playlists yet.'**
  String get noPlaylistsYet;

  /// No description provided for @itemCountDuration.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}} · {duration}'**
  String itemCountDuration(num count, String duration);

  /// No description provided for @failedToLoadAuthor.
  ///
  /// In en, this message translates to:
  /// **'Failed to load author: {e}'**
  String failedToLoadAuthor(Object e);

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @failedToLoadCollection.
  ///
  /// In en, this message translates to:
  /// **'Failed to load collection: {e}'**
  String failedToLoadCollection(Object e);

  /// No description provided for @playAll.
  ///
  /// In en, this message translates to:
  /// **'Play all'**
  String get playAll;

  /// No description provided for @downloadAll.
  ///
  /// In en, this message translates to:
  /// **'Download all'**
  String get downloadAll;

  /// No description provided for @queuedDownloads.
  ///
  /// In en, this message translates to:
  /// **'Queued {n} downloads'**
  String queuedDownloads(Object n);

  /// No description provided for @thisCollectionIsEmpty.
  ///
  /// In en, this message translates to:
  /// **'This collection is empty.'**
  String get thisCollectionIsEmpty;

  /// No description provided for @removeFromCollection.
  ///
  /// In en, this message translates to:
  /// **'Remove from collection'**
  String get removeFromCollection;

  /// No description provided for @couldNotReorder.
  ///
  /// In en, this message translates to:
  /// **'Could not reorder: {e}'**
  String couldNotReorder(Object e);

  /// No description provided for @failedToLoadPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Failed to load playlist: {e}'**
  String failedToLoadPlaylist(Object e);

  /// No description provided for @thisPlaylistIsEmpty.
  ///
  /// In en, this message translates to:
  /// **'This playlist is empty.'**
  String get thisPlaylistIsEmpty;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @libraryLabel.
  ///
  /// In en, this message translates to:
  /// **'Library ({total})'**
  String libraryLabel(Object total);

  /// No description provided for @sort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sort;

  /// No description provided for @filter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// No description provided for @clearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get clearAll;

  /// No description provided for @couldNotLoadFilters.
  ///
  /// In en, this message translates to:
  /// **'Could not load filters: {e}'**
  String couldNotLoadFilters(Object e);

  /// No description provided for @filterBy.
  ///
  /// In en, this message translates to:
  /// **'Filter by'**
  String get filterBy;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @nothingToFilterOn.
  ///
  /// In en, this message translates to:
  /// **'Nothing to filter on.'**
  String get nothingToFilterOn;

  /// No description provided for @searchBooksSeriesAuthors.
  ///
  /// In en, this message translates to:
  /// **'Search books, series, authors…'**
  String get searchBooksSeriesAuthors;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No results.'**
  String get noResults;

  /// No description provided for @searchInBook.
  ///
  /// In en, this message translates to:
  /// **'Search in book'**
  String get searchInBook;

  /// No description provided for @searchInBookHint.
  ///
  /// In en, this message translates to:
  /// **'Type at least 2 letters'**
  String get searchInBookHint;

  /// No description provided for @timeLeftInBook.
  ///
  /// In en, this message translates to:
  /// **'{duration} left'**
  String timeLeftInBook(String duration);

  /// No description provided for @searchFailed.
  ///
  /// In en, this message translates to:
  /// **'Search failed: {error}'**
  String searchFailed(Object error);

  /// No description provided for @searchThisLibrary.
  ///
  /// In en, this message translates to:
  /// **'Search this library.'**
  String get searchThisLibrary;

  /// No description provided for @recentSearches.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get recentSearches;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @seriesUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Series unavailable.'**
  String get seriesUnavailable;

  /// No description provided for @localMedia.
  ///
  /// In en, this message translates to:
  /// **'Local Media'**
  String get localMedia;

  /// No description provided for @importAFile.
  ///
  /// In en, this message translates to:
  /// **'Import a file'**
  String get importAFile;

  /// No description provided for @imported.
  ///
  /// In en, this message translates to:
  /// **'Imported \"{title}\"'**
  String imported(Object title);

  /// No description provided for @noLocalMediaYetTap.
  ///
  /// In en, this message translates to:
  /// **'No local media yet. Tap + to import an audio file from this device — these never touch the server.'**
  String get noLocalMediaYetTap;

  /// No description provided for @discardProgressTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard progress?'**
  String get discardProgressTitle;

  /// No description provided for @allListeningProgressForWill.
  ///
  /// In en, this message translates to:
  /// **'All listening progress for \"{title}\" will be removed. The book itself is not affected.'**
  String allListeningProgressForWill(Object title);

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @progressDiscarded.
  ///
  /// In en, this message translates to:
  /// **'Progress discarded'**
  String get progressDiscarded;

  /// No description provided for @couldNotDiscardProgress.
  ///
  /// In en, this message translates to:
  /// **'Could not discard progress: {e}'**
  String couldNotDiscardProgress(Object e);

  /// No description provided for @expand.
  ///
  /// In en, this message translates to:
  /// **'Expand'**
  String get expand;

  /// No description provided for @rewindSeconds.
  ///
  /// In en, this message translates to:
  /// **'Rewind {jumpBackSeconds} seconds'**
  String rewindSeconds(Object jumpBackSeconds);

  /// No description provided for @forwardSeconds.
  ///
  /// In en, this message translates to:
  /// **'Forward {jumpForwardSeconds} seconds'**
  String forwardSeconds(Object jumpForwardSeconds);

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @stopPlayback.
  ///
  /// In en, this message translates to:
  /// **'Stop and close player'**
  String get stopPlayback;

  /// No description provided for @queue.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get queue;

  /// No description provided for @timeDisplayTooltip.
  ///
  /// In en, this message translates to:
  /// **'Time display'**
  String get timeDisplayTooltip;

  /// No description provided for @sleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Sleep Timer'**
  String get sleepTimer;

  /// No description provided for @timeDisplayMenu.
  ///
  /// In en, this message translates to:
  /// **'Time Display'**
  String get timeDisplayMenu;

  /// No description provided for @markAsFinished.
  ///
  /// In en, this message translates to:
  /// **'Mark as Finished'**
  String get markAsFinished;

  /// No description provided for @discardProgressMenu.
  ///
  /// In en, this message translates to:
  /// **'Discard Progress'**
  String get discardProgressMenu;

  /// No description provided for @bookmarks.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get bookmarks;

  /// No description provided for @chapters.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get chapters;

  /// No description provided for @tracks.
  ///
  /// In en, this message translates to:
  /// **'Tracks'**
  String get tracks;

  /// No description provided for @minutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes'**
  String minutes(Object minutes);

  /// No description provided for @endOfChapter.
  ///
  /// In en, this message translates to:
  /// **'End of chapter'**
  String get endOfChapter;

  /// No description provided for @cancelTimer.
  ///
  /// In en, this message translates to:
  /// **'Cancel timer'**
  String get cancelTimer;

  /// No description provided for @cancelDownload.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get cancelDownload;

  /// No description provided for @queueFinished.
  ///
  /// In en, this message translates to:
  /// **'Queue finished.'**
  String get queueFinished;

  /// No description provided for @queueNamed.
  ///
  /// In en, this message translates to:
  /// **'Queue: {name}'**
  String queueNamed(Object name);

  /// No description provided for @removeFromQueue.
  ///
  /// In en, this message translates to:
  /// **'Remove from queue'**
  String get removeFromQueue;

  /// No description provided for @noBookmarksYet.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet'**
  String get noBookmarksYet;

  /// No description provided for @deleteBookmarkTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete bookmark'**
  String get deleteBookmarkTooltip;

  /// No description provided for @addBookmarkAtCurrentPosition.
  ///
  /// In en, this message translates to:
  /// **'Add bookmark at current position'**
  String get addBookmarkAtCurrentPosition;

  /// No description provided for @addBookmark.
  ///
  /// In en, this message translates to:
  /// **'Add Bookmark'**
  String get addBookmark;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get note;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @failedToAddBookmark.
  ///
  /// In en, this message translates to:
  /// **'Failed to add bookmark'**
  String get failedToAddBookmark;

  /// No description provided for @deleteBookmarkTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete bookmark?'**
  String get deleteBookmarkTitle;

  /// No description provided for @thisRemovesFromTheServer.
  ///
  /// In en, this message translates to:
  /// **'This removes \"{title}\" from the server.'**
  String thisRemovesFromTheServer(Object title);

  /// No description provided for @failedToDeleteBookmark.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete bookmark'**
  String get failedToDeleteBookmark;

  /// No description provided for @playbackSpeed.
  ///
  /// In en, this message translates to:
  /// **'Playback Speed'**
  String get playbackSpeed;

  /// No description provided for @exactSpeed.
  ///
  /// In en, this message translates to:
  /// **'Exact speed'**
  String get exactSpeed;

  /// No description provided for @setLabel.
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get setLabel;

  /// No description provided for @resetTo1x.
  ///
  /// In en, this message translates to:
  /// **'Reset to 1x'**
  String get resetTo1x;

  /// No description provided for @restart.
  ///
  /// In en, this message translates to:
  /// **'Restart'**
  String get restart;

  /// No description provided for @min.
  ///
  /// In en, this message translates to:
  /// **'+{sleepExtendMinutes} min'**
  String min(Object sleepExtendMinutes);

  /// No description provided for @dismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get dismiss;

  /// No description provided for @syncWaitingTooltip.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 progress update} other{{count} progress updates}} waiting to sync — tap to retry'**
  String syncWaitingTooltip(num count);

  /// No description provided for @chapter.
  ///
  /// In en, this message translates to:
  /// **'Chapter'**
  String get chapter;

  /// No description provided for @book.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get book;

  /// No description provided for @noEpisodesYet.
  ///
  /// In en, this message translates to:
  /// **'No episodes yet.'**
  String get noEpisodesYet;

  /// No description provided for @downloadEpisode.
  ///
  /// In en, this message translates to:
  /// **'Download episode'**
  String get downloadEpisode;

  /// No description provided for @deleteDownloadedEpisode.
  ///
  /// In en, this message translates to:
  /// **'Delete downloaded episode'**
  String get deleteDownloadedEpisode;

  /// No description provided for @noRecentEpisodes.
  ///
  /// In en, this message translates to:
  /// **'No recent episodes.'**
  String get noRecentEpisodes;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @server.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get server;

  /// No description provided for @downloadsAllowed.
  ///
  /// In en, this message translates to:
  /// **'Downloads allowed'**
  String get downloadsAllowed;

  /// No description provided for @uploadsAllowed.
  ///
  /// In en, this message translates to:
  /// **'Uploads allowed'**
  String get uploadsAllowed;

  /// No description provided for @updatesAllowed.
  ///
  /// In en, this message translates to:
  /// **'Updates allowed'**
  String get updatesAllowed;

  /// No description provided for @deletesAllowed.
  ///
  /// In en, this message translates to:
  /// **'Deletes allowed'**
  String get deletesAllowed;

  /// No description provided for @changePassword.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get changePassword;

  /// No description provided for @logOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get logOut;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @skin.
  ///
  /// In en, this message translates to:
  /// **'Skin'**
  String get skin;

  /// No description provided for @passwordChanged.
  ///
  /// In en, this message translates to:
  /// **'Password changed.'**
  String get passwordChanged;

  /// No description provided for @currentPassword.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get currentPassword;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @atLeastCharacters.
  ///
  /// In en, this message translates to:
  /// **'At least {minPasswordLength} characters'**
  String atLeastCharacters(Object minPasswordLength);

  /// No description provided for @confirmNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm new password'**
  String get confirmNewPassword;

  /// No description provided for @changingYourPasswordSignsYou.
  ///
  /// In en, this message translates to:
  /// **'Changing your password signs you out on your other devices. This one stays signed in.'**
  String get changingYourPasswordSignsYou;

  /// No description provided for @appUpdates.
  ///
  /// In en, this message translates to:
  /// **'App updates'**
  String get appUpdates;

  /// No description provided for @appUpdatesUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Built without Shorebird: no over-the-air updates'**
  String get appUpdatesUnavailable;

  /// No description provided for @appUpdatesStoreBuild.
  ///
  /// In en, this message translates to:
  /// **'Store build, no patch installed'**
  String get appUpdatesStoreBuild;

  /// No description provided for @appUpdatesPatch.
  ///
  /// In en, this message translates to:
  /// **'Patch {number}'**
  String appUpdatesPatch(int number);

  /// No description provided for @appUpdatesPatchReady.
  ///
  /// In en, this message translates to:
  /// **'Patch {current}, patch {next} applies on next launch'**
  String appUpdatesPatchReady(int current, int next);

  /// No description provided for @appUpdatesStorePatchReady.
  ///
  /// In en, this message translates to:
  /// **'Store build, patch {next} applies on next launch'**
  String appUpdatesStorePatchReady(int next);

  /// No description provided for @logs.
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get logs;

  /// No description provided for @clearLogs.
  ///
  /// In en, this message translates to:
  /// **'Clear logs'**
  String get clearLogs;

  /// No description provided for @noLogEntriesYet.
  ///
  /// In en, this message translates to:
  /// **'No log entries yet.'**
  String get noLogEntriesYet;

  /// No description provided for @stats.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get stats;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @rssFeeds.
  ///
  /// In en, this message translates to:
  /// **'RSS Feeds'**
  String get rssFeeds;

  /// No description provided for @adminNotYetImplemented.
  ///
  /// In en, this message translates to:
  /// **'Admin tools will be added later'**
  String get adminNotYetImplemented;

  /// No description provided for @jumpBack.
  ///
  /// In en, this message translates to:
  /// **'Jump back'**
  String get jumpBack;

  /// No description provided for @jumpForward.
  ///
  /// In en, this message translates to:
  /// **'Jump forward'**
  String get jumpForward;

  /// No description provided for @allowSeekingOnLockScreen.
  ///
  /// In en, this message translates to:
  /// **'Allow seeking on lock-screen controls'**
  String get allowSeekingOnLockScreen;

  /// No description provided for @showADraggableProgressBar.
  ///
  /// In en, this message translates to:
  /// **'Show a draggable progress bar in the notification and lock screen'**
  String get showADraggableProgressBar;

  /// No description provided for @autoRewindOnResume.
  ///
  /// In en, this message translates to:
  /// **'Auto-rewind on resume'**
  String get autoRewindOnResume;

  /// No description provided for @stepBackALittleWhen.
  ///
  /// In en, this message translates to:
  /// **'Step back a little when you press play'**
  String get stepBackALittleWhen;

  /// No description provided for @rewindFurtherAfterLongPauses.
  ///
  /// In en, this message translates to:
  /// **'Rewind further after long pauses'**
  String get rewindFurtherAfterLongPauses;

  /// No description provided for @autoRewindScaleHint.
  ///
  /// In en, this message translates to:
  /// **'2x after 5 minutes, 3x after an hour'**
  String get autoRewindScaleHint;

  /// No description provided for @scaleElapsedTimeBySpeed.
  ///
  /// In en, this message translates to:
  /// **'Scale elapsed time by speed'**
  String get scaleElapsedTimeBySpeed;

  /// No description provided for @showNowPlayingSTime.
  ///
  /// In en, this message translates to:
  /// **'Show Now Playing\'s time as real-world minutes at your current speed'**
  String get showNowPlayingSTime;

  /// No description provided for @showTracksTab.
  ///
  /// In en, this message translates to:
  /// **'Show Tracks tab'**
  String get showTracksTab;

  /// No description provided for @onNowPlayingAddA.
  ///
  /// In en, this message translates to:
  /// **'On Now Playing, add a toggle to switch between chapters and a multi-file book\'s raw audio-file tracks'**
  String get onNowPlayingAddA;

  /// No description provided for @defaultDuration.
  ///
  /// In en, this message translates to:
  /// **'Default duration'**
  String get defaultDuration;

  /// No description provided for @extendBy.
  ///
  /// In en, this message translates to:
  /// **'Extend by'**
  String get extendBy;

  /// No description provided for @fadeOutBeforePausing.
  ///
  /// In en, this message translates to:
  /// **'Fade out before pausing'**
  String get fadeOutBeforePausing;

  /// No description provided for @fadeLength.
  ///
  /// In en, this message translates to:
  /// **'Fade length'**
  String get fadeLength;

  /// No description provided for @sleepChimeBeforePausing.
  ///
  /// In en, this message translates to:
  /// **'Chime 30 seconds before pausing'**
  String get sleepChimeBeforePausing;

  /// No description provided for @startAutomaticallyAtNight.
  ///
  /// In en, this message translates to:
  /// **'Start automatically at night'**
  String get startAutomaticallyAtNight;

  /// No description provided for @beginTheDefaultTimerWhen.
  ///
  /// In en, this message translates to:
  /// **'Begin the default timer when playback starts inside the window'**
  String get beginTheDefaultTimerWhen;

  /// No description provided for @treatMeteredWiFiLike.
  ///
  /// In en, this message translates to:
  /// **'Treat metered Wi-Fi like cellular'**
  String get treatMeteredWiFiLike;

  /// No description provided for @applyTheChoicesAboveTo.
  ///
  /// In en, this message translates to:
  /// **'Apply the choices above to metered Wi-Fi, such as a phone hotspot'**
  String get applyTheChoicesAboveTo;

  /// No description provided for @rememberLibrarySection.
  ///
  /// In en, this message translates to:
  /// **'Remember library section'**
  String get rememberLibrarySection;

  /// No description provided for @reopenOnBooksAuthorsCollections.
  ///
  /// In en, this message translates to:
  /// **'Reopen on Books, Authors, Collections or Playlists, whichever you used last'**
  String get reopenOnBooksAuthorsCollections;

  /// No description provided for @collapseSeries.
  ///
  /// In en, this message translates to:
  /// **'Collapse series'**
  String get collapseSeries;

  /// No description provided for @showEachSeriesAsA.
  ///
  /// In en, this message translates to:
  /// **'Show each series as a single tile in the Books grid'**
  String get showEachSeriesAsA;

  /// No description provided for @maskServerAddress.
  ///
  /// In en, this message translates to:
  /// **'Mask server address'**
  String get maskServerAddress;

  /// No description provided for @hideTheAddressOnThe.
  ///
  /// In en, this message translates to:
  /// **'Hide the address on the Account and login screens until tapped'**
  String get hideTheAddressOnThe;

  /// No description provided for @hapticFeedback.
  ///
  /// In en, this message translates to:
  /// **'Haptic feedback'**
  String get hapticFeedback;

  /// No description provided for @keepScreenAwakeWhilePlaying.
  ///
  /// In en, this message translates to:
  /// **'Keep screen awake while playing'**
  String get keepScreenAwakeWhilePlaying;

  /// No description provided for @lockToPortrait.
  ///
  /// In en, this message translates to:
  /// **'Lock to portrait'**
  String get lockToPortrait;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @englishTheOnlyLanguageTranslated.
  ///
  /// In en, this message translates to:
  /// **'English is the only language for now. More languages will be added later.'**
  String get englishTheOnlyLanguageTranslated;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @itemsPerList.
  ///
  /// In en, this message translates to:
  /// **'Items per list'**
  String get itemsPerList;

  /// No description provided for @howManyEntriesEachBrowse.
  ///
  /// In en, this message translates to:
  /// **'How many entries each browse list shows'**
  String get howManyEntriesEachBrowse;

  /// No description provided for @newestBookFirstInA.
  ///
  /// In en, this message translates to:
  /// **'Newest book first in a series'**
  String get newestBookFirstInA;

  /// No description provided for @otherwiseBooksListInReading.
  ///
  /// In en, this message translates to:
  /// **'Otherwise books list in reading order'**
  String get otherwiseBooksListInReading;

  /// No description provided for @showSyncFailedIndicator.
  ///
  /// In en, this message translates to:
  /// **'Show sync-failed indicator'**
  String get showSyncFailedIndicator;

  /// No description provided for @badgeOnThePlayerWhile.
  ///
  /// In en, this message translates to:
  /// **'Badge on the player while progress updates are waiting to sync'**
  String get badgeOnThePlayerWhile;

  /// No description provided for @importOnDeviceAudioFiles.
  ///
  /// In en, this message translates to:
  /// **'Import on-device audio files that never came from the server'**
  String get importOnDeviceAudioFiles;

  /// No description provided for @unrestrictedBackgroundPlayback.
  ///
  /// In en, this message translates to:
  /// **'Unrestricted background playback'**
  String get unrestrictedBackgroundPlayback;

  /// No description provided for @progressSync.
  ///
  /// In en, this message translates to:
  /// **'Progress sync'**
  String get progressSync;

  /// No description provided for @retryNow.
  ///
  /// In en, this message translates to:
  /// **'Retry now'**
  String get retryNow;

  /// No description provided for @always.
  ///
  /// In en, this message translates to:
  /// **'Always'**
  String get always;

  /// No description provided for @ask.
  ///
  /// In en, this message translates to:
  /// **'Ask'**
  String get ask;

  /// No description provided for @never.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get never;

  /// No description provided for @historyWithCount.
  ///
  /// In en, this message translates to:
  /// **'History ({total})'**
  String historyWithCount(Object total);

  /// No description provided for @noListeningHistoryYet.
  ///
  /// In en, this message translates to:
  /// **'No listening history yet.'**
  String get noListeningHistoryYet;

  /// No description provided for @yearInReview.
  ///
  /// In en, this message translates to:
  /// **'Year in Review'**
  String get yearInReview;

  /// No description provided for @last7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 Days'**
  String get last7Days;

  /// No description provided for @recentSessions.
  ///
  /// In en, this message translates to:
  /// **'Recent Sessions'**
  String get recentSessions;

  /// No description provided for @inReview.
  ///
  /// In en, this message translates to:
  /// **'{year} in Review'**
  String inReview(Object year);

  /// No description provided for @noListeningActivityYetThis.
  ///
  /// In en, this message translates to:
  /// **'No listening activity yet this year.'**
  String get noListeningActivityYetThis;

  /// No description provided for @listenedIn.
  ///
  /// In en, this message translates to:
  /// **'listened in {year}'**
  String listenedIn(Object year);

  /// No description provided for @topItems.
  ///
  /// In en, this message translates to:
  /// **'Top Items'**
  String get topItems;

  /// No description provided for @byDayOfWeek.
  ///
  /// In en, this message translates to:
  /// **'By day of week'**
  String get byDayOfWeek;

  /// No description provided for @markedFinished.
  ///
  /// In en, this message translates to:
  /// **'Marked finished'**
  String get markedFinished;

  /// No description provided for @durationHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours}h {minutes}m'**
  String durationHoursMinutes(int hours, int minutes);

  /// No description provided for @durationMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m'**
  String durationMinutes(int minutes);

  /// No description provided for @durationHoursDecimal.
  ///
  /// In en, this message translates to:
  /// **'{hours}h'**
  String durationHoursDecimal(String hours);

  /// No description provided for @finished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get finished;

  /// No description provided for @percentComplete.
  ///
  /// In en, this message translates to:
  /// **'{percent}% complete'**
  String percentComplete(int percent);

  /// No description provided for @percentCompleteTimeLeft.
  ///
  /// In en, this message translates to:
  /// **'{percent}% complete · {time} left'**
  String percentCompleteTimeLeft(int percent, String time);

  /// No description provided for @chaptersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 chapter} other{{count} chapters}}'**
  String chaptersCount(num count);

  /// No description provided for @allBooksAlreadyDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Every book in \"{series}\" is already downloaded.'**
  String allBooksAlreadyDownloaded(String series);

  /// No description provided for @downloadingBooksFromSeries.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Downloading 1 book from \"{series}\".} other{Downloading {count} books from \"{series}\".}}'**
  String downloadingBooksFromSeries(num count, String series);

  /// No description provided for @downloadingEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get downloadingEllipsis;

  /// No description provided for @episodes.
  ///
  /// In en, this message translates to:
  /// **'Episodes'**
  String get episodes;

  /// No description provided for @episodesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 episode} other{{count} episodes}}'**
  String episodesCount(num count);

  /// No description provided for @episodesCountIncomplete.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 episode} other{{count} episodes}} · {incomplete} incomplete'**
  String episodesCountIncomplete(num count, int incomplete);

  /// No description provided for @percentPlayed.
  ///
  /// In en, this message translates to:
  /// **'{percent}% played'**
  String percentPlayed(int percent);

  /// No description provided for @percentPlayedDuration.
  ///
  /// In en, this message translates to:
  /// **'{percent}% played · {duration}'**
  String percentPlayedDuration(int percent, String duration);

  /// No description provided for @downloadedWithSize.
  ///
  /// In en, this message translates to:
  /// **'Downloaded · {size}'**
  String downloadedWithSize(String size);

  /// No description provided for @calculatingStorage.
  ///
  /// In en, this message translates to:
  /// **'Calculating storage used…'**
  String get calculatingStorage;

  /// No description provided for @downloadsUse.
  ///
  /// In en, this message translates to:
  /// **'Downloads use {used}'**
  String downloadsUse(String used);

  /// No description provided for @downloadsUseWithFree.
  ///
  /// In en, this message translates to:
  /// **'Downloads use {used} · {free} free'**
  String downloadsUseWithFree(String used, String free);

  /// No description provided for @extractingPages.
  ///
  /// In en, this message translates to:
  /// **'Extracting pages…'**
  String get extractingPages;

  /// No description provided for @pageOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{page} / {total}'**
  String pageOfTotal(Object page, Object total);

  /// No description provided for @chapterNumber.
  ///
  /// In en, this message translates to:
  /// **'Chapter {number}'**
  String chapterNumber(int number);

  /// No description provided for @sectionPlayback.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get sectionPlayback;

  /// No description provided for @sectionSleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Sleep Timer'**
  String get sectionSleepTimer;

  /// No description provided for @sectionData.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get sectionData;

  /// No description provided for @sectionLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get sectionLibrary;

  /// No description provided for @sectionUserInterface.
  ///
  /// In en, this message translates to:
  /// **'User Interface'**
  String get sectionUserInterface;

  /// No description provided for @sectionEreader.
  ///
  /// In en, this message translates to:
  /// **'Ereader'**
  String get sectionEreader;

  /// No description provided for @sectionLinkedBooks.
  ///
  /// In en, this message translates to:
  /// **'Linked books'**
  String get sectionLinkedBooks;

  /// No description provided for @sectionStreaks.
  ///
  /// In en, this message translates to:
  /// **'Streaks'**
  String get sectionStreaks;

  /// No description provided for @showStreakChip.
  ///
  /// In en, this message translates to:
  /// **'Show streak on Home'**
  String get showStreakChip;

  /// No description provided for @showStreakChipHint.
  ///
  /// In en, this message translates to:
  /// **'A flame with your current streak in the Home bar'**
  String get showStreakChipHint;

  /// No description provided for @streakBar.
  ///
  /// In en, this message translates to:
  /// **'Daily bar'**
  String get streakBar;

  /// No description provided for @streakBarHint.
  ///
  /// In en, this message translates to:
  /// **'How much listening and reading counts as an active day'**
  String get streakBarHint;

  /// No description provided for @streakBarAny.
  ///
  /// In en, this message translates to:
  /// **'Any activity'**
  String get streakBarAny;

  /// No description provided for @streakBarMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String streakBarMinutes(int minutes);

  /// No description provided for @streakForgive.
  ///
  /// In en, this message translates to:
  /// **'Forgive a missed day'**
  String get streakForgive;

  /// No description provided for @streakForgiveHint.
  ///
  /// In en, this message translates to:
  /// **'One missed day is bridged, at most once a week'**
  String get streakForgiveHint;

  /// No description provided for @streakWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly streak'**
  String get streakWeekly;

  /// No description provided for @streakWeeklyHint.
  ///
  /// In en, this message translates to:
  /// **'Count weeks with at least one active day instead of days'**
  String get streakWeeklyHint;

  /// No description provided for @streakWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 week} other{{count} weeks}}'**
  String streakWeeks(int count);

  /// No description provided for @streakAtRisk.
  ///
  /// In en, this message translates to:
  /// **'Listen or read today to keep it going'**
  String get streakAtRisk;

  /// No description provided for @streakSavedDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 missed day forgiven} other{{count} missed days forgiven}}'**
  String streakSavedDays(int count);

  /// No description provided for @longestStreak.
  ///
  /// In en, this message translates to:
  /// **'Longest streak'**
  String get longestStreak;

  /// No description provided for @streakReminder.
  ///
  /// In en, this message translates to:
  /// **'Daily reminder'**
  String get streakReminder;

  /// No description provided for @streakReminderHint.
  ///
  /// In en, this message translates to:
  /// **'A notification in the evening if you have a streak and have not listened or read yet'**
  String get streakReminderHint;

  /// No description provided for @streakReminderTime.
  ///
  /// In en, this message translates to:
  /// **'Reminder time'**
  String get streakReminderTime;

  /// No description provided for @streakReminderTest.
  ///
  /// In en, this message translates to:
  /// **'Send a test reminder'**
  String get streakReminderTest;

  /// No description provided for @streakReminderTestHint.
  ///
  /// In en, this message translates to:
  /// **'Shows one in a few seconds'**
  String get streakReminderTestHint;

  /// No description provided for @streakReminderQuiet.
  ///
  /// In en, this message translates to:
  /// **'Quiet hours'**
  String get streakReminderQuiet;

  /// No description provided for @streakReminderQuietHint.
  ///
  /// In en, this message translates to:
  /// **'No reminders between 10 pm and 8 am'**
  String get streakReminderQuietHint;

  /// No description provided for @streakReminderAskTitle.
  ///
  /// In en, this message translates to:
  /// **'Turn on reminders?'**
  String get streakReminderAskTitle;

  /// No description provided for @streakReminderAskBody.
  ///
  /// In en, this message translates to:
  /// **'Steeped will send one notification a day, only when you have a streak going and have not listened or read yet. It is created on this phone; nothing is sent to a server. You can turn it off here at any time.'**
  String get streakReminderAskBody;

  /// No description provided for @streakReminderAskTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get streakReminderAskTurnOn;

  /// No description provided for @streakReminderDenied.
  ///
  /// In en, this message translates to:
  /// **'Notifications are turned off for Steeped. Allow them in the system settings to get reminders.'**
  String get streakReminderDenied;

  /// No description provided for @reminderChannelName.
  ///
  /// In en, this message translates to:
  /// **'Streak reminders'**
  String get reminderChannelName;

  /// No description provided for @reminderTitle.
  ///
  /// In en, this message translates to:
  /// **'Steeped'**
  String get reminderTitle;

  /// No description provided for @streakBanner.
  ///
  /// In en, this message translates to:
  /// **'Keep your {unit} streak going: listen or read today'**
  String streakBanner(String unit);

  /// No description provided for @streakMilestone.
  ///
  /// In en, this message translates to:
  /// **'{unit} in a row. Nicely done!'**
  String streakMilestone(String unit);

  /// No description provided for @linkSyncToAudio.
  ///
  /// In en, this message translates to:
  /// **'Ebook to audiobook'**
  String get linkSyncToAudio;

  /// No description provided for @linkSyncToEbook.
  ///
  /// In en, this message translates to:
  /// **'Audiobook to ebook'**
  String get linkSyncToEbook;

  /// No description provided for @switchToAudiobook.
  ///
  /// In en, this message translates to:
  /// **'Switch to audiobook'**
  String get switchToAudiobook;

  /// No description provided for @listenWhileReading.
  ///
  /// In en, this message translates to:
  /// **'Listen while reading'**
  String get listenWhileReading;

  /// No description provided for @showPlayer.
  ///
  /// In en, this message translates to:
  /// **'Show player'**
  String get showPlayer;

  /// No description provided for @hidePlayer.
  ///
  /// In en, this message translates to:
  /// **'Hide player'**
  String get hidePlayer;

  /// No description provided for @switchToEbook.
  ///
  /// In en, this message translates to:
  /// **'Switch to ebook'**
  String get switchToEbook;

  /// No description provided for @readAlong.
  ///
  /// In en, this message translates to:
  /// **'Read along'**
  String get readAlong;

  /// No description provided for @linkSwitchBehaviour.
  ///
  /// In en, this message translates to:
  /// **'When switching'**
  String get linkSwitchBehaviour;

  /// No description provided for @linkSwitchAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask'**
  String get linkSwitchAsk;

  /// No description provided for @linkSwitchSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get linkSwitchSwitch;

  /// No description provided for @linkSwitchBoth.
  ///
  /// In en, this message translates to:
  /// **'Both'**
  String get linkSwitchBoth;

  /// No description provided for @linkFollowSetting.
  ///
  /// In en, this message translates to:
  /// **'Follow the audio while reading'**
  String get linkFollowSetting;

  /// No description provided for @linkDockSetting.
  ///
  /// In en, this message translates to:
  /// **'Player strip in the reader'**
  String get linkDockSetting;

  /// No description provided for @followAudio.
  ///
  /// In en, this message translates to:
  /// **'Follow'**
  String get followAudio;

  /// No description provided for @followingAudio.
  ///
  /// In en, this message translates to:
  /// **'Following audio'**
  String get followingAudio;

  /// No description provided for @playFromHere.
  ///
  /// In en, this message translates to:
  /// **'Play from here'**
  String get playFromHere;

  /// No description provided for @expandPlayer.
  ///
  /// In en, this message translates to:
  /// **'Expand player'**
  String get expandPlayer;

  /// No description provided for @timeLeftShort.
  ///
  /// In en, this message translates to:
  /// **'{time} left'**
  String timeLeftShort(String time);

  /// No description provided for @linkSyncOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get linkSyncOff;

  /// No description provided for @linkSyncEstimated.
  ///
  /// In en, this message translates to:
  /// **'Estimated'**
  String get linkSyncEstimated;

  /// No description provided for @linkSyncPrecise.
  ///
  /// In en, this message translates to:
  /// **'Precise'**
  String get linkSyncPrecise;

  /// No description provided for @linkSyncPreciseHint.
  ///
  /// In en, this message translates to:
  /// **'Listens to the audio on this phone to find the exact words (uses the microphone permission; nothing leaves the device)'**
  String get linkSyncPreciseHint;

  /// No description provided for @preciseFinding.
  ///
  /// In en, this message translates to:
  /// **'Finding your place…'**
  String get preciseFinding;

  /// No description provided for @preciseListening.
  ///
  /// In en, this message translates to:
  /// **'Listening to the audiobook…'**
  String get preciseListening;

  /// No description provided for @preciseListeningStep.
  ///
  /// In en, this message translates to:
  /// **'Listening to the audiobook… check {step} of {of}'**
  String preciseListeningStep(int step, int of);

  /// No description provided for @preciseTakesAMoment.
  ///
  /// In en, this message translates to:
  /// **'This can take up to a minute'**
  String get preciseTakesAMoment;

  /// No description provided for @preciseApproximate.
  ///
  /// In en, this message translates to:
  /// **'Approximate spot - couldn\'t match the words'**
  String get preciseApproximate;

  /// No description provided for @preciseNeedsPermission.
  ///
  /// In en, this message translates to:
  /// **'Precise needs the microphone permission to run speech recognition (the microphone is not used)'**
  String get preciseNeedsPermission;

  /// No description provided for @preciseNeedsSpeechPermission.
  ///
  /// In en, this message translates to:
  /// **'Precise needs the speech recognition permission (it runs on this iPhone; nothing is sent to Apple or the server)'**
  String get preciseNeedsSpeechPermission;

  /// No description provided for @precisePreparingModel.
  ///
  /// In en, this message translates to:
  /// **'Preparing speech model'**
  String get precisePreparingModel;

  /// No description provided for @precisePreparingModelHint.
  ///
  /// In en, this message translates to:
  /// **'Downloading Apple\'s on-device speech model. This happens once.'**
  String get precisePreparingModelHint;

  /// No description provided for @preciseModelFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t install the speech model. Check your connection and storage, then try again.'**
  String get preciseModelFailed;

  /// No description provided for @preciseDownloadFirst.
  ///
  /// In en, this message translates to:
  /// **'On iPhone, Precise works on downloaded audiobooks. Download the audiobook to use it.'**
  String get preciseDownloadFirst;

  /// No description provided for @preciseUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This phone has no on-device speech recognition for Precise'**
  String get preciseUnavailable;

  /// No description provided for @linkSyncOffHint.
  ///
  /// In en, this message translates to:
  /// **'Switching opens the other format where you left it'**
  String get linkSyncOffHint;

  /// No description provided for @linkSyncEstimatedHint.
  ///
  /// In en, this message translates to:
  /// **'Switching jumps to the matching chapter and spot'**
  String get linkSyncEstimatedHint;

  /// No description provided for @linkedEbook.
  ///
  /// In en, this message translates to:
  /// **'Linked ebook'**
  String get linkedEbook;

  /// No description provided for @linkedAudiobook.
  ///
  /// In en, this message translates to:
  /// **'Linked audiobook'**
  String get linkedAudiobook;

  /// No description provided for @linkBook.
  ///
  /// In en, this message translates to:
  /// **'Link ebook or audiobook'**
  String get linkBook;

  /// No description provided for @linkBookNone.
  ///
  /// In en, this message translates to:
  /// **'No matching book found'**
  String get linkBookNone;

  /// No description provided for @linkBookSearch.
  ///
  /// In en, this message translates to:
  /// **'Search by title'**
  String get linkBookSearch;

  /// No description provided for @linkBookPick.
  ///
  /// In en, this message translates to:
  /// **'Link to this book?'**
  String get linkBookPick;

  /// No description provided for @linkBookMatchedBy.
  ///
  /// In en, this message translates to:
  /// **'Matched by {reason}'**
  String linkBookMatchedBy(String reason);

  /// No description provided for @linkReasonAsin.
  ///
  /// In en, this message translates to:
  /// **'ASIN'**
  String get linkReasonAsin;

  /// No description provided for @linkReasonIsbn.
  ///
  /// In en, this message translates to:
  /// **'ISBN'**
  String get linkReasonIsbn;

  /// No description provided for @linkReasonAuthorTitle.
  ///
  /// In en, this message translates to:
  /// **'author and title'**
  String get linkReasonAuthorTitle;

  /// No description provided for @unlinkBook.
  ///
  /// In en, this message translates to:
  /// **'Unlink'**
  String get unlinkBook;

  /// No description provided for @listenLinked.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get listenLinked;

  /// No description provided for @readLinked.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get readLinked;

  /// No description provided for @sectionAndroidAuto.
  ///
  /// In en, this message translates to:
  /// **'Android Auto'**
  String get sectionAndroidAuto;

  /// No description provided for @sectionAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get sectionAdvanced;

  /// No description provided for @autoRewindOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get autoRewindOff;

  /// No description provided for @secondsShort.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s'**
  String secondsShort(int seconds);

  /// No description provided for @progressSyncAllSynced.
  ///
  /// In en, this message translates to:
  /// **'Everything is synced'**
  String get progressSyncAllSynced;

  /// No description provided for @updatesWaitingToSync.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 update waiting to sync} other{{count} updates waiting to sync}}'**
  String updatesWaitingToSync(num count);

  /// No description provided for @batteryExempt.
  ///
  /// In en, this message translates to:
  /// **'Exempt from battery optimization — audio won\'t be throttled while the phone is locked'**
  String get batteryExempt;

  /// No description provided for @batteryRecommended.
  ///
  /// In en, this message translates to:
  /// **'Recommended — keeps audio from stalling while the phone is locked. Opens Android\'s battery list: find Steeped and choose Don\'t optimize'**
  String get batteryRecommended;

  /// No description provided for @sortTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get sortTitle;

  /// No description provided for @sortAuthor.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get sortAuthor;

  /// No description provided for @sortDateAdded.
  ///
  /// In en, this message translates to:
  /// **'Date added'**
  String get sortDateAdded;

  /// No description provided for @sortPublishedYear.
  ///
  /// In en, this message translates to:
  /// **'Published year'**
  String get sortPublishedYear;

  /// No description provided for @sortDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get sortDuration;

  /// No description provided for @sortLastPlayed.
  ///
  /// In en, this message translates to:
  /// **'Last played'**
  String get sortLastPlayed;

  /// No description provided for @sortRandom.
  ///
  /// In en, this message translates to:
  /// **'Random'**
  String get sortRandom;

  /// No description provided for @filterGenre.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get filterGenre;

  /// No description provided for @filterTag.
  ///
  /// In en, this message translates to:
  /// **'Tag'**
  String get filterTag;

  /// No description provided for @filterAuthor.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get filterAuthor;

  /// No description provided for @filterNarrator.
  ///
  /// In en, this message translates to:
  /// **'Narrator'**
  String get filterNarrator;

  /// No description provided for @filterSeries.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get filterSeries;

  /// No description provided for @filterLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get filterLanguage;

  /// No description provided for @filterProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get filterProgress;

  /// No description provided for @filterEbook.
  ///
  /// In en, this message translates to:
  /// **'Ebook'**
  String get filterEbook;

  /// No description provided for @progressInProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get progressInProgress;

  /// No description provided for @progressFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get progressFinished;

  /// No description provided for @progressNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Not started'**
  String get progressNotStarted;

  /// No description provided for @progressNotFinished.
  ///
  /// In en, this message translates to:
  /// **'Not finished'**
  String get progressNotFinished;

  /// No description provided for @ebookHas.
  ///
  /// In en, this message translates to:
  /// **'Has ebook'**
  String get ebookHas;

  /// No description provided for @ebookNone.
  ///
  /// In en, this message translates to:
  /// **'No ebook'**
  String get ebookNone;

  /// No description provided for @sectionBooks.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get sectionBooks;

  /// No description provided for @sectionAuthors.
  ///
  /// In en, this message translates to:
  /// **'Authors'**
  String get sectionAuthors;

  /// No description provided for @sectionCollections.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get sectionCollections;

  /// No description provided for @sectionPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get sectionPlaylists;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeBlack.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get themeBlack;

  /// No description provided for @themeSystemShort.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystemShort;

  /// No description provided for @skinGlassModernName.
  ///
  /// In en, this message translates to:
  /// **'Glass Modern'**
  String get skinGlassModernName;

  /// No description provided for @skinGlassModernDescription.
  ///
  /// In en, this message translates to:
  /// **'Frosted glass surfaces over a deep dark background, translucent cards.'**
  String get skinGlassModernDescription;

  /// No description provided for @skinBookshelfName.
  ///
  /// In en, this message translates to:
  /// **'Bookshelf'**
  String get skinBookshelfName;

  /// No description provided for @skinBookshelfDescription.
  ///
  /// In en, this message translates to:
  /// **'Warm wood and paper tones with book-spine styled covers.'**
  String get skinBookshelfDescription;

  /// No description provided for @sortAscending.
  ///
  /// In en, this message translates to:
  /// **'Ascending'**
  String get sortAscending;

  /// No description provided for @sortDescending.
  ///
  /// In en, this message translates to:
  /// **'Descending'**
  String get sortDescending;

  /// No description provided for @showEveryBook.
  ///
  /// In en, this message translates to:
  /// **'Show every book'**
  String get showEveryBook;

  /// No description provided for @collapseSeriesTooltip.
  ///
  /// In en, this message translates to:
  /// **'Collapse series'**
  String get collapseSeriesTooltip;

  /// No description provided for @listView.
  ///
  /// In en, this message translates to:
  /// **'List view'**
  String get listView;

  /// No description provided for @gridView.
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get gridView;

  /// No description provided for @skinSelectedSuffix.
  ///
  /// In en, this message translates to:
  /// **'{skin}, selected'**
  String skinSelectedSuffix(String skin);

  /// No description provided for @tabHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get tabHome;

  /// No description provided for @tabSeries.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get tabSeries;

  /// No description provided for @tabLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get tabLibrary;

  /// No description provided for @live.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get live;

  /// No description provided for @connecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get connecting;

  /// No description provided for @authFailed.
  ///
  /// In en, this message translates to:
  /// **'Auth failed'**
  String get authFailed;

  /// No description provided for @offline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get offline;

  /// No description provided for @author.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get author;

  /// No description provided for @collection.
  ///
  /// In en, this message translates to:
  /// **'Collection'**
  String get collection;

  /// No description provided for @playlist.
  ///
  /// In en, this message translates to:
  /// **'Playlist'**
  String get playlist;

  /// No description provided for @renameCollection.
  ///
  /// In en, this message translates to:
  /// **'Rename collection'**
  String get renameCollection;

  /// No description provided for @deleteCollectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete collection?'**
  String get deleteCollectionTitle;

  /// No description provided for @deleteCollectionMessage.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" will be deleted for everyone on this server.'**
  String deleteCollectionMessage(String name);

  /// No description provided for @renamePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Rename playlist'**
  String get renamePlaylist;

  /// No description provided for @deletePlaylistTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete playlist?'**
  String get deletePlaylistTitle;

  /// No description provided for @deletePlaylistMessage.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" will be deleted.'**
  String deletePlaylistMessage(String name);

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @narrators.
  ///
  /// In en, this message translates to:
  /// **'Narrators'**
  String get narrators;

  /// No description provided for @genres.
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get genres;

  /// No description provided for @tags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tags;

  /// No description provided for @nothingMatchesFilter.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches this filter.'**
  String get nothingMatchesFilter;

  /// No description provided for @libraryIsEmpty.
  ///
  /// In en, this message translates to:
  /// **'This library is empty.'**
  String get libraryIsEmpty;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @sleepTimerTooltipActive.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer: {time}'**
  String sleepTimerTooltipActive(String time);

  /// No description provided for @sleepTimerTooltip.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer'**
  String get sleepTimerTooltip;

  /// No description provided for @chapterLabel.
  ///
  /// In en, this message translates to:
  /// **'Chapter'**
  String get chapterLabel;

  /// No description provided for @bookLabel.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get bookLabel;

  /// No description provided for @trackNumber.
  ///
  /// In en, this message translates to:
  /// **'Track {number}'**
  String trackNumber(int number);

  /// No description provided for @speedInputError.
  ///
  /// In en, this message translates to:
  /// **'Enter a number between {min} and {max}.'**
  String speedInputError(Object min, Object max);

  /// No description provided for @hideExactSpeed.
  ///
  /// In en, this message translates to:
  /// **'Hide exact speed'**
  String get hideExactSpeed;

  /// No description provided for @enterExactSpeed.
  ///
  /// In en, this message translates to:
  /// **'Enter exact speed'**
  String get enterExactSpeed;

  /// No description provided for @startTimer.
  ///
  /// In en, this message translates to:
  /// **'Start timer'**
  String get startTimer;

  /// No description provided for @sleepTimerEnded.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer ended'**
  String get sleepTimerEnded;

  /// No description provided for @chapterEndsIn.
  ///
  /// In en, this message translates to:
  /// **'Chapter ends in {time}'**
  String chapterEndsIn(String time);

  /// No description provided for @sleepIn.
  ///
  /// In en, this message translates to:
  /// **'Sleep in {time}'**
  String sleepIn(String time);

  /// No description provided for @dailyAverage.
  ///
  /// In en, this message translates to:
  /// **'Daily average'**
  String get dailyAverage;

  /// No description provided for @bestDay.
  ///
  /// In en, this message translates to:
  /// **'Best day'**
  String get bestDay;

  /// No description provided for @daysListened.
  ///
  /// In en, this message translates to:
  /// **'Days listened'**
  String get daysListened;

  /// No description provided for @currentStreak.
  ///
  /// In en, this message translates to:
  /// **'Current streak'**
  String get currentStreak;

  /// No description provided for @thisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get thisWeek;

  /// No description provided for @itemsFinished.
  ///
  /// In en, this message translates to:
  /// **'Items finished'**
  String get itemsFinished;

  /// No description provided for @streakDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String streakDays(num count);

  /// No description provided for @daysActive.
  ///
  /// In en, this message translates to:
  /// **'Days active'**
  String get daysActive;

  /// No description provided for @streakDaysShort.
  ///
  /// In en, this message translates to:
  /// **'{count}d'**
  String streakDaysShort(int count);

  /// No description provided for @logEntrySubtitle.
  ///
  /// In en, this message translates to:
  /// **'{tag} · {when}'**
  String logEntrySubtitle(String tag, String when);

  /// No description provided for @logEntrySubtitleRepeated.
  ///
  /// In en, this message translates to:
  /// **'{tag} · {when} · ×{count}'**
  String logEntrySubtitleRepeated(String tag, String when, int count);

  /// No description provided for @enterServerAddress.
  ///
  /// In en, this message translates to:
  /// **'Enter a server address.'**
  String get enterServerAddress;

  /// No description provided for @serverNotInitialized.
  ///
  /// In en, this message translates to:
  /// **'This server has no admin account set up yet — finish setup in a browser first.'**
  String get serverNotInitialized;

  /// No description provided for @somethingWentWrong.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get somethingWentWrong;

  /// No description provided for @couldntReachCheckConnection.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach that server — check the address and your connection.'**
  String get couldntReachCheckConnection;

  /// No description provided for @couldntConnectCheckServer.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t connect. Check the address and that the server is online.'**
  String get couldntConnectCheckServer;

  /// No description provided for @serverRespondedWithError.
  ///
  /// In en, this message translates to:
  /// **'Server responded with an error ({code}). Check the address.'**
  String serverRespondedWithError(Object code);

  /// No description provided for @couldntReachTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach that server. Check the address and try again.'**
  String get couldntReachTryAgain;

  /// No description provided for @enterUsername.
  ///
  /// In en, this message translates to:
  /// **'Enter a username.'**
  String get enterUsername;

  /// No description provided for @incorrectCredentials.
  ///
  /// In en, this message translates to:
  /// **'Incorrect username or password.'**
  String get incorrectCredentials;

  /// No description provided for @lostConnection.
  ///
  /// In en, this message translates to:
  /// **'Lost connection to the server.'**
  String get lostConnection;

  /// No description provided for @loginFailed.
  ///
  /// In en, this message translates to:
  /// **'Login failed. Try again.'**
  String get loginFailed;

  /// No description provided for @couldntChangePasswordCheckCurrent.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t change your password. Check your current password.'**
  String get couldntChangePasswordCheckCurrent;

  /// No description provided for @passwordChangeNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'Your account isn\'t allowed to change its password.'**
  String get passwordChangeNotAllowed;

  /// No description provided for @tooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a minute and try again.'**
  String get tooManyAttempts;

  /// No description provided for @couldntChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t change your password. Try again.'**
  String get couldntChangePassword;

  /// No description provided for @pwEnterCurrent.
  ///
  /// In en, this message translates to:
  /// **'Enter your current password.'**
  String get pwEnterCurrent;

  /// No description provided for @pwEnterNew.
  ///
  /// In en, this message translates to:
  /// **'Enter a new password.'**
  String get pwEnterNew;

  /// No description provided for @pwTooShort.
  ///
  /// In en, this message translates to:
  /// **'New password must be at least {min} characters.'**
  String pwTooShort(int min);

  /// No description provided for @pwSame.
  ///
  /// In en, this message translates to:
  /// **'New password must be different from your current one.'**
  String get pwSame;

  /// No description provided for @pwMismatch.
  ///
  /// In en, this message translates to:
  /// **'New passwords don\'t match.'**
  String get pwMismatch;

  /// No description provided for @cellularStreamTitle.
  ///
  /// In en, this message translates to:
  /// **'Stream over cellular?'**
  String get cellularStreamTitle;

  /// No description provided for @cellularDownloadTitle.
  ///
  /// In en, this message translates to:
  /// **'Download over cellular?'**
  String get cellularDownloadTitle;

  /// No description provided for @cellularStreamBody.
  ///
  /// In en, this message translates to:
  /// **'You\'re on a mobile connection. Streaming will use your data. Your choice is remembered until the app restarts.'**
  String get cellularStreamBody;

  /// No description provided for @cellularDownloadBody.
  ///
  /// In en, this message translates to:
  /// **'You\'re on a mobile connection. Downloading will use your data. Your choice is remembered until the app restarts.'**
  String get cellularDownloadBody;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @streamAction.
  ///
  /// In en, this message translates to:
  /// **'Stream'**
  String get streamAction;

  /// No description provided for @downloadAction.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get downloadAction;

  /// No description provided for @cellularStreamBlocked.
  ///
  /// In en, this message translates to:
  /// **'Streaming over cellular is off in Settings → Data.'**
  String get cellularStreamBlocked;

  /// No description provided for @cellularDownloadBlocked.
  ///
  /// In en, this message translates to:
  /// **'Downloading over cellular is off in Settings → Data.'**
  String get cellularDownloadBlocked;

  /// No description provided for @switchAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Switch account?'**
  String get switchAccountTitle;

  /// No description provided for @switchAccountWhilePlaying.
  ///
  /// In en, this message translates to:
  /// **'Playback will stop. Switch to {server}?'**
  String switchAccountWhilePlaying(String server);

  /// No description provided for @switchAction.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get switchAction;

  /// No description provided for @removeAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String removeAccountTitle(String name);

  /// No description provided for @removeAccountMessage.
  ///
  /// In en, this message translates to:
  /// **'Signs out of {server} on this device. Downloads from it can be kept or deleted.'**
  String removeAccountMessage(String server);

  /// No description provided for @removeAndDeleteDownloads.
  ///
  /// In en, this message translates to:
  /// **'Remove and delete downloads'**
  String get removeAndDeleteDownloads;

  /// No description provided for @removeKeepDownloads.
  ///
  /// In en, this message translates to:
  /// **'Remove, keep downloads'**
  String get removeKeepDownloads;

  /// No description provided for @accounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get accounts;

  /// No description provided for @menu.
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get menu;

  /// No description provided for @addServerOrAccount.
  ///
  /// In en, this message translates to:
  /// **'Add server or account'**
  String get addServerOrAccount;

  /// No description provided for @manageAccounts.
  ///
  /// In en, this message translates to:
  /// **'Manage accounts'**
  String get manageAccounts;

  /// No description provided for @continueAsAccount.
  ///
  /// In en, this message translates to:
  /// **'Continue as {name}'**
  String continueAsAccount(String name);

  /// No description provided for @savedAccounts.
  ///
  /// In en, this message translates to:
  /// **'Saved accounts'**
  String get savedAccounts;

  /// No description provided for @sectionAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get sectionAccount;

  /// No description provided for @askBeforeSwitching.
  ///
  /// In en, this message translates to:
  /// **'Ask before switching while playing'**
  String get askBeforeSwitching;

  /// No description provided for @askBeforeSwitchingHint.
  ///
  /// In en, this message translates to:
  /// **'Switching servers or accounts stops playback'**
  String get askBeforeSwitchingHint;

  /// No description provided for @showOtherServerDownloads.
  ///
  /// In en, this message translates to:
  /// **'Show downloads from other servers'**
  String get showOtherServerDownloads;

  /// No description provided for @showOtherServerDownloadsHint.
  ///
  /// In en, this message translates to:
  /// **'Keep downloaded books from your other servers in the Downloads list'**
  String get showOtherServerDownloadsHint;

  /// No description provided for @downloadsFromServer.
  ///
  /// In en, this message translates to:
  /// **'Downloads from {server}'**
  String downloadsFromServer(String server);

  /// No description provided for @accountOnServer.
  ///
  /// In en, this message translates to:
  /// **'{name} on {server}'**
  String accountOnServer(String name, String server);

  /// No description provided for @addAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Add server or account'**
  String get addAccountTitle;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @readingProgress.
  ///
  /// In en, this message translates to:
  /// **'Reading progress'**
  String get readingProgress;

  /// No description provided for @highlight.
  ///
  /// In en, this message translates to:
  /// **'Highlight'**
  String get highlight;

  /// No description provided for @bookmarkThisPage.
  ///
  /// In en, this message translates to:
  /// **'Bookmark this page'**
  String get bookmarkThisPage;

  /// No description provided for @bookmarksAndHighlights.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks and highlights'**
  String get bookmarksAndHighlights;

  /// No description provided for @highlights.
  ///
  /// In en, this message translates to:
  /// **'Highlights'**
  String get highlights;

  /// No description provided for @noHighlightsYet.
  ///
  /// In en, this message translates to:
  /// **'No highlights yet. Select text and choose Highlight.'**
  String get noHighlightsYet;

  /// No description provided for @epubReadingMode.
  ///
  /// In en, this message translates to:
  /// **'Books (EPUB)'**
  String get epubReadingMode;

  /// No description provided for @pdfReadingMode.
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get pdfReadingMode;

  /// No description provided for @comicReadingMode.
  ///
  /// In en, this message translates to:
  /// **'Comics'**
  String get comicReadingMode;

  /// No description provided for @pagedMode.
  ///
  /// In en, this message translates to:
  /// **'Pages'**
  String get pagedMode;

  /// No description provided for @scrollMode.
  ///
  /// In en, this message translates to:
  /// **'Scroll'**
  String get scrollMode;

  /// No description provided for @tapToTurnPages.
  ///
  /// In en, this message translates to:
  /// **'Tap screen edges to turn pages'**
  String get tapToTurnPages;

  /// No description provided for @keepScreenOn.
  ///
  /// In en, this message translates to:
  /// **'Keep screen on while reading'**
  String get keepScreenOn;

  /// No description provided for @brightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get brightness;

  /// No description provided for @justifyText.
  ///
  /// In en, this message translates to:
  /// **'Justify text'**
  String get justifyText;

  /// No description provided for @margins.
  ///
  /// In en, this message translates to:
  /// **'Margins'**
  String get margins;

  /// No description provided for @marginsSides.
  ///
  /// In en, this message translates to:
  /// **'Left and right margins'**
  String get marginsSides;

  /// No description provided for @marginsTopBottom.
  ///
  /// In en, this message translates to:
  /// **'Top and bottom margins'**
  String get marginsTopBottom;

  /// No description provided for @readingPercent.
  ///
  /// In en, this message translates to:
  /// **'Continue reading ({percent}%)'**
  String readingPercent(int percent);

  /// No description provided for @percolateWhere.
  ///
  /// In en, this message translates to:
  /// **'Where is your library?'**
  String get percolateWhere;

  /// No description provided for @percolateAddress.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get percolateAddress;

  /// No description provided for @percolateSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get percolateSignIn;

  /// No description provided for @percolateEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get percolateEmail;

  /// No description provided for @percolateEmailCode.
  ///
  /// In en, this message translates to:
  /// **'Email me a code'**
  String get percolateEmailCode;

  /// No description provided for @percolateCheckEmail.
  ///
  /// In en, this message translates to:
  /// **'Check your email'**
  String get percolateCheckEmail;

  /// No description provided for @percolateCode.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get percolateCode;

  /// No description provided for @percolateSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get percolateSearch;

  /// No description provided for @percolateNoBooks.
  ///
  /// In en, this message translates to:
  /// **'No books to show yet.'**
  String get percolateNoBooks;

  /// No description provided for @percolateWentWrong.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get percolateWentWrong;

  /// No description provided for @percolatePlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get percolatePlay;

  /// No description provided for @percolatePause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get percolatePause;

  /// No description provided for @percolateSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get percolateSignOut;

  /// No description provided for @percolateDeleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get percolateDeleteAccount;

  /// No description provided for @percolateDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get percolateDeleteTitle;

  /// No description provided for @percolateDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Your account, your uploaded books and your listening history are removed for good. This can\'t be undone.'**
  String get percolateDeleteBody;

  /// No description provided for @percolateDeleteChildren.
  ///
  /// In en, this message translates to:
  /// **'These child accounts will be deleted too:'**
  String get percolateDeleteChildren;

  /// No description provided for @percolateDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get percolateDelete;

  /// No description provided for @percolateDeleted.
  ///
  /// In en, this message translates to:
  /// **'Your account was deleted.'**
  String get percolateDeleted;

  /// No description provided for @percolateListen.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get percolateListen;

  /// No description provided for @percolateDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get percolateDownload;

  /// No description provided for @percolateRemoveDownload.
  ///
  /// In en, this message translates to:
  /// **'Remove download'**
  String get percolateRemoveDownload;

  /// No description provided for @percolateRead.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get percolateRead;

  /// No description provided for @percolateReviews.
  ///
  /// In en, this message translates to:
  /// **'Reviews'**
  String get percolateReviews;

  /// No description provided for @percolateNothingToOpen.
  ///
  /// In en, this message translates to:
  /// **'Nothing here can be opened in the app yet.'**
  String get percolateNothingToOpen;

  /// No description provided for @percolateTwoFactor.
  ///
  /// In en, this message translates to:
  /// **'Enter the code from your authenticator app'**
  String get percolateTwoFactor;

  /// No description provided for @percolateLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get percolateLibrary;

  /// No description provided for @percolateTogether.
  ///
  /// In en, this message translates to:
  /// **'Together'**
  String get percolateTogether;

  /// No description provided for @percolateFriends.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get percolateFriends;

  /// No description provided for @percolateCircles.
  ///
  /// In en, this message translates to:
  /// **'Circles'**
  String get percolateCircles;

  /// No description provided for @percolateWishes.
  ///
  /// In en, this message translates to:
  /// **'Wish list'**
  String get percolateWishes;

  /// No description provided for @percolateAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get percolateAdd;

  /// No description provided for @percolateFindFriend.
  ///
  /// In en, this message translates to:
  /// **'Add a friend by username'**
  String get percolateFindFriend;

  /// No description provided for @percolateRequestMaybe.
  ///
  /// In en, this message translates to:
  /// **'If someone has that username, they’ll get your request.'**
  String get percolateRequestMaybe;

  /// No description provided for @percolateRequestSent.
  ///
  /// In en, this message translates to:
  /// **'Request sent.'**
  String get percolateRequestSent;

  /// No description provided for @percolateAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get percolateAccept;

  /// No description provided for @percolateDecline.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get percolateDecline;

  /// No description provided for @percolateWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for their answer'**
  String get percolateWaiting;

  /// No description provided for @percolateWantsFriend.
  ///
  /// In en, this message translates to:
  /// **'Wants to be friends'**
  String get percolateWantsFriend;

  /// No description provided for @percolateNoFriends.
  ///
  /// In en, this message translates to:
  /// **'No friends yet.'**
  String get percolateNoFriends;

  /// No description provided for @percolateDiscoverable.
  ///
  /// In en, this message translates to:
  /// **'Let others find me by username'**
  String get percolateDiscoverable;

  /// No description provided for @percolateNewCircle.
  ///
  /// In en, this message translates to:
  /// **'New circle'**
  String get percolateNewCircle;

  /// No description provided for @percolateCircleName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get percolateCircleName;

  /// No description provided for @percolateOpenCircle.
  ///
  /// In en, this message translates to:
  /// **'Anyone on this server can join'**
  String get percolateOpenCircle;

  /// No description provided for @percolateJoin.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get percolateJoin;

  /// No description provided for @percolateJoinByCode.
  ///
  /// In en, this message translates to:
  /// **'Join with an invite code'**
  String get percolateJoinByCode;

  /// No description provided for @percolateLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get percolateLeave;

  /// No description provided for @percolateDeleteCircle.
  ///
  /// In en, this message translates to:
  /// **'Delete circle'**
  String get percolateDeleteCircle;

  /// No description provided for @percolateInviteCode.
  ///
  /// In en, this message translates to:
  /// **'Make an invite code'**
  String get percolateInviteCode;

  /// No description provided for @percolatePost.
  ///
  /// In en, this message translates to:
  /// **'Write a post'**
  String get percolatePost;

  /// No description provided for @percolateInviteFriends.
  ///
  /// In en, this message translates to:
  /// **'Invite friends'**
  String get percolateInviteFriends;

  /// No description provided for @percolateNoFriendsToInvite.
  ///
  /// In en, this message translates to:
  /// **'Add friends first, or give someone an invite code.'**
  String get percolateNoFriendsToInvite;

  /// No description provided for @percolateAlreadyIn.
  ///
  /// In en, this message translates to:
  /// **'Already in'**
  String get percolateAlreadyIn;

  /// No description provided for @percolateAlreadyAsked.
  ///
  /// In en, this message translates to:
  /// **'Invited, waiting for an answer'**
  String get percolateAlreadyAsked;

  /// No description provided for @percolateSendInvites.
  ///
  /// In en, this message translates to:
  /// **'Send invites'**
  String get percolateSendInvites;

  /// No description provided for @percolateInvitesSent.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No new invites} =1{Invite sent} other{{count} invites sent}}'**
  String percolateInvitesSent(int count);

  /// No description provided for @percolateInviteCodeBody.
  ///
  /// In en, this message translates to:
  /// **'For someone who isn’t your friend here yet'**
  String get percolateInviteCodeBody;

  /// No description provided for @percolateCircleAsk.
  ///
  /// In en, this message translates to:
  /// **'{name} invited you to join {circle}'**
  String percolateCircleAsk(String name, String circle);

  /// No description provided for @percolateDeclineInvite.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get percolateDeclineInvite;

  /// No description provided for @percolateNoticeJoined.
  ///
  /// In en, this message translates to:
  /// **'{name} joined {circle}'**
  String percolateNoticeJoined(String name, String circle);

  /// No description provided for @percolateAlertCircles.
  ///
  /// In en, this message translates to:
  /// **'Circle invites and new members'**
  String get percolateAlertCircles;

  /// No description provided for @percolateNoPosts.
  ///
  /// In en, this message translates to:
  /// **'No posts yet.'**
  String get percolateNoPosts;

  /// No description provided for @percolateRemove.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get percolateRemove;

  /// No description provided for @percolateNoReviews.
  ///
  /// In en, this message translates to:
  /// **'No reviews yet.'**
  String get percolateNoReviews;

  /// No description provided for @percolateRating.
  ///
  /// In en, this message translates to:
  /// **'Rating: {stars}'**
  String percolateRating(String stars);

  /// No description provided for @percolateReviewText.
  ///
  /// In en, this message translates to:
  /// **'What did you think?'**
  String get percolateReviewText;

  /// No description provided for @percolateSpoiler.
  ///
  /// In en, this message translates to:
  /// **'Contains spoilers'**
  String get percolateSpoiler;

  /// No description provided for @percolateFriendsOnly.
  ///
  /// In en, this message translates to:
  /// **'Friends only'**
  String get percolateFriendsOnly;

  /// No description provided for @percolateSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get percolateSave;

  /// No description provided for @percolateNoWishes.
  ///
  /// In en, this message translates to:
  /// **'Nothing on the list yet.'**
  String get percolateNoWishes;

  /// No description provided for @percolateWishTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get percolateWishTitle;

  /// No description provided for @percolateWishAuthor.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get percolateWishAuthor;

  /// No description provided for @percolateShareWish.
  ///
  /// In en, this message translates to:
  /// **'Let friends see it'**
  String get percolateShareWish;

  /// No description provided for @percolateAudiobook.
  ///
  /// In en, this message translates to:
  /// **'Audiobook'**
  String get percolateAudiobook;

  /// No description provided for @percolateEbook.
  ///
  /// In en, this message translates to:
  /// **'Ebook'**
  String get percolateEbook;

  /// No description provided for @percolatePrint.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get percolatePrint;

  /// No description provided for @percolateComic.
  ///
  /// In en, this message translates to:
  /// **'Comic'**
  String get percolateComic;

  /// No description provided for @percolateGot.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get percolateGot;

  /// No description provided for @percolateShareBooks.
  ///
  /// In en, this message translates to:
  /// **'Share all my books'**
  String get percolateShareBooks;

  /// No description provided for @bookmarkAdded.
  ///
  /// In en, this message translates to:
  /// **'Bookmark added'**
  String get bookmarkAdded;

  /// No description provided for @percolateListenTogether.
  ///
  /// In en, this message translates to:
  /// **'Listen together'**
  String get percolateListenTogether;

  /// No description provided for @percolateOnlyIControl.
  ///
  /// In en, this message translates to:
  /// **'Only I can pause and skip'**
  String get percolateOnlyIControl;

  /// No description provided for @percolateStartTogether.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get percolateStartTogether;

  /// No description provided for @percolateTogetherNow.
  ///
  /// In en, this message translates to:
  /// **'Listening together'**
  String get percolateTogetherNow;

  /// No description provided for @percolateInvited.
  ///
  /// In en, this message translates to:
  /// **'{name} (invited)'**
  String percolateInvited(String name);

  /// No description provided for @percolateInviteListen.
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get percolateInviteListen;

  /// No description provided for @percolateMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get percolateMessage;

  /// No description provided for @percolateEndTogether.
  ///
  /// In en, this message translates to:
  /// **'End for everyone'**
  String get percolateEndTogether;

  /// No description provided for @percolateInvitedYou.
  ///
  /// In en, this message translates to:
  /// **'{name} invited you to listen'**
  String percolateInvitedYou(String name);

  /// No description provided for @percolateNotYourBook.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have this book.'**
  String get percolateNotYourBook;

  /// No description provided for @percolateReadTogether.
  ///
  /// In en, this message translates to:
  /// **'Read together'**
  String get percolateReadTogether;

  /// No description provided for @percolateReadInvite.
  ///
  /// In en, this message translates to:
  /// **'Invited you to read together'**
  String get percolateReadInvite;

  /// No description provided for @percolatePercent.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String percolatePercent(int percent);

  /// No description provided for @percolatePickBook.
  ///
  /// In en, this message translates to:
  /// **'Choose a book for this circle'**
  String get percolatePickBook;

  /// No description provided for @percolateCheckpointName.
  ///
  /// In en, this message translates to:
  /// **'Checkpoint name'**
  String get percolateCheckpointName;

  /// No description provided for @percolateCheckpointAt.
  ///
  /// In en, this message translates to:
  /// **'How far in, from 0 to 100'**
  String get percolateCheckpointAt;

  /// No description provided for @percolateHideUntil.
  ///
  /// In en, this message translates to:
  /// **'Hide until readers reach my place'**
  String get percolateHideUntil;

  /// No description provided for @percolateNotices.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get percolateNotices;

  /// No description provided for @percolateNoNotices.
  ///
  /// In en, this message translates to:
  /// **'Nothing new.'**
  String get percolateNoNotices;

  /// No description provided for @percolateNoticeFriendRequest.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to be friends'**
  String percolateNoticeFriendRequest(String name);

  /// No description provided for @percolateNoticeFriendAccepted.
  ///
  /// In en, this message translates to:
  /// **'{name} accepted your friend request'**
  String percolateNoticeFriendAccepted(String name);

  /// No description provided for @percolateNoticeTandem.
  ///
  /// In en, this message translates to:
  /// **'{name} invited you to read {title} together'**
  String percolateNoticeTandem(String name, String title);

  /// No description provided for @percolateNoticeCheckpoint.
  ///
  /// In en, this message translates to:
  /// **'New checkpoint in {circle}: {label}'**
  String percolateNoticeCheckpoint(String circle, String label);

  /// No description provided for @percolateNoticeAnnounced.
  ///
  /// In en, this message translates to:
  /// **'Announced: {title}'**
  String percolateNoticeAnnounced(String title);

  /// No description provided for @percolateNoticeOut.
  ///
  /// In en, this message translates to:
  /// **'Out now: {title}'**
  String percolateNoticeOut(String title);

  /// No description provided for @percolateNoticeWish.
  ///
  /// In en, this message translates to:
  /// **'From your wish list: {title} is here'**
  String percolateNoticeWish(String title);

  /// No description provided for @percolateNoticeServerDown.
  ///
  /// In en, this message translates to:
  /// **'The server has stopped answering'**
  String get percolateNoticeServerDown;

  /// No description provided for @percolateStayHere.
  ///
  /// In en, this message translates to:
  /// **'Stay where I was'**
  String get percolateStayHere;

  /// No description provided for @percolateJumpThere.
  ///
  /// In en, this message translates to:
  /// **'Jump there'**
  String get percolateJumpThere;

  /// No description provided for @percolateContinueFromReading.
  ///
  /// In en, this message translates to:
  /// **'You\'ve read to {percent}% since you last listened. Start listening from there?'**
  String percolateContinueFromReading(int percent);

  /// No description provided for @percolateContinueFromListening.
  ///
  /// In en, this message translates to:
  /// **'You\'ve listened to {percent}% since you last read. Start reading from there?'**
  String percolateContinueFromListening(int percent);

  /// No description provided for @percolateKindle.
  ///
  /// In en, this message translates to:
  /// **'Save a copy for Kindle'**
  String get percolateKindle;

  /// No description provided for @percolateKindleSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved. Open it with the Kindle app, or upload it at amazon.com/sendtokindle.'**
  String get percolateKindleSaved;

  /// No description provided for @percolateStats.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get percolateStats;

  /// No description provided for @percolateHoursThisYear.
  ///
  /// In en, this message translates to:
  /// **'Time spent reading this year'**
  String get percolateHoursThisYear;

  /// No description provided for @percolateHoursAllTime.
  ///
  /// In en, this message translates to:
  /// **'Time spent reading all time'**
  String get percolateHoursAllTime;

  /// No description provided for @percolateStreak.
  ///
  /// In en, this message translates to:
  /// **'Days in a row'**
  String get percolateStreak;

  /// No description provided for @percolateFinishedThisYear.
  ///
  /// In en, this message translates to:
  /// **'Books finished this year'**
  String get percolateFinishedThisYear;

  /// No description provided for @percolateGoal.
  ///
  /// In en, this message translates to:
  /// **'{done} of {goal} books'**
  String percolateGoal(int done, int goal);

  /// No description provided for @percolateSetGoal.
  ///
  /// In en, this message translates to:
  /// **'Set a goal for this year'**
  String get percolateSetGoal;

  /// No description provided for @percolateGoalQuestion.
  ///
  /// In en, this message translates to:
  /// **'Books to finish this year'**
  String get percolateGoalQuestion;

  /// No description provided for @percolateReadElsewhere.
  ///
  /// In en, this message translates to:
  /// **'I\'ve read some on paper'**
  String get percolateReadElsewhere;

  /// No description provided for @percolateReport.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get percolateReport;

  /// No description provided for @percolateReportWhy.
  ///
  /// In en, this message translates to:
  /// **'What\'s wrong with it?'**
  String get percolateReportWhy;

  /// No description provided for @percolateReported.
  ///
  /// In en, this message translates to:
  /// **'Reported. Thank you.'**
  String get percolateReported;

  /// No description provided for @percolateBlock.
  ///
  /// In en, this message translates to:
  /// **'Block {name}'**
  String percolateBlock(String name);

  /// No description provided for @percolateBlockBody.
  ///
  /// In en, this message translates to:
  /// **'You won\'t see each other\'s posts or anything shared, and your friendship ends.'**
  String get percolateBlockBody;

  /// No description provided for @percolateBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get percolateBlocked;

  /// No description provided for @percolateBlockedPerson.
  ///
  /// In en, this message translates to:
  /// **'Someone'**
  String get percolateBlockedPerson;

  /// No description provided for @percolateUnblock.
  ///
  /// In en, this message translates to:
  /// **'Unblock'**
  String get percolateUnblock;

  /// No description provided for @percolateLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get percolateLoading;

  /// No description provided for @percolateAlerts.
  ///
  /// In en, this message translates to:
  /// **'Notification settings'**
  String get percolateAlerts;

  /// No description provided for @percolateAlertFriends.
  ///
  /// In en, this message translates to:
  /// **'Friend requests and replies'**
  String get percolateAlertFriends;

  /// No description provided for @percolateAlertJams.
  ///
  /// In en, this message translates to:
  /// **'Invitations to listen together'**
  String get percolateAlertJams;

  /// No description provided for @percolateAlertTandem.
  ///
  /// In en, this message translates to:
  /// **'Invitations to read together'**
  String get percolateAlertTandem;

  /// No description provided for @percolateAlertCheckpoints.
  ///
  /// In en, this message translates to:
  /// **'New checkpoints in your circles'**
  String get percolateAlertCheckpoints;

  /// No description provided for @percolateAlertWishes.
  ///
  /// In en, this message translates to:
  /// **'Books you wished for arrive'**
  String get percolateAlertWishes;

  /// No description provided for @percolateAlertReleases.
  ///
  /// In en, this message translates to:
  /// **'Releases you are waiting for'**
  String get percolateAlertReleases;

  /// No description provided for @percolateAlertRatings.
  ///
  /// In en, this message translates to:
  /// **'Rating suggestions for your books'**
  String get percolateAlertRatings;

  /// No description provided for @percolateAlertServer.
  ///
  /// In en, this message translates to:
  /// **'Your server stops answering'**
  String get percolateAlertServer;

  /// No description provided for @percolateAlertsBlocked.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications for Steeped in your phone\'s settings first.'**
  String get percolateAlertsBlocked;

  /// No description provided for @percolateAlertsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This copy of Steeped can\'t receive notifications.'**
  String get percolateAlertsUnavailable;

  /// No description provided for @percolatePrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy and data'**
  String get percolatePrivacy;

  /// No description provided for @percolateYourName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get percolateYourName;

  /// No description provided for @percolateAllowRequests.
  ///
  /// In en, this message translates to:
  /// **'Let people send me friend requests'**
  String get percolateAllowRequests;

  /// No description provided for @percolateYourData.
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get percolateYourData;

  /// No description provided for @percolateExport.
  ///
  /// In en, this message translates to:
  /// **'Export my data'**
  String get percolateExport;

  /// No description provided for @percolateExportBody.
  ///
  /// In en, this message translates to:
  /// **'Save a copy of everything the server keeps about you.'**
  String get percolateExportBody;

  /// No description provided for @percolateExported.
  ///
  /// In en, this message translates to:
  /// **'Your data was saved.'**
  String get percolateExported;

  /// No description provided for @percolateErase.
  ///
  /// In en, this message translates to:
  /// **'Erase listening history'**
  String get percolateErase;

  /// No description provided for @percolateEraseBody.
  ///
  /// In en, this message translates to:
  /// **'Removes your places, listening time and stats. Books, notes and reviews stay.'**
  String get percolateEraseBody;

  /// No description provided for @percolateEraseConfirm.
  ///
  /// In en, this message translates to:
  /// **'Your places in every book and your listening stats are removed for good.'**
  String get percolateEraseConfirm;

  /// No description provided for @percolateEraseAction.
  ///
  /// In en, this message translates to:
  /// **'Erase'**
  String get percolateEraseAction;

  /// No description provided for @percolateErased.
  ///
  /// In en, this message translates to:
  /// **'Your history was erased.'**
  String get percolateErased;

  /// No description provided for @percolateBeforeLeaving.
  ///
  /// In en, this message translates to:
  /// **'Before you leave'**
  String get percolateBeforeLeaving;

  /// No description provided for @percolateOfferBooks.
  ///
  /// In en, this message translates to:
  /// **'Offer my books to the admin'**
  String get percolateOfferBooks;

  /// No description provided for @percolateOfferBooksBody.
  ///
  /// In en, this message translates to:
  /// **'Books the admin accepts stay on the server when you delete your account.'**
  String get percolateOfferBooksBody;

  /// No description provided for @percolateOfferedCount.
  ///
  /// In en, this message translates to:
  /// **'{offered} of {total} offered. Any not accepted are deleted with your account.'**
  String percolateOfferedCount(int offered, int total);

  /// No description provided for @percolateCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get percolateCopied;

  /// No description provided for @percolateSecurity.
  ///
  /// In en, this message translates to:
  /// **'Two-step sign-in'**
  String get percolateSecurity;

  /// No description provided for @percolateRecoveryKeep.
  ///
  /// In en, this message translates to:
  /// **'Save these codes somewhere safe. Each works once if you lose your authenticator, and they won\'t be shown again.'**
  String get percolateRecoveryKeep;

  /// No description provided for @percolateCopyCodes.
  ///
  /// In en, this message translates to:
  /// **'Copy codes'**
  String get percolateCopyCodes;

  /// No description provided for @percolateSavedCodes.
  ///
  /// In en, this message translates to:
  /// **'I\'ve saved them'**
  String get percolateSavedCodes;

  /// No description provided for @percolateTwoFactorOff.
  ///
  /// In en, this message translates to:
  /// **'Two-step sign-in is off. Turn it on to need a code from an authenticator app when you sign in. Admins and guardians need it.'**
  String get percolateTwoFactorOff;

  /// No description provided for @percolateTwoFactorOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on two-step sign-in'**
  String get percolateTwoFactorOn;

  /// No description provided for @percolateAuthenticatorSteps.
  ///
  /// In en, this message translates to:
  /// **'Scan this code with your authenticator app, or copy the key into it, then enter the code it shows.'**
  String get percolateAuthenticatorSteps;

  /// No description provided for @percolateCopyKey.
  ///
  /// In en, this message translates to:
  /// **'Copy key'**
  String get percolateCopyKey;

  /// No description provided for @percolateTwoFactorIsOn.
  ///
  /// In en, this message translates to:
  /// **'Two-step sign-in is on.'**
  String get percolateTwoFactorIsOn;

  /// No description provided for @percolateNewCodes.
  ///
  /// In en, this message translates to:
  /// **'Make new recovery codes'**
  String get percolateNewCodes;

  /// No description provided for @percolateTwoFactorOff2.
  ///
  /// In en, this message translates to:
  /// **'Turn off two-step sign-in'**
  String get percolateTwoFactorOff2;

  /// No description provided for @percolateTwoFactorOffBody.
  ///
  /// In en, this message translates to:
  /// **'Signing in will only need an emailed code.'**
  String get percolateTwoFactorOffBody;

  /// No description provided for @percolateUseRecovery.
  ///
  /// In en, this message translates to:
  /// **'Use a recovery code'**
  String get percolateUseRecovery;

  /// No description provided for @percolateRecoveryCode.
  ///
  /// In en, this message translates to:
  /// **'Recovery code'**
  String get percolateRecoveryCode;

  /// No description provided for @percolateRecoveryUsed.
  ///
  /// In en, this message translates to:
  /// **'Two-step sign-in was removed. Set it up again when you can.'**
  String get percolateRecoveryUsed;

  /// No description provided for @percolateInvites.
  ///
  /// In en, this message translates to:
  /// **'Invite people'**
  String get percolateInvites;

  /// No description provided for @percolateInviteAnyone.
  ///
  /// In en, this message translates to:
  /// **'You can invite anyone.'**
  String get percolateInviteAnyone;

  /// No description provided for @percolateInvitesLeft.
  ///
  /// In en, this message translates to:
  /// **'Invites you have left: {count}'**
  String percolateInvitesLeft(int count);

  /// No description provided for @percolateNoInvitesLeft.
  ///
  /// In en, this message translates to:
  /// **'You have no invites left. Ask your admin for more.'**
  String get percolateNoInvitesLeft;

  /// No description provided for @percolateInviteLasts.
  ///
  /// In en, this message translates to:
  /// **'Each code works once and lasts 7 days.'**
  String get percolateInviteLasts;

  /// No description provided for @percolateMakeInvite.
  ///
  /// In en, this message translates to:
  /// **'Make an invite'**
  String get percolateMakeInvite;

  /// No description provided for @percolateInviteReady.
  ///
  /// In en, this message translates to:
  /// **'Send them this'**
  String get percolateInviteReady;

  /// No description provided for @percolateInviteMessage.
  ///
  /// In en, this message translates to:
  /// **'Join me on Percolate. In Steeped, use the server {server} and the invite code {code}'**
  String percolateInviteMessage(String server, String code);

  /// No description provided for @percolateCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get percolateCopy;

  /// No description provided for @percolateDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get percolateDone;

  /// No description provided for @percolateInviteUsed.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get percolateInviteUsed;

  /// No description provided for @percolateInviteCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get percolateInviteCancelled;

  /// No description provided for @percolateInviteExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get percolateInviteExpired;

  /// No description provided for @percolateInviteOpen.
  ///
  /// In en, this message translates to:
  /// **'Waiting, works until {date}'**
  String percolateInviteOpen(String date);

  /// No description provided for @percolateSharing.
  ///
  /// In en, this message translates to:
  /// **'Sharing'**
  String get percolateSharing;

  /// No description provided for @percolateNoSharing.
  ///
  /// In en, this message translates to:
  /// **'Your admin hasn\'t turned on sharing for you. You can still block people from a book.'**
  String get percolateNoSharing;

  /// No description provided for @percolateGroups.
  ///
  /// In en, this message translates to:
  /// **'Groups'**
  String get percolateGroups;

  /// No description provided for @percolatePeopleCount.
  ///
  /// In en, this message translates to:
  /// **'People: {count}'**
  String percolatePeopleCount(int count);

  /// No description provided for @percolateNewGroup.
  ///
  /// In en, this message translates to:
  /// **'New group'**
  String get percolateNewGroup;

  /// No description provided for @percolateName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get percolateName;

  /// No description provided for @percolateCollections.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get percolateCollections;

  /// No description provided for @percolateBooksCount.
  ///
  /// In en, this message translates to:
  /// **'Books: {count}'**
  String percolateBooksCount(int count);

  /// No description provided for @percolateNewCollection.
  ///
  /// In en, this message translates to:
  /// **'New collection'**
  String get percolateNewCollection;

  /// No description provided for @percolateRemoveGroup.
  ///
  /// In en, this message translates to:
  /// **'Delete group'**
  String get percolateRemoveGroup;

  /// No description provided for @percolateRemoveGroupBody.
  ///
  /// In en, this message translates to:
  /// **'Books shared with this group stop being shared with its members.'**
  String get percolateRemoveGroupBody;

  /// No description provided for @percolateSharedWith.
  ///
  /// In en, this message translates to:
  /// **'Shared with'**
  String get percolateSharedWith;

  /// No description provided for @percolateBooksHeading.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get percolateBooksHeading;

  /// No description provided for @percolateNoOwnBooks.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t uploaded any books.'**
  String get percolateNoOwnBooks;

  /// No description provided for @percolateRemoveCollection.
  ///
  /// In en, this message translates to:
  /// **'Delete collection'**
  String get percolateRemoveCollection;

  /// No description provided for @percolateRemoveCollectionBody.
  ///
  /// In en, this message translates to:
  /// **'Your books stay. People lose the access this collection gave them.'**
  String get percolateRemoveCollectionBody;

  /// No description provided for @percolateWhoCanSee.
  ///
  /// In en, this message translates to:
  /// **'Who can see this'**
  String get percolateWhoCanSee;

  /// No description provided for @percolateAllowed.
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get percolateAllowed;

  /// No description provided for @percolateAsUsual.
  ///
  /// In en, this message translates to:
  /// **'As usual'**
  String get percolateAsUsual;

  /// No description provided for @percolateReleases.
  ///
  /// In en, this message translates to:
  /// **'New releases'**
  String get percolateReleases;

  /// No description provided for @percolateComingOut.
  ///
  /// In en, this message translates to:
  /// **'Coming out'**
  String get percolateComingOut;

  /// No description provided for @percolateNoReleases.
  ///
  /// In en, this message translates to:
  /// **'Nothing announced for what you follow.'**
  String get percolateNoReleases;

  /// No description provided for @percolateDateUnknown.
  ///
  /// In en, this message translates to:
  /// **'Date not announced'**
  String get percolateDateUnknown;

  /// No description provided for @percolateFollowing.
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get percolateFollowing;

  /// No description provided for @percolateNotFollowing.
  ///
  /// In en, this message translates to:
  /// **'Open a book to follow its author or series.'**
  String get percolateNotFollowing;

  /// No description provided for @percolateNoneToFollow.
  ///
  /// In en, this message translates to:
  /// **'This book has no author or series to follow.'**
  String get percolateNoneToFollow;

  /// No description provided for @percolateUnfollow.
  ///
  /// In en, this message translates to:
  /// **'Unfollow'**
  String get percolateUnfollow;

  /// No description provided for @percolateMostWanted.
  ///
  /// In en, this message translates to:
  /// **'Most wanted'**
  String get percolateMostWanted;

  /// No description provided for @percolateNothingWanted.
  ///
  /// In en, this message translates to:
  /// **'Nobody has shared a wish list with everyone yet.'**
  String get percolateNothingWanted;

  /// No description provided for @percolateAboutBook.
  ///
  /// In en, this message translates to:
  /// **'About this book'**
  String get percolateAboutBook;

  /// No description provided for @percolateNoRatings.
  ///
  /// In en, this message translates to:
  /// **'No ratings yet.'**
  String get percolateNoRatings;

  /// No description provided for @percolateMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get percolateMembers;

  /// No description provided for @percolateNewReleases.
  ///
  /// In en, this message translates to:
  /// **'New releases by this author'**
  String get percolateNewReleases;

  /// No description provided for @percolateFollow.
  ///
  /// In en, this message translates to:
  /// **'Follow {name}'**
  String percolateFollow(String name);

  /// No description provided for @percolateShareProgress.
  ///
  /// In en, this message translates to:
  /// **'Show my place to'**
  String get percolateShareProgress;

  /// No description provided for @percolateEditDetails.
  ///
  /// In en, this message translates to:
  /// **'Edit details'**
  String get percolateEditDetails;

  /// No description provided for @percolateKindleAllowed.
  ///
  /// In en, this message translates to:
  /// **'Others may send it to Kindle'**
  String get percolateKindleAllowed;

  /// No description provided for @percolateDeleteBook.
  ///
  /// In en, this message translates to:
  /// **'Delete book'**
  String get percolateDeleteBook;

  /// No description provided for @percolateDeleteBookBody.
  ///
  /// In en, this message translates to:
  /// **'It\'s hidden now and removed for good after 30 days.'**
  String get percolateDeleteBookBody;

  /// No description provided for @percolateDeletedBooks.
  ///
  /// In en, this message translates to:
  /// **'Deleted books'**
  String get percolateDeletedBooks;

  /// No description provided for @percolateDeletedKept.
  ///
  /// In en, this message translates to:
  /// **'Deleted books are kept for 30 days.'**
  String get percolateDeletedKept;

  /// No description provided for @percolateNoDeleted.
  ///
  /// In en, this message translates to:
  /// **'Nothing deleted.'**
  String get percolateNoDeleted;

  /// No description provided for @percolateRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get percolateRestore;

  /// No description provided for @percolateAge.
  ///
  /// In en, this message translates to:
  /// **'Ages {age} and up'**
  String percolateAge(int age);

  /// No description provided for @percolateNoWarnings.
  ///
  /// In en, this message translates to:
  /// **'No content warnings added.'**
  String get percolateNoWarnings;

  /// No description provided for @percolateSuggested.
  ///
  /// In en, this message translates to:
  /// **'A reader suggests: {what}'**
  String percolateSuggested(String what);

  /// No description provided for @percolateSuggest.
  ///
  /// In en, this message translates to:
  /// **'Suggest a warning or spice level'**
  String get percolateSuggest;

  /// No description provided for @percolateSuggestionSent.
  ///
  /// In en, this message translates to:
  /// **'Sent to the book\'s owner.'**
  String get percolateSuggestionSent;

  /// No description provided for @percolateScopeMe.
  ///
  /// In en, this message translates to:
  /// **'Only me'**
  String get percolateScopeMe;

  /// No description provided for @percolateScopeFriends.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get percolateScopeFriends;

  /// No description provided for @percolateScopeEveryone.
  ///
  /// In en, this message translates to:
  /// **'Everyone'**
  String get percolateScopeEveryone;

  /// No description provided for @percolateShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get percolateShare;

  /// No description provided for @percolateCheckDetails.
  ///
  /// In en, this message translates to:
  /// **'A title is needed, and the age must be from 0 to 18.'**
  String get percolateCheckDetails;

  /// No description provided for @percolateTitleField.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get percolateTitleField;

  /// No description provided for @percolateSubtitleField.
  ///
  /// In en, this message translates to:
  /// **'Subtitle'**
  String get percolateSubtitleField;

  /// No description provided for @percolateDescriptionField.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get percolateDescriptionField;

  /// No description provided for @percolateLanguageField.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get percolateLanguageField;

  /// No description provided for @percolateAudienceField.
  ///
  /// In en, this message translates to:
  /// **'Audience'**
  String get percolateAudienceField;

  /// No description provided for @percolateSpiceField.
  ///
  /// In en, this message translates to:
  /// **'Spice'**
  String get percolateSpiceField;

  /// No description provided for @percolateAgeField.
  ///
  /// In en, this message translates to:
  /// **'Youngest age (leave empty to work it out)'**
  String get percolateAgeField;

  /// No description provided for @percolateTagsField.
  ///
  /// In en, this message translates to:
  /// **'Tags, separated by commas'**
  String get percolateTagsField;

  /// No description provided for @percolateWarnings.
  ///
  /// In en, this message translates to:
  /// **'Content warnings'**
  String get percolateWarnings;

  /// No description provided for @percolateNotSaid.
  ///
  /// In en, this message translates to:
  /// **'Not said'**
  String get percolateNotSaid;

  /// No description provided for @percolateSpice0.
  ///
  /// In en, this message translates to:
  /// **'No spice'**
  String get percolateSpice0;

  /// No description provided for @percolateSpice1.
  ///
  /// In en, this message translates to:
  /// **'Spice 1: kissing'**
  String get percolateSpice1;

  /// No description provided for @percolateSpice2.
  ///
  /// In en, this message translates to:
  /// **'Spice 2: closed door'**
  String get percolateSpice2;

  /// No description provided for @percolateSpice3.
  ///
  /// In en, this message translates to:
  /// **'Spice 3: some open door'**
  String get percolateSpice3;

  /// No description provided for @percolateSpice4.
  ///
  /// In en, this message translates to:
  /// **'Spice 4: explicit'**
  String get percolateSpice4;

  /// No description provided for @percolateSpice5.
  ///
  /// In en, this message translates to:
  /// **'Spice 5: very explicit'**
  String get percolateSpice5;

  /// No description provided for @percolateAudienceChildren.
  ///
  /// In en, this message translates to:
  /// **'Children'**
  String get percolateAudienceChildren;

  /// No description provided for @percolateAudienceMiddle.
  ///
  /// In en, this message translates to:
  /// **'Middle grade'**
  String get percolateAudienceMiddle;

  /// No description provided for @percolateAudienceYoung.
  ///
  /// In en, this message translates to:
  /// **'Young adult'**
  String get percolateAudienceYoung;

  /// No description provided for @percolateAudienceNew.
  ///
  /// In en, this message translates to:
  /// **'New adult'**
  String get percolateAudienceNew;

  /// No description provided for @percolateAudienceAdult.
  ///
  /// In en, this message translates to:
  /// **'Adult'**
  String get percolateAudienceAdult;

  /// No description provided for @percolateHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get percolateHome;

  /// No description provided for @percolateDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get percolateDownloaded;

  /// No description provided for @percolateSeries.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get percolateSeries;

  /// No description provided for @percolateAuthors.
  ///
  /// In en, this message translates to:
  /// **'Authors'**
  String get percolateAuthors;

  /// No description provided for @percolateContinue.
  ///
  /// In en, this message translates to:
  /// **'Also in progress'**
  String get percolateContinue;

  /// No description provided for @percolateNewForYou.
  ///
  /// In en, this message translates to:
  /// **'New for you'**
  String get percolateNewForYou;

  /// No description provided for @percolateRecentlyAdded.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get percolateRecentlyAdded;

  /// No description provided for @percolateFriendsReading.
  ///
  /// In en, this message translates to:
  /// **'Friends are reading'**
  String get percolateFriendsReading;

  /// No description provided for @percolateArrange.
  ///
  /// In en, this message translates to:
  /// **'Edit Home'**
  String get percolateArrange;

  /// No description provided for @percolateMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get percolateMoveUp;

  /// No description provided for @percolateMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get percolateMoveDown;

  /// No description provided for @percolateShelves.
  ///
  /// In en, this message translates to:
  /// **'Shelves'**
  String get percolateShelves;

  /// No description provided for @percolateDismiss.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get percolateDismiss;

  /// No description provided for @percolateReadShelf.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get percolateReadShelf;

  /// No description provided for @percolateShelvesHint.
  ///
  /// In en, this message translates to:
  /// **'Shelves are your own playlists, or groups of books put together any way you like.'**
  String get percolateShelvesHint;

  /// No description provided for @percolateShelfIcon.
  ///
  /// In en, this message translates to:
  /// **'Choose an icon'**
  String get percolateShelfIcon;

  /// No description provided for @percolateChangeIcon.
  ///
  /// In en, this message translates to:
  /// **'Change icon'**
  String get percolateChangeIcon;

  /// No description provided for @percolateShelfIconName.
  ///
  /// In en, this message translates to:
  /// **'{icon, select, bookmark{Bookmark} favorite{Heart} star{Star} fire{Flame} rocket{Rocket} moon{Moon} book{Book} stories{Open book} headphones{Headphones} music{Music} mic{Microphone} radio{Radio} other{Shelf}}'**
  String percolateShelfIconName(String icon);

  /// No description provided for @percolateReadShelfEmpty.
  ///
  /// In en, this message translates to:
  /// **'Books you finish show up here.'**
  String get percolateReadShelfEmpty;

  /// No description provided for @percolateNewShelf.
  ///
  /// In en, this message translates to:
  /// **'New shelf'**
  String get percolateNewShelf;

  /// No description provided for @percolateNothingShared.
  ///
  /// In en, this message translates to:
  /// **'Nothing shared with you yet.'**
  String get percolateNothingShared;

  /// No description provided for @percolateUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get percolateUpload;

  /// No description provided for @percolateWrongType.
  ///
  /// In en, this message translates to:
  /// **'Choose an M4B, M4A, MP3, FLAC, EPUB, PDF, CBZ or CBR file.'**
  String get percolateWrongType;

  /// No description provided for @percolateUploadStopped.
  ///
  /// In en, this message translates to:
  /// **'What was sent is kept. Try again to carry on.'**
  String get percolateUploadStopped;

  /// No description provided for @percolateNoUpload.
  ///
  /// In en, this message translates to:
  /// **'Your admin hasn\'t turned on uploading for you.'**
  String get percolateNoUpload;

  /// No description provided for @percolateStorageUsed.
  ///
  /// In en, this message translates to:
  /// **'{used} used'**
  String percolateStorageUsed(String used);

  /// No description provided for @percolateStorageOf.
  ///
  /// In en, this message translates to:
  /// **'{used} of {limit} used'**
  String percolateStorageOf(String used, String limit);

  /// No description provided for @percolateChooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose a file'**
  String get percolateChooseFile;

  /// No description provided for @percolateTitleOptional.
  ///
  /// In en, this message translates to:
  /// **'Title (from the file name if empty)'**
  String get percolateTitleOptional;

  /// No description provided for @percolateUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading'**
  String get percolateUploading;

  /// No description provided for @percolateCarryOnUpload.
  ///
  /// In en, this message translates to:
  /// **'Carry on uploading'**
  String get percolateCarryOnUpload;

  /// No description provided for @percolateUploadPrivate.
  ///
  /// In en, this message translates to:
  /// **'A new book is visible only to you until you share it.'**
  String get percolateUploadPrivate;

  /// No description provided for @percolateGuardian.
  ///
  /// In en, this message translates to:
  /// **'Children'**
  String get percolateGuardian;

  /// No description provided for @percolateNoChildren.
  ///
  /// In en, this message translates to:
  /// **'You don\'t look after any child accounts. Your admin creates them.'**
  String get percolateNoChildren;

  /// No description provided for @percolateGuardianNeedsFactor.
  ///
  /// In en, this message translates to:
  /// **'Turn on two-step sign-in and sign in with it to change limits.'**
  String get percolateGuardianNeedsFactor;

  /// No description provided for @percolateOldestAge.
  ///
  /// In en, this message translates to:
  /// **'Books up to age'**
  String get percolateOldestAge;

  /// No description provided for @percolateNoAgeLimit.
  ///
  /// In en, this message translates to:
  /// **'No age limit'**
  String get percolateNoAgeLimit;

  /// No description provided for @percolateMostSpice.
  ///
  /// In en, this message translates to:
  /// **'Most spice allowed'**
  String get percolateMostSpice;

  /// No description provided for @percolateHideUnrated.
  ///
  /// In en, this message translates to:
  /// **'Hide books with no rating'**
  String get percolateHideUnrated;

  /// No description provided for @percolateBlockedContent.
  ///
  /// In en, this message translates to:
  /// **'Never show books with'**
  String get percolateBlockedContent;

  /// No description provided for @percolateSocialOpen.
  ///
  /// In en, this message translates to:
  /// **'Social features fully on'**
  String get percolateSocialOpen;

  /// No description provided for @percolateSocialOpenBody.
  ///
  /// In en, this message translates to:
  /// **'When off, they only see the friends and circles you tick.'**
  String get percolateSocialOpenBody;

  /// No description provided for @percolateApprovedBooks.
  ///
  /// In en, this message translates to:
  /// **'Books you\'ve approved anyway'**
  String get percolateApprovedBooks;

  /// No description provided for @percolateApproveBook.
  ///
  /// In en, this message translates to:
  /// **'Approve a book'**
  String get percolateApproveBook;

  /// No description provided for @percolateDevice.
  ///
  /// In en, this message translates to:
  /// **'Their device'**
  String get percolateDevice;

  /// No description provided for @percolatePairCode.
  ///
  /// In en, this message translates to:
  /// **'Make a sign-in code'**
  String get percolatePairCode;

  /// No description provided for @percolatePairCodeBody.
  ///
  /// In en, this message translates to:
  /// **'Type it on their device within 10 minutes.'**
  String get percolatePairCodeBody;

  /// No description provided for @percolateGuardianCode.
  ///
  /// In en, this message translates to:
  /// **'Code from your guardian'**
  String get percolateGuardianCode;

  /// No description provided for @percolateUseGuardianCode.
  ///
  /// In en, this message translates to:
  /// **'Use a code from your guardian'**
  String get percolateUseGuardianCode;

  /// No description provided for @percolateLent.
  ///
  /// In en, this message translates to:
  /// **'Lent to you while you listen together. It can\'t be downloaded or sent on.'**
  String get percolateLent;

  /// No description provided for @percolateOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get percolateOwner;

  /// No description provided for @percolateModerator.
  ///
  /// In en, this message translates to:
  /// **'Moderator'**
  String get percolateModerator;

  /// No description provided for @percolateRemoveMember.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String percolateRemoveMember(String name);

  /// No description provided for @percolateRemoveMemberBody.
  ///
  /// In en, this message translates to:
  /// **'They leave the circle and can\'t see its posts.'**
  String get percolateRemoveMemberBody;

  /// No description provided for @percolateReports.
  ///
  /// In en, this message translates to:
  /// **'Reports to handle'**
  String get percolateReports;

  /// No description provided for @percolateNoReports.
  ///
  /// In en, this message translates to:
  /// **'Nothing to handle.'**
  String get percolateNoReports;

  /// No description provided for @percolateContentGone.
  ///
  /// In en, this message translates to:
  /// **'You can\'t see what was reported.'**
  String get percolateContentGone;

  /// No description provided for @percolateReportedBecause.
  ///
  /// In en, this message translates to:
  /// **'Reported: {reason}'**
  String percolateReportedBecause(String reason);

  /// No description provided for @percolateHandled.
  ///
  /// In en, this message translates to:
  /// **'Mark handled'**
  String get percolateHandled;

  /// No description provided for @percolateShareProgressCircle.
  ///
  /// In en, this message translates to:
  /// **'Share your progress?'**
  String get percolateShareProgressCircle;

  /// No description provided for @percolateShareProgressCircleBody.
  ///
  /// In en, this message translates to:
  /// **'Let this circle\'s members see how far you are in its books.'**
  String get percolateShareProgressCircleBody;

  /// No description provided for @percolateTakeOut.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get percolateTakeOut;

  /// No description provided for @highContrast.
  ///
  /// In en, this message translates to:
  /// **'High contrast'**
  String get highContrast;

  /// No description provided for @percolateRemovePost.
  ///
  /// In en, this message translates to:
  /// **'Remove post'**
  String get percolateRemovePost;

  /// No description provided for @percolateRemovePostBody.
  ///
  /// In en, this message translates to:
  /// **'It is deleted for everyone in the circle.'**
  String get percolateRemovePostBody;

  /// No description provided for @percolateMakeModerator.
  ///
  /// In en, this message translates to:
  /// **'Make moderator'**
  String get percolateMakeModerator;

  /// No description provided for @percolateMakeMember.
  ///
  /// In en, this message translates to:
  /// **'Make a member again'**
  String get percolateMakeMember;

  /// No description provided for @percolateRemoveContent.
  ///
  /// In en, this message translates to:
  /// **'Remove what was reported'**
  String get percolateRemoveContent;

  /// No description provided for @percolateRemoveContentBody.
  ///
  /// In en, this message translates to:
  /// **'It is deleted for everyone and the report is closed.'**
  String get percolateRemoveContentBody;

  /// No description provided for @percolateAuthorsField.
  ///
  /// In en, this message translates to:
  /// **'Authors, one per line'**
  String get percolateAuthorsField;

  /// No description provided for @percolateNarratorsField.
  ///
  /// In en, this message translates to:
  /// **'Narrators, one per line'**
  String get percolateNarratorsField;

  /// No description provided for @percolateSeriesField.
  ///
  /// In en, this message translates to:
  /// **'Series name'**
  String get percolateSeriesField;

  /// No description provided for @percolateSeriesNumber.
  ///
  /// In en, this message translates to:
  /// **'Number in the series'**
  String get percolateSeriesNumber;

  /// No description provided for @percolateEreaders.
  ///
  /// In en, this message translates to:
  /// **'E-readers'**
  String get percolateEreaders;

  /// No description provided for @percolateNoEreaders.
  ///
  /// In en, this message translates to:
  /// **'This server has nothing for e-readers yet.'**
  String get percolateNoEreaders;

  /// No description provided for @percolateKindleHeading.
  ///
  /// In en, this message translates to:
  /// **'Kindle'**
  String get percolateKindleHeading;

  /// No description provided for @percolateKindleAddress.
  ///
  /// In en, this message translates to:
  /// **'Your Kindle\'s email address'**
  String get percolateKindleAddress;

  /// No description provided for @percolateKindleAddressWrong.
  ///
  /// In en, this message translates to:
  /// **'That should end in @kindle.com.'**
  String get percolateKindleAddressWrong;

  /// No description provided for @percolateKindleApprove.
  ///
  /// In en, this message translates to:
  /// **'In your Amazon account, add {address} to the approved senders.'**
  String percolateKindleApprove(String address);

  /// No description provided for @percolateKindleEmail.
  ///
  /// In en, this message translates to:
  /// **'Send to my Kindle'**
  String get percolateKindleEmail;

  /// No description provided for @percolateKindleOnItsWay.
  ///
  /// In en, this message translates to:
  /// **'On its way. Amazon only accepts it if {address} is an approved sender.'**
  String percolateKindleOnItsWay(String address);

  /// No description provided for @percolateDeliverySent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get percolateDeliverySent;

  /// No description provided for @percolateDeliveryQueued.
  ///
  /// In en, this message translates to:
  /// **'Waiting to be sent'**
  String get percolateDeliveryQueued;

  /// No description provided for @percolateDeliveryFailed.
  ///
  /// In en, this message translates to:
  /// **'Not sent: {reason}'**
  String percolateDeliveryFailed(String reason);

  /// No description provided for @percolateKoreader.
  ///
  /// In en, this message translates to:
  /// **'KOReader'**
  String get percolateKoreader;

  /// No description provided for @percolateAddReader.
  ///
  /// In en, this message translates to:
  /// **'Add an e-reader'**
  String get percolateAddReader;

  /// No description provided for @percolateReaderName.
  ///
  /// In en, this message translates to:
  /// **'Name of the e-reader'**
  String get percolateReaderName;

  /// No description provided for @percolateReaderLogin.
  ///
  /// In en, this message translates to:
  /// **'In KOReader, set the sync server to {server}, then choose Login (not Register).\n\nUsername: {username}\nPassword: {password}\n\nThis password is shown only now.'**
  String percolateReaderLogin(String server, String username, String password);

  /// No description provided for @percolateRemoveReader.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String percolateRemoveReader(String name);

  /// No description provided for @percolateRemoveReaderBody.
  ///
  /// In en, this message translates to:
  /// **'It stops syncing your reading place.'**
  String get percolateRemoveReaderBody;

  /// No description provided for @percolateConvert.
  ///
  /// In en, this message translates to:
  /// **'Prepare this comic for reading'**
  String get percolateConvert;

  /// No description provided for @percolateConverted.
  ///
  /// In en, this message translates to:
  /// **'Ready. Open the book again to read it.'**
  String get percolateConverted;

  /// No description provided for @percolateConverting.
  ///
  /// In en, this message translates to:
  /// **'Converting the comic. Open the book again in a few minutes.'**
  String get percolateConverting;

  /// No description provided for @percolateLookUp.
  ///
  /// In en, this message translates to:
  /// **'Look up details'**
  String get percolateLookUp;

  /// No description provided for @percolateNothingFound.
  ///
  /// In en, this message translates to:
  /// **'Nothing found.'**
  String get percolateNothingFound;

  /// No description provided for @percolateNoticeJobFailed.
  ///
  /// In en, this message translates to:
  /// **'A server job failed: {kind}'**
  String percolateNoticeJobFailed(String kind);

  /// No description provided for @percolateNoticeTest.
  ///
  /// In en, this message translates to:
  /// **'Test notice from your server.'**
  String get percolateNoticeTest;

  /// No description provided for @percolateContact.
  ///
  /// In en, this message translates to:
  /// **'Contact and complaints'**
  String get percolateContact;

  /// No description provided for @percolateQrLabel.
  ///
  /// In en, this message translates to:
  /// **'QR code for your authenticator app'**
  String get percolateQrLabel;

  /// No description provided for @percolateInviteSignedIn.
  ///
  /// In en, this message translates to:
  /// **'You\'re already signed in, so the invite wasn\'t used.'**
  String get percolateInviteSignedIn;

  /// No description provided for @percolateInviteLink.
  ///
  /// In en, this message translates to:
  /// **'Join me on Percolate: {link}\nIf that doesn\'t open, use the server {server} and the invite code {code} in Steeped.'**
  String percolateInviteLink(String link, String server, String code);

  /// No description provided for @percolateSync.
  ///
  /// In en, this message translates to:
  /// **'Switching between audio and ebook'**
  String get percolateSync;

  /// No description provided for @dyslexiaFont.
  ///
  /// In en, this message translates to:
  /// **'Dyslexia-friendly font'**
  String get dyslexiaFont;

  /// No description provided for @percolateUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach your library'**
  String get percolateUnreachable;

  /// No description provided for @percolateUnreachableBody.
  ///
  /// In en, this message translates to:
  /// **'The server isn\'t answering. Books you downloaded still play.'**
  String get percolateUnreachableBody;

  /// No description provided for @percolateDidntLoad.
  ///
  /// In en, this message translates to:
  /// **'This didn\'t load'**
  String get percolateDidntLoad;

  /// No description provided for @percolateTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get percolateTryAgain;

  /// No description provided for @percolateResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get percolateResume;

  /// No description provided for @percolateTimeLeft.
  ///
  /// In en, this message translates to:
  /// **'{time} left'**
  String percolateTimeLeft(String time);

  /// No description provided for @percolateLeftInBook.
  ///
  /// In en, this message translates to:
  /// **'{time} left in book'**
  String percolateLeftInBook(String time);

  /// No description provided for @percolateChapterOf.
  ///
  /// In en, this message translates to:
  /// **'Chapter {now} of {all}'**
  String percolateChapterOf(int now, int all);

  /// No description provided for @percolateOfflineBook.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. The rest of this page needs your server.'**
  String get percolateOfflineBook;

  /// No description provided for @percolateDownloadedHeading.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get percolateDownloadedHeading;

  /// No description provided for @percolateDownloadDone.
  ///
  /// In en, this message translates to:
  /// **'{title} is downloaded.'**
  String percolateDownloadDone(String title);

  /// No description provided for @percolateDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading, {percent}%'**
  String percolateDownloading(int percent);

  /// No description provided for @percolateSharedWithYou.
  ///
  /// In en, this message translates to:
  /// **'shared with you'**
  String get percolateSharedWithYou;

  /// No description provided for @percolateReadingAt.
  ///
  /// In en, this message translates to:
  /// **'{title}, {percent}%'**
  String percolateReadingAt(String title, int percent);

  /// No description provided for @percolateSeeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get percolateSeeAll;

  /// No description provided for @percolateNoBooksYet.
  ///
  /// In en, this message translates to:
  /// **'No books yet'**
  String get percolateNoBooksYet;

  /// No description provided for @percolateNoBooksBody.
  ///
  /// In en, this message translates to:
  /// **'Books shared with you, and your own uploads, show up here.'**
  String get percolateNoBooksBody;

  /// No description provided for @percolatePickFirst.
  ///
  /// In en, this message translates to:
  /// **'Pick your first book'**
  String get percolatePickFirst;

  /// No description provided for @percolatePickFirstBody.
  ///
  /// In en, this message translates to:
  /// **'Once you start one, it waits here for you.'**
  String get percolatePickFirstBody;

  /// No description provided for @percolateBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse the library'**
  String get percolateBrowse;

  /// No description provided for @percolateArrangeBody.
  ///
  /// In en, this message translates to:
  /// **'The book you\'re in stays on top.'**
  String get percolateArrangeBody;

  /// No description provided for @percolateAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get percolateAudio;

  /// No description provided for @percolateShow.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get percolateShow;

  /// No description provided for @percolateHide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get percolateHide;

  /// No description provided for @percolateFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get percolateFilter;

  /// No description provided for @percolateFilterOn.
  ///
  /// In en, this message translates to:
  /// **'Filter ({count})'**
  String percolateFilterOn(int count);

  /// No description provided for @percolateSort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get percolateSort;

  /// No description provided for @percolateClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get percolateClear;

  /// No description provided for @percolateShowBooks.
  ///
  /// In en, this message translates to:
  /// **'Show books'**
  String get percolateShowBooks;

  /// No description provided for @percolateInProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get percolateInProgress;

  /// No description provided for @percolateNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Not started'**
  String get percolateNotStarted;

  /// No description provided for @percolateFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get percolateFinished;

  /// No description provided for @percolateFinishedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} finished'**
  String percolateFinishedCount(int count);

  /// No description provided for @percolateEbooks.
  ///
  /// In en, this message translates to:
  /// **'Ebooks'**
  String get percolateEbooks;

  /// No description provided for @percolateComics.
  ///
  /// In en, this message translates to:
  /// **'Comics'**
  String get percolateComics;

  /// No description provided for @percolateYoungAndUnder.
  ///
  /// In en, this message translates to:
  /// **'Young adult and under'**
  String get percolateYoungAndUnder;

  /// No description provided for @percolateSpiceAny.
  ///
  /// In en, this message translates to:
  /// **'Spice: any'**
  String get percolateSpiceAny;

  /// No description provided for @percolateSpiceBetween.
  ///
  /// In en, this message translates to:
  /// **'Spice {low} to {high}'**
  String percolateSpiceBetween(int low, int high);

  /// No description provided for @percolateSpiceUnrated.
  ///
  /// In en, this message translates to:
  /// **'Include books with no spice rating'**
  String get percolateSpiceUnrated;

  /// No description provided for @percolateLengthAny.
  ///
  /// In en, this message translates to:
  /// **'Length: any'**
  String get percolateLengthAny;

  /// No description provided for @percolateLengthOver.
  ///
  /// In en, this message translates to:
  /// **'Length: {hours} hours or more'**
  String percolateLengthOver(String hours);

  /// No description provided for @percolateLengthBetween.
  ///
  /// In en, this message translates to:
  /// **'Length: {low} to {high} hours'**
  String percolateLengthBetween(String low, String high);

  /// No description provided for @percolateDateAdded.
  ///
  /// In en, this message translates to:
  /// **'Date added'**
  String get percolateDateAdded;

  /// No description provided for @percolateLength.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get percolateLength;

  /// No description provided for @percolateShowList.
  ///
  /// In en, this message translates to:
  /// **'Show as a list'**
  String get percolateShowList;

  /// No description provided for @percolateShowCovers.
  ///
  /// In en, this message translates to:
  /// **'Show as covers'**
  String get percolateShowCovers;

  /// No description provided for @percolateSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Title, author, series, narrator or tag'**
  String get percolateSearchHint;

  /// No description provided for @percolateCloseSearch.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get percolateCloseSearch;

  /// No description provided for @percolateFindToWish.
  ///
  /// In en, this message translates to:
  /// **'Add “{words}” to your wish list'**
  String percolateFindToWish(String words);

  /// No description provided for @percolateNoMatches.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches. Remove a filter or try fewer words.'**
  String get percolateNoMatches;

  /// No description provided for @percolateNoCollections.
  ///
  /// In en, this message translates to:
  /// **'No collections yet.'**
  String get percolateNoCollections;

  /// No description provided for @percolateOpenPlayer.
  ///
  /// In en, this message translates to:
  /// **'Opens the player'**
  String get percolateOpenPlayer;

  /// No description provided for @percolateMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get percolateMore;

  /// No description provided for @percolateSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get percolateSpeed;

  /// No description provided for @percolateSleep.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get percolateSleep;

  /// No description provided for @percolateBookmark.
  ///
  /// In en, this message translates to:
  /// **'Bookmark'**
  String get percolateBookmark;

  /// No description provided for @percolateChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get percolateChat;

  /// No description provided for @percolateFull.
  ///
  /// In en, this message translates to:
  /// **'Everyone\'s listening'**
  String get percolateFull;

  /// No description provided for @percolateFullBody.
  ///
  /// In en, this message translates to:
  /// **'Your server is at its limit. Try again soon, or download the book first.'**
  String get percolateFullBody;

  /// No description provided for @percolateStopped.
  ///
  /// In en, this message translates to:
  /// **'The sound stopped'**
  String get percolateStopped;

  /// No description provided for @percolateStoppedBody.
  ///
  /// In en, this message translates to:
  /// **'The book didn\'t load. Check your connection and try again.'**
  String get percolateStoppedBody;

  /// No description provided for @percolateHostEnded.
  ///
  /// In en, this message translates to:
  /// **'The host ended the session. Your place is saved.'**
  String get percolateHostEnded;

  /// No description provided for @percolateWriteReview.
  ///
  /// In en, this message translates to:
  /// **'Write a review'**
  String get percolateWriteReview;

  /// No description provided for @percolateChangeReview.
  ///
  /// In en, this message translates to:
  /// **'Change your review'**
  String get percolateChangeReview;

  /// No description provided for @percolateRevealSpoiler.
  ///
  /// In en, this message translates to:
  /// **'Show spoiler'**
  String get percolateRevealSpoiler;

  /// No description provided for @percolateYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get percolateYou;

  /// No description provided for @percolateAgeShort.
  ///
  /// In en, this message translates to:
  /// **'{age}+'**
  String percolateAgeShort(int age);

  /// No description provided for @percolateSpiceLevel.
  ///
  /// In en, this message translates to:
  /// **'Spice {level}'**
  String percolateSpiceLevel(int level);

  /// No description provided for @percolateWarningsShort.
  ///
  /// In en, this message translates to:
  /// **'Warnings'**
  String get percolateWarningsShort;

  /// No description provided for @percolateAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get percolateAbout;

  /// No description provided for @percolateNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get percolateNotes;

  /// No description provided for @percolateMine.
  ///
  /// In en, this message translates to:
  /// **'Mine'**
  String get percolateMine;

  /// No description provided for @percolateOthers.
  ///
  /// In en, this message translates to:
  /// **'Others'**
  String get percolateOthers;

  /// No description provided for @percolateNoNotes.
  ///
  /// In en, this message translates to:
  /// **'No highlights or notes yet.'**
  String get percolateNoNotes;

  /// No description provided for @percolateBothHidden.
  ///
  /// In en, this message translates to:
  /// **'Both are hidden.'**
  String get percolateBothHidden;

  /// No description provided for @percolateYours.
  ///
  /// In en, this message translates to:
  /// **'Yours. {scope}'**
  String percolateYours(String scope);

  /// No description provided for @percolateMoreIn.
  ///
  /// In en, this message translates to:
  /// **'More in {series}'**
  String percolateMoreIn(String series);

  /// No description provided for @percolateBookNumber.
  ///
  /// In en, this message translates to:
  /// **'Book {number}'**
  String percolateBookNumber(String number);

  /// No description provided for @percolateFromHere.
  ///
  /// In en, this message translates to:
  /// **'{average} from {count} here.'**
  String percolateFromHere(String average, int count);

  /// No description provided for @percolateFromSource.
  ///
  /// In en, this message translates to:
  /// **'{source}: {average} from {count}.'**
  String percolateFromSource(String source, String average, int count);

  /// No description provided for @percolateThisBook.
  ///
  /// In en, this message translates to:
  /// **'This book'**
  String get percolateThisBook;

  /// No description provided for @percolateOn.
  ///
  /// In en, this message translates to:
  /// **'on'**
  String get percolateOn;

  /// No description provided for @percolateOff.
  ///
  /// In en, this message translates to:
  /// **'off'**
  String get percolateOff;

  /// No description provided for @percolateAddToShelf.
  ///
  /// In en, this message translates to:
  /// **'Add to a shelf'**
  String get percolateAddToShelf;

  /// No description provided for @percolateShareMyProgress.
  ///
  /// In en, this message translates to:
  /// **'Share my progress'**
  String get percolateShareMyProgress;

  /// No description provided for @percolateLending.
  ///
  /// In en, this message translates to:
  /// **'Lending in listen together'**
  String get percolateLending;

  /// No description provided for @percolateInviteAsk.
  ///
  /// In en, this message translates to:
  /// **'Invite code'**
  String get percolateInviteAsk;

  /// No description provided for @percolateUsernameAsk.
  ///
  /// In en, this message translates to:
  /// **'Choose a username'**
  String get percolateUsernameAsk;

  /// No description provided for @percolateUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get percolateUsername;

  /// No description provided for @percolateUsernameRule.
  ///
  /// In en, this message translates to:
  /// **'3 to 30 letters, numbers or underscores. Friends use it to find you.'**
  String get percolateUsernameRule;

  /// No description provided for @percolateUsernameTaken.
  ///
  /// In en, this message translates to:
  /// **'Someone already has that username.'**
  String get percolateUsernameTaken;

  /// No description provided for @percolateHaveInvite.
  ///
  /// In en, this message translates to:
  /// **'I have an invite code'**
  String get percolateHaveInvite;

  /// No description provided for @percolateAddFriend.
  ///
  /// In en, this message translates to:
  /// **'Add a friend'**
  String get percolateAddFriend;

  /// No description provided for @percolateRefuse.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get percolateRefuse;

  /// No description provided for @percolateReadWithSomeone.
  ///
  /// In en, this message translates to:
  /// **'Read with someone'**
  String get percolateReadWithSomeone;

  /// No description provided for @percolateReadWithSomeoneBody.
  ///
  /// In en, this message translates to:
  /// **'Start a circle for a few people, or add a friend.'**
  String get percolateReadWithSomeoneBody;

  /// No description provided for @percolateNoFriendsBody.
  ///
  /// In en, this message translates to:
  /// **'Friends can share books and see how far you\'ve each read.'**
  String get percolateNoFriendsBody;

  /// No description provided for @percolateNoCircleBook.
  ///
  /// In en, this message translates to:
  /// **'No book chosen yet'**
  String get percolateNoCircleBook;

  /// No description provided for @percolateOwnerPicks.
  ///
  /// In en, this message translates to:
  /// **'The circle\'s owner chooses what to read.'**
  String get percolateOwnerPicks;

  /// No description provided for @percolatePick.
  ///
  /// In en, this message translates to:
  /// **'Choose a book'**
  String get percolatePick;

  /// No description provided for @percolateEnds.
  ///
  /// In en, this message translates to:
  /// **'ends {date}'**
  String percolateEnds(String date);

  /// No description provided for @percolateDates.
  ///
  /// In en, this message translates to:
  /// **'{from} to {to}'**
  String percolateDates(String from, String to);

  /// No description provided for @percolateWishesBody.
  ///
  /// In en, this message translates to:
  /// **'Yours, and what friends hope for'**
  String get percolateWishesBody;

  /// No description provided for @percolateWherePeopleAre.
  ///
  /// In en, this message translates to:
  /// **'Where people are'**
  String get percolateWherePeopleAre;

  /// No description provided for @percolateNotSharingHere.
  ///
  /// In en, this message translates to:
  /// **'This circle can\'t see how far you are.'**
  String get percolateNotSharingHere;

  /// No description provided for @percolateNoticeShare.
  ///
  /// In en, this message translates to:
  /// **'Share how far you are in {title} with {circle}'**
  String percolateNoticeShare(String title, String circle);

  /// No description provided for @percolatePlaceTime.
  ///
  /// In en, this message translates to:
  /// **'{percent} · {at} of {total}'**
  String percolatePlaceTime(String percent, String at, String total);

  /// No description provided for @percolatePlacePage.
  ///
  /// In en, this message translates to:
  /// **'{percent} · page {page} of {pages}'**
  String percolatePlacePage(String percent, int page, int pages);

  /// No description provided for @percolateRemoveCircleBook.
  ///
  /// In en, this message translates to:
  /// **'Remove {title}'**
  String percolateRemoveCircleBook(String title);

  /// No description provided for @percolateTickAll.
  ///
  /// In en, this message translates to:
  /// **'Tick all {count}'**
  String percolateTickAll(int count);

  /// No description provided for @percolateStopAtCheckpoints.
  ///
  /// In en, this message translates to:
  /// **'Stop at circle checkpoints'**
  String get percolateStopAtCheckpoints;

  /// No description provided for @percolateStopAtCheckpointsHint.
  ///
  /// In en, this message translates to:
  /// **'Pauses listening, and tells you while reading'**
  String get percolateStopAtCheckpointsHint;

  /// No description provided for @percolateCheckpointReachedTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'ve reached a checkpoint'**
  String get percolateCheckpointReachedTitle;

  /// No description provided for @percolateAllFriends.
  ///
  /// In en, this message translates to:
  /// **'All friends'**
  String get percolateAllFriends;

  /// No description provided for @percolateAllFriendsHint.
  ///
  /// In en, this message translates to:
  /// **'Including friends you add later'**
  String get percolateAllFriendsHint;

  /// No description provided for @percolateNotShared.
  ///
  /// In en, this message translates to:
  /// **'Hasn\'t shared their place'**
  String get percolateNotShared;

  /// No description provided for @percolateDiscussion.
  ///
  /// In en, this message translates to:
  /// **'Discussion'**
  String get percolateDiscussion;

  /// No description provided for @percolatePostAction.
  ///
  /// In en, this message translates to:
  /// **'Post'**
  String get percolatePostAction;

  /// No description provided for @percolateNextCheckpoint.
  ///
  /// In en, this message translates to:
  /// **'Next checkpoint'**
  String get percolateNextCheckpoint;

  /// No description provided for @percolateCheckpoints.
  ///
  /// In en, this message translates to:
  /// **'Checkpoints'**
  String get percolateCheckpoints;

  /// No description provided for @percolateNoCheckpoints.
  ///
  /// In en, this message translates to:
  /// **'No checkpoints yet.'**
  String get percolateNoCheckpoints;

  /// No description provided for @percolateReached.
  ///
  /// In en, this message translates to:
  /// **'At {percent}%. You\'ve passed it.'**
  String percolateReached(int percent);

  /// No description provided for @percolateYouAreAt.
  ///
  /// In en, this message translates to:
  /// **'At {percent}%. You\'re at {mine}%.'**
  String percolateYouAreAt(int percent, int mine);

  /// No description provided for @percolateAheadOfYou.
  ///
  /// In en, this message translates to:
  /// **'About {percent}% in. You\'re at {mine}%.'**
  String percolateAheadOfYou(int percent, int mine);

  /// No description provided for @percolateShowAnyway.
  ///
  /// In en, this message translates to:
  /// **'Show anyway'**
  String get percolateShowAnyway;

  /// No description provided for @percolateDeleteCircleBody.
  ///
  /// In en, this message translates to:
  /// **'Its posts and checkpoints are removed for everyone.'**
  String get percolateDeleteCircleBody;

  /// No description provided for @percolateViewProfile.
  ///
  /// In en, this message translates to:
  /// **'View your profile'**
  String get percolateViewProfile;

  /// No description provided for @percolateDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get percolateDownloads;

  /// No description provided for @percolateNoDownloads.
  ///
  /// In en, this message translates to:
  /// **'Nothing is downloaded yet.'**
  String get percolateNoDownloads;

  /// No description provided for @percolateOnThisDevice.
  ///
  /// In en, this message translates to:
  /// **'{size} on this device'**
  String percolateOnThisDevice(String size);

  /// No description provided for @percolateNoStreak.
  ///
  /// In en, this message translates to:
  /// **'No streak yet'**
  String get percolateNoStreak;

  /// No description provided for @percolateStreakNotToday.
  ///
  /// In en, this message translates to:
  /// **'{days} day streak, nothing yet today'**
  String percolateStreakNotToday(int days);

  /// No description provided for @percolatePairCodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign-in code'**
  String get percolatePairCodeTitle;

  /// No description provided for @percolateSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio and ebook'**
  String get percolateSyncTitle;

  /// No description provided for @percolateUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get percolateUnread;

  /// No description provided for @percolateNewWish.
  ///
  /// In en, this message translates to:
  /// **'Add to your wish list'**
  String get percolateNewWish;

  /// No description provided for @percolateReadingNow.
  ///
  /// In en, this message translates to:
  /// **'Reading now'**
  String get percolateReadingNow;

  /// No description provided for @percolateInvitesMade.
  ///
  /// In en, this message translates to:
  /// **'Invites you\'ve made'**
  String get percolateInvitesMade;

  /// No description provided for @percolateChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get percolateChange;

  /// No description provided for @percolateRemoveShelf.
  ///
  /// In en, this message translates to:
  /// **'Delete this shelf?'**
  String get percolateRemoveShelf;

  /// No description provided for @percolateRemoveShelfBody.
  ///
  /// In en, this message translates to:
  /// **'{name} goes away. Its books stay in your library.'**
  String percolateRemoveShelfBody(String name);

  /// No description provided for @percolateNoticesNew.
  ///
  /// In en, this message translates to:
  /// **'Notifications, {count} new'**
  String percolateNoticesNew(int count);

  /// No description provided for @percolateWhereBody.
  ///
  /// In en, this message translates to:
  /// **'Enter your server\'s address, or paste your invite link.'**
  String get percolateWhereBody;

  /// No description provided for @percolateSignInBody.
  ///
  /// In en, this message translates to:
  /// **'No password. We\'ll email you a code.'**
  String get percolateSignInBody;

  /// No description provided for @percolateCheckEmailBody.
  ///
  /// In en, this message translates to:
  /// **'We sent a code to {email}.'**
  String percolateCheckEmailBody(String email);

  /// No description provided for @percolateOtherEmail.
  ///
  /// In en, this message translates to:
  /// **'Use another email'**
  String get percolateOtherEmail;

  /// No description provided for @percolateMatches.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 match} other{{count} match}}'**
  String percolateMatches(int count);

  /// No description provided for @percolateBookCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 book} other{{count} books}}'**
  String percolateBookCount(int count);

  /// No description provided for @percolateChapterCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 chapter} other{{count} chapters}}'**
  String percolateChapterCount(int count);

  /// No description provided for @percolateDayStreak.
  ///
  /// In en, this message translates to:
  /// **'{days} day streak'**
  String percolateDayStreak(int days);

  /// No description provided for @accountInUse.
  ///
  /// In en, this message translates to:
  /// **'In use'**
  String get accountInUse;

  /// No description provided for @notAKnownServer.
  ///
  /// In en, this message translates to:
  /// **'There\'s no Audiobookshelf or Percolate server at that address.'**
  String get notAKnownServer;

  /// No description provided for @percolateAccounts.
  ///
  /// In en, this message translates to:
  /// **'Servers and accounts'**
  String get percolateAccounts;

  /// No description provided for @removePercolateMessage.
  ///
  /// In en, this message translates to:
  /// **'This signs you out of {server} on this device. Kept downloads are there again once you sign back in.'**
  String removePercolateMessage(String server);

  /// No description provided for @percolateHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get percolateHistory;

  /// No description provided for @percolateNoHistory.
  ///
  /// In en, this message translates to:
  /// **'Nothing listened to yet.'**
  String get percolateNoHistory;

  /// No description provided for @percolatePublished.
  ///
  /// In en, this message translates to:
  /// **'Published {year}'**
  String percolatePublished(String year);

  /// No description provided for @percolateYearField.
  ///
  /// In en, this message translates to:
  /// **'Year published'**
  String get percolateYearField;

  /// No description provided for @percolateNewPosts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new post} other{{count} new posts}}'**
  String percolateNewPosts(int count);

  /// No description provided for @percolateIsListening.
  ///
  /// In en, this message translates to:
  /// **'{name} is listening to {title}'**
  String percolateIsListening(String name, String title);

  /// No description provided for @percolateShareListening.
  ///
  /// In en, this message translates to:
  /// **'Share what I’m listening to'**
  String get percolateShareListening;

  /// No description provided for @percolateShareListeningBody.
  ///
  /// In en, this message translates to:
  /// **'Friends can see the book you’re playing and join you'**
  String get percolateShareListeningBody;

  /// No description provided for @percolateBookmarked.
  ///
  /// In en, this message translates to:
  /// **'Bookmarked'**
  String get percolateBookmarked;

  /// No description provided for @percolateBookmarkAt.
  ///
  /// In en, this message translates to:
  /// **'Bookmark at {time}'**
  String percolateBookmarkAt(String time);

  /// No description provided for @percolateNarrators.
  ///
  /// In en, this message translates to:
  /// **'Narrators'**
  String get percolateNarrators;

  /// No description provided for @percolateNarrator.
  ///
  /// In en, this message translates to:
  /// **'Narrator'**
  String get percolateNarrator;

  /// No description provided for @percolateChangeNarrator.
  ///
  /// In en, this message translates to:
  /// **'Change narrator'**
  String get percolateChangeNarrator;

  /// No description provided for @percolateReportProblem.
  ///
  /// In en, this message translates to:
  /// **'Report a problem'**
  String get percolateReportProblem;

  /// No description provided for @percolateProblemWhat.
  ///
  /// In en, this message translates to:
  /// **'What is wrong with this book?'**
  String get percolateProblemWhat;

  /// No description provided for @percolateTellAdmin.
  ///
  /// In en, this message translates to:
  /// **'Tell the admin'**
  String get percolateTellAdmin;

  /// No description provided for @percolateProblemSent.
  ///
  /// In en, this message translates to:
  /// **'Sent to the server’s admin'**
  String get percolateProblemSent;

  /// No description provided for @percolateWithApple.
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get percolateWithApple;

  /// No description provided for @percolateWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get percolateWithGoogle;

  /// No description provided for @percolateNotMember.
  ///
  /// In en, this message translates to:
  /// **'That account isn’t a member of this server. Sign in with your invited email, or ask the admin for an invite.'**
  String get percolateNotMember;

  /// No description provided for @percolateSwitchServer.
  ///
  /// In en, this message translates to:
  /// **'Switch server or account'**
  String get percolateSwitchServer;

  /// No description provided for @percolateSignOutTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out of {server}?'**
  String percolateSignOutTitle(String server);

  /// No description provided for @percolateSignOutBody.
  ///
  /// In en, this message translates to:
  /// **'You\'ll need a new code to sign in again.'**
  String get percolateSignOutBody;

  /// No description provided for @percolateSignOutBooks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One book is} other{{count} books are}} downloaded here. Kept downloads are there again once you sign back in.'**
  String percolateSignOutBooks(int count);

  /// No description provided for @percolateSignOutKeep.
  ///
  /// In en, this message translates to:
  /// **'Sign out, keep downloads'**
  String get percolateSignOutKeep;

  /// No description provided for @percolateSignOutDelete.
  ///
  /// In en, this message translates to:
  /// **'Sign out and delete downloads'**
  String get percolateSignOutDelete;

  /// No description provided for @percolateSlower.
  ///
  /// In en, this message translates to:
  /// **'Slower'**
  String get percolateSlower;

  /// No description provided for @percolateFaster.
  ///
  /// In en, this message translates to:
  /// **'Faster'**
  String get percolateFaster;

  /// No description provided for @percolateSleepLonger.
  ///
  /// In en, this message translates to:
  /// **'{minutes, plural, =1{One more minute} other{{minutes} more minutes}}'**
  String percolateSleepLonger(int minutes);

  /// No description provided for @percolateSleepOther.
  ///
  /// In en, this message translates to:
  /// **'Another length…'**
  String get percolateSleepOther;

  /// No description provided for @percolateSleepMinutes.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get percolateSleepMinutes;

  /// No description provided for @percolateSleepWrong.
  ///
  /// In en, this message translates to:
  /// **'Enter between 1 minute and 12 hours.'**
  String get percolateSleepWrong;

  /// No description provided for @percolateUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get percolateUndo;

  /// No description provided for @percolateNotReached.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the server.'**
  String get percolateNotReached;

  /// No description provided for @percolateNotAServer.
  ///
  /// In en, this message translates to:
  /// **'That address isn\'t a Percolate server.'**
  String get percolateNotAServer;

  /// No description provided for @percolateNotDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t download the file.'**
  String get percolateNotDownloaded;

  /// No description provided for @percolateNotEveryChild.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read every child account.'**
  String get percolateNotEveryChild;

  /// No description provided for @percolateUploadUnfinished.
  ///
  /// In en, this message translates to:
  /// **'The upload didn\'t finish.'**
  String get percolateUploadUnfinished;

  /// No description provided for @percolateDownloadedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One book downloaded} other{{count} books downloaded}}'**
  String percolateDownloadedCount(int count);

  /// No description provided for @percolateToBeRead.
  ///
  /// In en, this message translates to:
  /// **'To be Read'**
  String get percolateToBeRead;

  /// No description provided for @percolateToBeReadAdd.
  ///
  /// In en, this message translates to:
  /// **'Add to To be Read'**
  String get percolateToBeReadAdd;

  /// No description provided for @percolateToBeReadRemove.
  ///
  /// In en, this message translates to:
  /// **'Take off To be Read'**
  String get percolateToBeReadRemove;

  /// No description provided for @percolateToBeReadTop.
  ///
  /// In en, this message translates to:
  /// **'Read next'**
  String get percolateToBeReadTop;

  /// No description provided for @percolateToBeReadAdded.
  ///
  /// In en, this message translates to:
  /// **'On your To be Read list'**
  String get percolateToBeReadAdded;

  /// No description provided for @percolateToBeReadRemoved.
  ///
  /// In en, this message translates to:
  /// **'Off your To be Read list'**
  String get percolateToBeReadRemoved;

  /// No description provided for @percolateMarkFinished.
  ///
  /// In en, this message translates to:
  /// **'Mark finished'**
  String get percolateMarkFinished;

  /// No description provided for @percolateMarkUnfinished.
  ///
  /// In en, this message translates to:
  /// **'Mark not finished'**
  String get percolateMarkUnfinished;

  /// No description provided for @percolateMarkedFinished.
  ///
  /// In en, this message translates to:
  /// **'Marked finished'**
  String get percolateMarkedFinished;

  /// No description provided for @percolateMarkedUnfinished.
  ///
  /// In en, this message translates to:
  /// **'Marked not finished'**
  String get percolateMarkedUnfinished;

  /// No description provided for @percolateStartOver.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get percolateStartOver;

  /// No description provided for @percolateStartOverTitle.
  ///
  /// In en, this message translates to:
  /// **'Start over?'**
  String get percolateStartOverTitle;

  /// No description provided for @percolateStartOverBody.
  ///
  /// In en, this message translates to:
  /// **'Your place in {title} goes back to the start.'**
  String percolateStartOverBody(String title);

  /// No description provided for @percolateStartedOver.
  ///
  /// In en, this message translates to:
  /// **'Back at the start'**
  String get percolateStartedOver;

  /// No description provided for @percolateShelvesExplained.
  ///
  /// In en, this message translates to:
  /// **'A shelf is a list of books you name yourself. Audiobookshelf calls these playlists and collections.'**
  String get percolateShelvesExplained;

  /// No description provided for @percolateCancelDownload.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get percolateCancelDownload;

  /// No description provided for @percolateDownloadSize.
  ///
  /// In en, this message translates to:
  /// **'{title} takes up {size}.'**
  String percolateDownloadSize(String title, String size);

  /// No description provided for @percolateRemoveDownloadBody.
  ///
  /// In en, this message translates to:
  /// **'{title} stays in your library. To listen offline again you\'d have to download it again.'**
  String percolateRemoveDownloadBody(String title);

  /// No description provided for @percolateLastPlayed.
  ///
  /// In en, this message translates to:
  /// **'Last opened'**
  String get percolateLastPlayed;

  /// No description provided for @percolateSortAgain.
  ///
  /// In en, this message translates to:
  /// **'Tap again to turn it round'**
  String get percolateSortAgain;

  /// No description provided for @percolateReversed.
  ///
  /// In en, this message translates to:
  /// **'Reversed'**
  String get percolateReversed;

  /// No description provided for @percolateToBeReadCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One book added to To be Read} other{{count} books added to To be Read}}'**
  String percolateToBeReadCount(int count);

  /// No description provided for @percolateAddSeriesRest.
  ///
  /// In en, this message translates to:
  /// **'Add the rest to To be Read'**
  String get percolateAddSeriesRest;

  /// No description provided for @percolateDownloadAll.
  ///
  /// In en, this message translates to:
  /// **'Download all'**
  String get percolateDownloadAll;

  /// No description provided for @percolateAllDownloaded.
  ///
  /// In en, this message translates to:
  /// **'They\'re all downloaded already.'**
  String get percolateAllDownloaded;

  /// No description provided for @percolateDownloadCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One book} other{{count} books}}, {size} in all.'**
  String percolateDownloadCount(int count, String size);

  /// No description provided for @percolateDownloadStarted.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get percolateDownloadStarted;

  /// No description provided for @percolateContinueWith.
  ///
  /// In en, this message translates to:
  /// **'Continue with {title}'**
  String percolateContinueWith(String title);

  /// No description provided for @percolateStartWith.
  ///
  /// In en, this message translates to:
  /// **'Start with {title}'**
  String percolateStartWith(String title);

  /// No description provided for @percolateWithOthers.
  ///
  /// In en, this message translates to:
  /// **'With others'**
  String get percolateWithOthers;

  /// No description provided for @percolateDownloadOf.
  ///
  /// In en, this message translates to:
  /// **'Download ({size})'**
  String percolateDownloadOf(String size);

  /// No description provided for @percolateCodeResent.
  ///
  /// In en, this message translates to:
  /// **'A new code is on its way. The old one no longer works.'**
  String get percolateCodeResent;

  /// No description provided for @percolateCodeAgain.
  ///
  /// In en, this message translates to:
  /// **'Send the code again'**
  String get percolateCodeAgain;

  /// No description provided for @percolateCodeAgainIn.
  ///
  /// In en, this message translates to:
  /// **'Send the code again in {seconds} s'**
  String percolateCodeAgainIn(int seconds);

  /// No description provided for @percolateFinishedTitle.
  ///
  /// In en, this message translates to:
  /// **'You finished {title}'**
  String percolateFinishedTitle(String title);

  /// No description provided for @percolateNextInSeries.
  ///
  /// In en, this message translates to:
  /// **'Next in {series}'**
  String percolateNextInSeries(String series);

  /// No description provided for @percolateNextToBeRead.
  ///
  /// In en, this message translates to:
  /// **'Next on your To be Read list'**
  String get percolateNextToBeRead;

  /// No description provided for @percolateRateIt.
  ///
  /// In en, this message translates to:
  /// **'Rate it'**
  String get percolateRateIt;

  /// No description provided for @percolateReviewSaved.
  ///
  /// In en, this message translates to:
  /// **'Your review is saved.'**
  String get percolateReviewSaved;

  /// No description provided for @percolateDeleteReview.
  ///
  /// In en, this message translates to:
  /// **'Delete your review'**
  String get percolateDeleteReview;

  /// No description provided for @percolateDeleteReviewBody.
  ///
  /// In en, this message translates to:
  /// **'Your stars and your words go away for everyone.'**
  String get percolateDeleteReviewBody;

  /// No description provided for @percolateNoStars.
  ///
  /// In en, this message translates to:
  /// **'Choose your stars'**
  String get percolateNoStars;

  /// No description provided for @percolateStarsLabel.
  ///
  /// In en, this message translates to:
  /// **'Stars'**
  String get percolateStarsLabel;

  /// No description provided for @percolateHalfStars.
  ///
  /// In en, this message translates to:
  /// **'Tap a star again for half a star less.'**
  String get percolateHalfStars;

  /// No description provided for @percolateDeviceSettings.
  ///
  /// In en, this message translates to:
  /// **'Playing and reading'**
  String get percolateDeviceSettings;

  /// No description provided for @percolateRemoveFriend.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String percolateRemoveFriend(String name);

  /// No description provided for @percolateRemoveFriendBody.
  ///
  /// In en, this message translates to:
  /// **'What you share with each other stops. Either of you can ask again.'**
  String get percolateRemoveFriendBody;

  /// No description provided for @percolateWantThis.
  ///
  /// In en, this message translates to:
  /// **'I want this too'**
  String get percolateWantThis;

  /// No description provided for @percolateGotIt.
  ///
  /// In en, this message translates to:
  /// **'{title} is in your library.'**
  String percolateGotIt(String title);

  /// No description provided for @percolateRemoved.
  ///
  /// In en, this message translates to:
  /// **'{title} is gone.'**
  String percolateRemoved(String title);

  /// No description provided for @percolateOnWishList.
  ///
  /// In en, this message translates to:
  /// **'{title} is on your wish list.'**
  String percolateOnWishList(String title);

  /// No description provided for @percolateChangeWish.
  ///
  /// In en, this message translates to:
  /// **'Change your wish'**
  String get percolateChangeWish;

  /// No description provided for @percolateFinishBy.
  ///
  /// In en, this message translates to:
  /// **'Finish by'**
  String get percolateFinishBy;

  /// No description provided for @percolateNoEndDate.
  ///
  /// In en, this message translates to:
  /// **'No end date'**
  String get percolateNoEndDate;

  /// No description provided for @percolateRemoveOwnPostBody.
  ///
  /// In en, this message translates to:
  /// **'Nobody in the circle sees it any more.'**
  String get percolateRemoveOwnPostBody;

  /// No description provided for @percolateClosePlayer.
  ///
  /// In en, this message translates to:
  /// **'Close the player'**
  String get percolateClosePlayer;

  /// No description provided for @percolateBookmarkRemoved.
  ///
  /// In en, this message translates to:
  /// **'Bookmark removed'**
  String get percolateBookmarkRemoved;

  /// No description provided for @percolateBookmarkNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get percolateBookmarkNote;

  /// No description provided for @percolateAddFiles.
  ///
  /// In en, this message translates to:
  /// **'Add more files'**
  String get percolateAddFiles;

  /// No description provided for @percolateCancelUpload.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get percolateCancelUpload;

  /// No description provided for @percolateFilesOneBook.
  ///
  /// In en, this message translates to:
  /// **'Every file here becomes part of one book, played in the order of their names.'**
  String get percolateFilesOneBook;

  /// No description provided for @percolateUploadPart.
  ///
  /// In en, this message translates to:
  /// **'File {n} of {count}'**
  String percolateUploadPart(int n, int count);

  /// No description provided for @percolateUploadPaused.
  ///
  /// In en, this message translates to:
  /// **'Stopped. What has arrived is kept, so you can carry on.'**
  String get percolateUploadPaused;

  /// No description provided for @percolateChooseFailed.
  ///
  /// In en, this message translates to:
  /// **'Those files couldn\'t be opened.'**
  String get percolateChooseFailed;

  /// No description provided for @percolateNextUp.
  ///
  /// In en, this message translates to:
  /// **'Next up'**
  String get percolateNextUp;

  /// No description provided for @percolateHowAbout.
  ///
  /// In en, this message translates to:
  /// **'How about this one?'**
  String get percolateHowAbout;

  /// No description provided for @percolateAnotherOne.
  ///
  /// In en, this message translates to:
  /// **'Another one'**
  String get percolateAnotherOne;

  /// No description provided for @percolatePickForMe.
  ///
  /// In en, this message translates to:
  /// **'Pick one for me'**
  String get percolatePickForMe;

  /// No description provided for @percolateToBeReadEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing lined up yet'**
  String get percolateToBeReadEmpty;

  /// No description provided for @percolateToBeReadEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Put the books you want to read next here. They leave the list when you finish them.'**
  String get percolateToBeReadEmptyBody;

  /// No description provided for @percolateShelfEmpty.
  ///
  /// In en, this message translates to:
  /// **'This shelf is empty'**
  String get percolateShelfEmpty;

  /// No description provided for @percolateAddFromLibrary.
  ///
  /// In en, this message translates to:
  /// **'Add from your library'**
  String get percolateAddFromLibrary;

  /// No description provided for @percolateAddBooks.
  ///
  /// In en, this message translates to:
  /// **'Add books'**
  String get percolateAddBooks;

  /// No description provided for @percolateAddCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Add 1 book} other{Add {count} books}}'**
  String percolateAddCount(int count);

  /// No description provided for @percolateToListenTo.
  ///
  /// In en, this message translates to:
  /// **'{time} to listen to'**
  String percolateToListenTo(String time);

  /// No description provided for @percolateMoveToTop.
  ///
  /// In en, this message translates to:
  /// **'Move to the top'**
  String get percolateMoveToTop;

  /// No description provided for @percolateRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get percolateRename;

  /// No description provided for @playNext.
  ///
  /// In en, this message translates to:
  /// **'Play next'**
  String get playNext;

  /// No description provided for @upNext.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get upNext;

  /// No description provided for @playsNext.
  ///
  /// In en, this message translates to:
  /// **'{title} plays next'**
  String playsNext(String title);

  /// No description provided for @startedOver.
  ///
  /// In en, this message translates to:
  /// **'Back at the start'**
  String get startedOver;

  /// No description provided for @signOutUnsent.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Your place in one book hasn’t} other{Your place in {count} books hasn’t}} reached the server yet and would be lost.'**
  String signOutUnsent(int count);

  /// No description provided for @finishedAndOffList.
  ///
  /// In en, this message translates to:
  /// **'Finished, and off your To be Read list'**
  String get finishedAndOffList;

  /// No description provided for @putBack.
  ///
  /// In en, this message translates to:
  /// **'Put back'**
  String get putBack;

  /// No description provided for @toBeReadHow.
  ///
  /// In en, this message translates to:
  /// **'Use the To be Read button on a book’s page, or hold a book’s cover.'**
  String get toBeReadHow;

  /// No description provided for @nextOnList.
  ///
  /// In en, this message translates to:
  /// **'Next on your To be Read list: {title}'**
  String nextOnList(String title);

  /// No description provided for @nothingToAdd.
  ///
  /// In en, this message translates to:
  /// **'Everything left in this series is already on the list.'**
  String get nothingToAdd;

  /// No description provided for @inviteLinkHere.
  ///
  /// In en, this message translates to:
  /// **'Audiobookshelf or Percolate. Invite links work too.'**
  String get inviteLinkHere;

  /// No description provided for @percolateOrEmail.
  ///
  /// In en, this message translates to:
  /// **'or use your email'**
  String get percolateOrEmail;

  /// No description provided for @percolateManageBook.
  ///
  /// In en, this message translates to:
  /// **'Manage this book'**
  String get percolateManageBook;

  /// No description provided for @percolateYourReading.
  ///
  /// In en, this message translates to:
  /// **'Your reading'**
  String get percolateYourReading;

  /// No description provided for @percolateShareLater.
  ///
  /// In en, this message translates to:
  /// **'Saved. It couldn\'t be shared just now: share it from the book\'s Notes tab.'**
  String get percolateShareLater;

  /// No description provided for @percolateAlertsAsk.
  ///
  /// In en, this message translates to:
  /// **'What should we tell you about?'**
  String get percolateAlertsAsk;

  /// No description provided for @percolateAlertsAskBody.
  ///
  /// In en, this message translates to:
  /// **'All off until you choose.'**
  String get percolateAlertsAskBody;

  /// No description provided for @percolateAlertsSkip.
  ///
  /// In en, this message translates to:
  /// **'Continue without'**
  String get percolateAlertsSkip;

  /// No description provided for @percolateAlertsOn.
  ///
  /// In en, this message translates to:
  /// **'Turn these on'**
  String get percolateAlertsOn;

  /// No description provided for @percolateMoreReactions.
  ///
  /// In en, this message translates to:
  /// **'More reactions'**
  String get percolateMoreReactions;

  /// No description provided for @percolatePairScan.
  ///
  /// In en, this message translates to:
  /// **'Scan this with the camera on their phone, with Steeped installed. Or type the code there.'**
  String get percolatePairScan;

  /// No description provided for @percolatePairQr.
  ///
  /// In en, this message translates to:
  /// **'Pairing code as a QR'**
  String get percolatePairQr;

  /// No description provided for @percolatePairConfirm.
  ///
  /// In en, this message translates to:
  /// **'Set up a child\'s account?'**
  String get percolatePairConfirm;

  /// No description provided for @percolatePairConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This phone will be signed in to {server} as a child, with a guardian\'s code. Only carry on if a guardian is showing you this.'**
  String percolatePairConfirmBody(String server);

  /// No description provided for @percolatePairSetUp.
  ///
  /// In en, this message translates to:
  /// **'Set up this phone'**
  String get percolatePairSetUp;

  /// No description provided for @percolateSearchSettings.
  ///
  /// In en, this message translates to:
  /// **'Search settings'**
  String get percolateSearchSettings;

  /// No description provided for @percolateDaysListened.
  ///
  /// In en, this message translates to:
  /// **'Days you listened or read'**
  String get percolateDaysListened;

  /// No description provided for @percolateLongestStreak.
  ///
  /// In en, this message translates to:
  /// **'Longest streak'**
  String get percolateLongestStreak;

  /// No description provided for @percolateBusiestMonth.
  ///
  /// In en, this message translates to:
  /// **'Busiest month'**
  String get percolateBusiestMonth;

  /// No description provided for @percolateMostHeard.
  ///
  /// In en, this message translates to:
  /// **'Most listened to'**
  String get percolateMostHeard;

  /// No description provided for @percolateServerOld.
  ///
  /// In en, this message translates to:
  /// **'Your server needs an update before this app can use it. Ask whoever runs it to update. Books you downloaded still play.'**
  String get percolateServerOld;

  /// No description provided for @percolateSignedOut.
  ///
  /// In en, this message translates to:
  /// **'You were signed out. Please sign in again; your downloads are still here.'**
  String get percolateSignedOut;

  /// No description provided for @percolateUploadFull.
  ///
  /// In en, this message translates to:
  /// **'Not enough space for this upload. Remove one of your books, or ask your admin for more room.'**
  String get percolateUploadFull;

  /// No description provided for @percolateProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get percolateProfile;

  /// No description provided for @percolateMemberSince.
  ///
  /// In en, this message translates to:
  /// **'@{username} · Member since {when}'**
  String percolateMemberSince(String username, String when);

  /// No description provided for @percolateFinishedAll.
  ///
  /// In en, this message translates to:
  /// **'Books finished all time'**
  String get percolateFinishedAll;

  /// No description provided for @percolateEditProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get percolateEditProfile;

  /// No description provided for @percolateWhoSees.
  ///
  /// In en, this message translates to:
  /// **'Who can see what'**
  String get percolateWhoSees;

  /// No description provided for @percolateOwnProfileNote.
  ///
  /// In en, this message translates to:
  /// **'You see everything here. Others see only what you share.'**
  String get percolateOwnProfileNote;

  /// No description provided for @percolateAboutYou.
  ///
  /// In en, this message translates to:
  /// **'About you'**
  String get percolateAboutYou;

  /// No description provided for @percolatePicture.
  ///
  /// In en, this message translates to:
  /// **'Picture'**
  String get percolatePicture;

  /// No description provided for @percolateYourInitial.
  ///
  /// In en, this message translates to:
  /// **'Your initial'**
  String get percolateYourInitial;

  /// No description provided for @percolateColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get percolateColor;

  /// No description provided for @percolateColorNumber.
  ///
  /// In en, this message translates to:
  /// **'Color {number}'**
  String percolateColorNumber(int number);

  /// No description provided for @percolateOnProfile.
  ///
  /// In en, this message translates to:
  /// **'Show on your profile'**
  String get percolateOnProfile;

  /// No description provided for @percolateHideNote.
  ///
  /// In en, this message translates to:
  /// **'Hiding a section only tidies your page. Who can see the things in it is set under Who can see what.'**
  String get percolateHideNote;

  /// No description provided for @percolateSeesStats.
  ///
  /// In en, this message translates to:
  /// **'Reading stats on your profile'**
  String get percolateSeesStats;

  /// No description provided for @percolateSeesReviews.
  ///
  /// In en, this message translates to:
  /// **'New reviews'**
  String get percolateSeesReviews;

  /// No description provided for @percolateSeesShelves.
  ///
  /// In en, this message translates to:
  /// **'New shelves'**
  String get percolateSeesShelves;

  /// No description provided for @percolateSeesWishes.
  ///
  /// In en, this message translates to:
  /// **'New wishes'**
  String get percolateSeesWishes;

  /// No description provided for @percolateShareAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Change the ones you have too?'**
  String get percolateShareAllTitle;

  /// No description provided for @percolateShareAllBody.
  ///
  /// In en, this message translates to:
  /// **'Everything you already have here would be seen by: {who}. Cancel changes only new ones.'**
  String percolateShareAllBody(String who);

  /// No description provided for @percolateShareAll.
  ///
  /// In en, this message translates to:
  /// **'Change them all'**
  String get percolateShareAll;

  /// No description provided for @percolateStatTime.
  ///
  /// In en, this message translates to:
  /// **'Time spent reading'**
  String get percolateStatTime;

  /// No description provided for @percolateStatPages.
  ///
  /// In en, this message translates to:
  /// **'Pages read'**
  String get percolateStatPages;

  /// No description provided for @percolateStatFinished.
  ///
  /// In en, this message translates to:
  /// **'Books finished'**
  String get percolateStatFinished;

  /// No description provided for @percolateStatBestStreak.
  ///
  /// In en, this message translates to:
  /// **'Longest streak'**
  String get percolateStatBestStreak;

  /// No description provided for @percolateStatDays.
  ///
  /// In en, this message translates to:
  /// **'Days read'**
  String get percolateStatDays;

  /// No description provided for @percolateStatPerDay.
  ///
  /// In en, this message translates to:
  /// **'A day, on average'**
  String get percolateStatPerDay;

  /// No description provided for @percolateStatAuthors.
  ///
  /// In en, this message translates to:
  /// **'Authors read'**
  String get percolateStatAuthors;

  /// No description provided for @percolateStatLongest.
  ///
  /// In en, this message translates to:
  /// **'Longest book, pages'**
  String get percolateStatLongest;

  /// No description provided for @percolateLastDays.
  ///
  /// In en, this message translates to:
  /// **'Last {days} days'**
  String percolateLastDays(int days);

  /// No description provided for @percolateAllTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get percolateAllTime;

  /// No description provided for @percolateThisYear.
  ///
  /// In en, this message translates to:
  /// **'This year'**
  String get percolateThisYear;

  /// No description provided for @percolateStatRange.
  ///
  /// In en, this message translates to:
  /// **'Count over'**
  String get percolateStatRange;

  /// No description provided for @percolateChooseStats.
  ///
  /// In en, this message translates to:
  /// **'Choose stats to show'**
  String get percolateChooseStats;

  /// No description provided for @percolatePickThree.
  ///
  /// In en, this message translates to:
  /// **'Pick up to three'**
  String get percolatePickThree;

  /// No description provided for @percolateAboutPages.
  ///
  /// In en, this message translates to:
  /// **'about {count} pages'**
  String percolateAboutPages(int count);

  /// No description provided for @percolatePageCount.
  ///
  /// In en, this message translates to:
  /// **'{count} pages'**
  String percolatePageCount(int count);

  /// No description provided for @percolatePagesField.
  ///
  /// In en, this message translates to:
  /// **'Pages'**
  String get percolatePagesField;

  /// No description provided for @percolatePagesThisYear.
  ///
  /// In en, this message translates to:
  /// **'Pages read this year'**
  String get percolatePagesThisYear;

  /// No description provided for @percolatePagesAllTime.
  ///
  /// In en, this message translates to:
  /// **'Pages read all time'**
  String get percolatePagesAllTime;

  /// No description provided for @percolatePaper.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get percolatePaper;

  /// No description provided for @percolatePaperBook.
  ///
  /// In en, this message translates to:
  /// **'Paper book'**
  String get percolatePaperBook;

  /// No description provided for @percolateAddPaper.
  ///
  /// In en, this message translates to:
  /// **'Add a paper book'**
  String get percolateAddPaper;

  /// No description provided for @percolateAddPaperCopy.
  ///
  /// In en, this message translates to:
  /// **'I have it on paper'**
  String get percolateAddPaperCopy;

  /// No description provided for @percolatePaperSearch.
  ///
  /// In en, this message translates to:
  /// **'Title, author or ISBN'**
  String get percolatePaperSearch;

  /// No description provided for @percolatePaperSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Type a title and author, or the number by the barcode.'**
  String get percolatePaperSearchHint;

  /// No description provided for @percolateInYourLibrary.
  ///
  /// In en, this message translates to:
  /// **'In your library'**
  String get percolateInYourLibrary;

  /// No description provided for @percolateCirclesRead.
  ///
  /// In en, this message translates to:
  /// **'Your circles are reading'**
  String get percolateCirclesRead;

  /// No description provided for @percolateOpenLibrary.
  ///
  /// In en, this message translates to:
  /// **'Open Library'**
  String get percolateOpenLibrary;

  /// No description provided for @percolateSearchOpenLibrary.
  ///
  /// In en, this message translates to:
  /// **'Search Open Library'**
  String get percolateSearchOpenLibrary;

  /// No description provided for @percolateLookupLimited.
  ///
  /// In en, this message translates to:
  /// **'Looking books up online is off for this account. You can still type it in.'**
  String get percolateLookupLimited;

  /// No description provided for @percolateNotListed.
  ///
  /// In en, this message translates to:
  /// **'Not here? Add it to your wish list'**
  String get percolateNotListed;

  /// No description provided for @percolateTypeItIn.
  ///
  /// In en, this message translates to:
  /// **'Type it in myself'**
  String get percolateTypeItIn;

  /// No description provided for @percolateHaveOnPaper.
  ///
  /// In en, this message translates to:
  /// **'You have it on paper'**
  String get percolateHaveOnPaper;

  /// No description provided for @percolateYouHaveThe.
  ///
  /// In en, this message translates to:
  /// **'You have the {format}'**
  String percolateYouHaveThe(String format);

  /// No description provided for @percolateSameStory.
  ///
  /// In en, this message translates to:
  /// **'Is this the same story?'**
  String get percolateSameStory;

  /// No description provided for @percolateSameStoryYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, same as {title}'**
  String percolateSameStoryYes(String title);

  /// No description provided for @percolateSameStoryNo.
  ///
  /// In en, this message translates to:
  /// **'No, a different book'**
  String get percolateSameStoryNo;

  /// No description provided for @percolateLastPage.
  ///
  /// In en, this message translates to:
  /// **'Last page of the story'**
  String get percolateLastPage;

  /// No description provided for @percolateLastPageHint.
  ///
  /// In en, this message translates to:
  /// **'Leave out notes and previews at the back'**
  String get percolateLastPageHint;

  /// No description provided for @percolatePageNow.
  ///
  /// In en, this message translates to:
  /// **'Page you\'re on, if you\'ve started'**
  String get percolatePageNow;

  /// No description provided for @percolateSharePlace.
  ///
  /// In en, this message translates to:
  /// **'Show how far you are'**
  String get percolateSharePlace;

  /// No description provided for @percolateSharePlaceSame.
  ///
  /// In en, this message translates to:
  /// **'To the people who see it in this title already'**
  String get percolateSharePlaceSame;

  /// No description provided for @percolateSharePlaceCircle.
  ///
  /// In en, this message translates to:
  /// **'To {circle}'**
  String percolateSharePlaceCircle(String circle);

  /// No description provided for @percolatePaperAdded.
  ///
  /// In en, this message translates to:
  /// **'{title} added'**
  String percolatePaperAdded(String title);

  /// No description provided for @percolateLogPages.
  ///
  /// In en, this message translates to:
  /// **'Log pages'**
  String get percolateLogPages;

  /// No description provided for @percolateByPage.
  ///
  /// In en, this message translates to:
  /// **'Page'**
  String get percolateByPage;

  /// No description provided for @percolateByPercent.
  ///
  /// In en, this message translates to:
  /// **'Percent'**
  String get percolateByPercent;

  /// No description provided for @percolateByToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get percolateByToday;

  /// No description provided for @percolatePageReached.
  ///
  /// In en, this message translates to:
  /// **'Page you\'ve reached'**
  String get percolatePageReached;

  /// No description provided for @percolatePercentReached.
  ///
  /// In en, this message translates to:
  /// **'Percent you\'ve read'**
  String get percolatePercentReached;

  /// No description provided for @percolatePagesToday.
  ///
  /// In en, this message translates to:
  /// **'Pages read today'**
  String get percolatePagesToday;

  /// No description provided for @percolateMinutesSpent.
  ///
  /// In en, this message translates to:
  /// **'Minutes spent, if you like'**
  String get percolateMinutesSpent;

  /// No description provided for @percolateLastTimePage.
  ///
  /// In en, this message translates to:
  /// **'Last time: page {page} of {pages}, {when}'**
  String percolateLastTimePage(int page, int pages, String when);

  /// No description provided for @percolateLastTimePercent.
  ///
  /// In en, this message translates to:
  /// **'Last time: {percent}, {when}'**
  String percolateLastTimePercent(String percent, String when);

  /// No description provided for @percolatePageOf.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {pages}'**
  String percolatePageOf(int page, int pages);

  /// No description provided for @percolateNextMark.
  ///
  /// In en, this message translates to:
  /// **'Next checkpoint: {label}, {percent}'**
  String percolateNextMark(String label, String percent);

  /// No description provided for @percolateNextMarkPage.
  ///
  /// In en, this message translates to:
  /// **'Next checkpoint: {label}, about page {page}'**
  String percolateNextMarkPage(String label, int page);

  /// No description provided for @percolateIFinished.
  ///
  /// In en, this message translates to:
  /// **'I finished it'**
  String get percolateIFinished;

  /// No description provided for @percolatePlaceSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved. You\'re at {percent}.'**
  String percolatePlaceSaved(String percent);

  /// No description provided for @percolatePagesInCopy.
  ///
  /// In en, this message translates to:
  /// **'Pages in my copy'**
  String get percolatePagesInCopy;

  /// No description provided for @percolateJoinTitle.
  ///
  /// In en, this message translates to:
  /// **'Same story as another book'**
  String get percolateJoinTitle;

  /// No description provided for @percolateLinkBook.
  ///
  /// In en, this message translates to:
  /// **'Link to a book in your library'**
  String get percolateLinkBook;

  /// No description provided for @percolateLinkBookHint.
  ///
  /// In en, this message translates to:
  /// **'So people listening to it or reading it on screen are on the same book'**
  String get percolateLinkBookHint;

  /// No description provided for @percolateLinkBookChosen.
  ///
  /// In en, this message translates to:
  /// **'Your paper copy will be the same book as this'**
  String get percolateLinkBookChosen;

  /// No description provided for @percolateMainCopy.
  ///
  /// In en, this message translates to:
  /// **'Choose the main copy'**
  String get percolateMainCopy;

  /// No description provided for @percolateSplitTitle.
  ///
  /// In en, this message translates to:
  /// **'Not the same story'**
  String get percolateSplitTitle;

  /// No description provided for @percolateSplitTitleBody.
  ///
  /// In en, this message translates to:
  /// **'This copy becomes a title of its own, apart from the others.'**
  String get percolateSplitTitleBody;

  /// No description provided for @percolateSplit.
  ///
  /// In en, this message translates to:
  /// **'Separate'**
  String get percolateSplit;

  /// No description provided for @percolateReadThisFar.
  ///
  /// In en, this message translates to:
  /// **'I\'ve read this far'**
  String get percolateReadThisFar;

  /// No description provided for @percolateScanIsbn.
  ///
  /// In en, this message translates to:
  /// **'Scan the barcode'**
  String get percolateScanIsbn;

  /// No description provided for @percolateScanHint.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at the barcode on the back of the book'**
  String get percolateScanHint;

  /// No description provided for @percolateScanCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get percolateScanCancel;

  /// No description provided for @percolateScanDenied.
  ///
  /// In en, this message translates to:
  /// **'To scan, allow the camera for this app in your phone\'s Settings.'**
  String get percolateScanDenied;

  /// No description provided for @percolateOnPaper.
  ///
  /// In en, this message translates to:
  /// **'{place}, on paper'**
  String percolateOnPaper(String place);

  /// No description provided for @percolateAboutPageYours.
  ///
  /// In en, this message translates to:
  /// **'About page {page} in your copy'**
  String percolateAboutPageYours(int page);

  /// No description provided for @percolateFindBooks.
  ///
  /// In en, this message translates to:
  /// **'Find books'**
  String get percolateFindBooks;

  /// No description provided for @percolateEverything.
  ///
  /// In en, this message translates to:
  /// **'Everything'**
  String get percolateEverything;

  /// No description provided for @percolateAnyForm.
  ///
  /// In en, this message translates to:
  /// **'Any format'**
  String get percolateAnyForm;

  /// No description provided for @percolatePaperback.
  ///
  /// In en, this message translates to:
  /// **'Paperback'**
  String get percolatePaperback;

  /// No description provided for @percolateHardcover.
  ///
  /// In en, this message translates to:
  /// **'Hardcover'**
  String get percolateHardcover;

  /// No description provided for @percolateWhichForm.
  ///
  /// In en, this message translates to:
  /// **'Which would you like?'**
  String get percolateWhichForm;

  /// No description provided for @percolateWhichFormHint.
  ///
  /// In en, this message translates to:
  /// **'Pick none, and any will do.'**
  String get percolateWhichFormHint;

  /// No description provided for @percolateAddToWishes.
  ///
  /// In en, this message translates to:
  /// **'Add to wish list'**
  String get percolateAddToWishes;

  /// No description provided for @percolateOnYourWishes.
  ///
  /// In en, this message translates to:
  /// **'On your wish list'**
  String get percolateOnYourWishes;

  /// No description provided for @percolateTakeOffWishes.
  ///
  /// In en, this message translates to:
  /// **'Take off wish list'**
  String get percolateTakeOffWishes;

  /// No description provided for @percolateOpenMine.
  ///
  /// In en, this message translates to:
  /// **'Open it'**
  String get percolateOpenMine;

  /// No description provided for @percolateDidntAnswer.
  ///
  /// In en, this message translates to:
  /// **'{names} didn\'t answer, so some may be missing.'**
  String percolateDidntAnswer(String names);

  /// No description provided for @percolateEditions.
  ///
  /// In en, this message translates to:
  /// **'Editions'**
  String get percolateEditions;

  /// No description provided for @percolateEditionsHint.
  ///
  /// In en, this message translates to:
  /// **'Pick one if it matters which.'**
  String get percolateEditionsHint;

  /// No description provided for @percolateFromOthers.
  ///
  /// In en, this message translates to:
  /// **'From others'**
  String get percolateFromOthers;

  /// No description provided for @percolateWishGotten.
  ///
  /// In en, this message translates to:
  /// **'You have these'**
  String get percolateWishGotten;

  /// No description provided for @percolateGetOnAppleBooks.
  ///
  /// In en, this message translates to:
  /// **'Get it on Apple Books'**
  String get percolateGetOnAppleBooks;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
