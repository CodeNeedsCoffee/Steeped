/// Features whose native half (Kotlin/Swift, manifest entries, permissions)
/// is not in every installed build. Both are on from 1.1.0, which ships their
/// native code; 1.0.1 patches were built with them off.
///
/// Shorebird patches can only change Dart code, so a patch built on top of a
/// store release must not reach native code that release does not have. Each
/// flag stays false until a store release ships that feature's native code,
/// then flips to true in the same change. See docs/OTA_UPDATES.md.
abstract final class NativeFeatures {
  /// Precise sync (on-device speech recognition, `RECORD_AUDIO`):
  /// `PreciseRecognizer.kt` and the `steeped/precise` channel.
  static const preciseSync = true;

  /// Streak reminder notifications: `ReminderReceiver.kt`, the
  /// `steeped/reminders` alarm channel and the `ic_stat_streak` icon.
  static const streakReminders = true;
}
