# Changelog

Notable changes to Steeped, newest first. Versions follow `pubspec.yaml` (`MAJOR.MINOR.PATCH+BUILD`; see
[RELEASING.md](RELEASING.md)). Keep **Unreleased** current as work lands, and rename it to the version at release.

## Unreleased

### Fixed
- **Slow or unreachable server:** when a stream drops, Steeped waits until the server answers promptly again (up to 30
  minutes) and resumes where it stopped, instead of using up its retries. This also covers a book that fails to start.
  The mini player and Now Playing show that it is reconnecting, you can pause meanwhile, and play retries after it has
  given up.
- Resuming after a stream error no longer jumps back to where you last pressed play.
- **iOS:** loading or resuming a book no longer shows the beginning for a moment, in the app or on the lock screen.
- The End of chapter sleep timer follows the chapter at your playback speed.
- **iOS:** downloaded books play. iOS could not tell what kind of file they were, and lost track of them when an
  app update moved the app's folder. Books already downloaded are fixed in place.
- **History** no longer breaks when a listening session ends after you have opened it.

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
