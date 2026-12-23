import 'dart:ui';

import '../../l10n/l10n.dart';

/// The app's words where there is no screen to ask, such as in a message from
/// the connection itself.
AppLocalizations percolateWords() {
  try {
    return lookupAppLocalizations(PlatformDispatcher.instance.locale);
  } catch (_) {
    // a language the app hasn't got
    return lookupAppLocalizations(const Locale('en'));
  }
}
