# Changelog

Notable changes to Steeped, newest first. Versions follow `pubspec.yaml` (`MAJOR.MINOR.PATCH+BUILD`; see
[RELEASING.md](RELEASING.md)). Keep **Unreleased** current as work lands, and rename it to the version at release.

## Unreleased

Planned as 1.2.0.

### Added
- **To be read**, on both kinds of server: one ordered list of books in your library to get to next. Add from a book's
  page or its menu, drag to reorder, swipe to take off (with Undo), or let the app pick one. A finished book leaves the
  list and the next one is offered. It shows as "Next up" on Home and in the car. On Audiobookshelf it is a playlist
  named "To be read", one per library; Percolate needs a server that has the list.
- **Percolate, playing:** speed, skip lengths, sleep timer (end of chapter, time left, fade out) and mobile-data choices
  are the same settings the rest of the app uses, reachable from You; exact speeds; books in Android Auto and CarPlay.
- **Percolate, books:** mark finished, start over; a menu when a cover is held; what to do next when a book ends;
  "Continue" and "Add the rest" on a series; notes on bookmarks; search by narrator and tag; the library remembers its
  sorting, filters and view.
- **Percolate, downloads:** they carry on in the background and after an interruption, show their size first, can be
  cancelled, and cover ebooks and whole series.
- **Percolate, shelves and circles:** shelves have pages of their own (rename, reorder, play, download, add several
  books); a circle opens its book, can change it and can have a date to finish by; wishes can be edited.
- **Percolate, uploads:** a book made of several files goes up in one step, and can be stopped and carried on.
- **Percolate, listening offline** is kept and sent later, with the time it happened.
- **Percolate, sign-in:** "Send the code again", and an invite link can be pasted where the server's address goes.
- **Audiobookshelf:** "Play next" in a book's menu, and a search button on Home's bar.
- **Several servers of both kinds:** one list of Audiobookshelf and Percolate servers and accounts, with add, switch and
  remove. Adding finds out which kind the address is, the app reopens on the one used last, and a Percolate invite link
  adds an account beside the current one. An existing Percolate sign-in and its downloads move into the list.

### Changed
- "Log out" is now "Sign out", and always asks first: what happens to downloads, and whether any listening hasn't
  reached the server yet.
- "Mark not finished" is now "Start over". It asks first and shows only on finished books.
- Percolate notifications open what they are about, and rows open the book or person they show.
- The player's menu no longer repeats the sleep timer and time display that sit beside it.
- Large Percolate libraries load in pages.
- Android no longer includes the app's data in the phone's backups or in transfers to a new phone. After moving phones,
  sign in and download books again; reading days, linked books and settings kept only on the phone start fresh.

## 1.1.0 - 2026-12-14

### Added
- **Linked books:** link an ebook and its audiobook (matched by ASIN, then ISBN, then author and title, with a manual
  search) and switch between them, landing at the matching spot (Settings -> Linked books: Off or Estimated). Read and
  Listen from the book page, the EPUB/PDF/comic readers and Now Playing.
- **Streaks:** one streak for listening and reading, a Home chip (dimmed 0 when there is none), a 7-day dot row and
  longest streak on Stats, an evening at-risk banner, milestone messages, and Settings for the daily bar, forgiveness
  and weekly mode. Reading time is recorded on the device only.
- **Streak reminders** on Android and iOS: an optional daily notification, off by default, with quiet hours and a test
  button. Scheduled on the device; no push service.
- **Precise** linked-book sync on Android and iOS (iOS 26+): the device's own speech recognizer lines up a downloaded
  audiobook with the ebook text. Nothing leaves the device.
- **Ebook reader:** search in the book, time left, a Listen action, and EPUBs whose chapters are split across files no
  longer show only headings.
- **Library icons** from the server in the library picker; one **menu** for Account, Search, Downloads and Settings.
- Reading positions that fail to upload are retried (offline queue).

### Changed
- The battery setting on Android opens the system's battery list instead of asking for an exemption directly (the
  app no longer requests that permission).
- Built with Flutter 3.50.2 (Gradle 9.5.0, Android Gradle Plugin 9.3.1, Kotlin 2.4.20).
- Home bar: the Live badge no longer shows the network type (and its setting is gone); the library picker is icon-only
  when closed.
- "Play all" skips ebook-only books; descriptions show as plain text; the Play button is hidden on ebook-only items.
- The book page refreshes its progress after playback (a rewound book no longer says "Finished").
- Reader settings controls line up at the right edge.

### Fixed
- Stuck mini-player header on older servers; ebook readers marking an audiobook finished; ebook resume landing at the top.
