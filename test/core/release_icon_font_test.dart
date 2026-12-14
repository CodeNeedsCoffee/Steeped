import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Icons whose glyphs are in the MaterialIcons font of the store release that
/// patches currently target (1.0.1+1001). Flutter tree-shakes that font, and
/// a Shorebird patch cannot change it, so code in a patch may only use these;
/// anything else draws as an empty box. Use `PatchIcon` (lib/core/
/// patch_icons.dart) for new icons. Refresh this list after each store
/// release with the steps in docs/OTA_UPDATES.md.
const releaseIcons = {
  'access_time',
  'account_circle_outlined',
  'add',
  'arrow_back',
  'arrow_back_ios_new_rounded',
  'arrow_downward',
  'arrow_drop_down',
  'arrow_left',
  'arrow_right',
  'arrow_upward',
  'article_outlined',
  'audiotrack',
  'bar_chart_outlined',
  'battery_charging_full_outlined',
  'bedtime',
  'bedtime_outlined',
  'bookmark',
  'bookmark_border',
  'bookmark_outline',
  'broken_image',
  'cancel',
  'cancel_outlined',
  'check',
  'check_circle',
  'check_circle_outline',
  'chevron_right',
  'circle',
  'circle_outlined',
  'clear',
  'close',
  'cloud_off',
  'collections_bookmark_outlined',
  'delete_outline',
  'delete_sweep_outlined',
  'dns_outlined',
  'done',
  'download_done',
  'download_done_outlined',
  'download_outlined',
  'drag_handle',
  'edit_outlined',
  'equalizer',
  'error_outline',
  'expand_more',
  'filter_alt',
  'filter_alt_outlined',
  'folder_outlined',
  'format_color_fill',
  'grid_view',
  'history',
  'info_outline',
  'keyboard_arrow_down',
  'keyboard_arrow_up',
  'keyboard_control',
  'keyboard_outlined',
  'library_books',
  'library_books_outlined',
  'list',
  'lock_outline',
  'logout',
  'menu',
  'menu_book',
  'menu_book_outlined',
  'more_horiz',
  'more_vert',
  'music_note',
  'music_note_outlined',
  'my_library_books',
  'my_library_books_outlined',
  'palette_outlined',
  'pause',
  'pause_circle_filled',
  'person_outline',
  'play_arrow',
  'play_circle_fill',
  'play_circle_filled',
  'play_circle_outline',
  'playlist_add',
  'podcasts',
  'queue_music',
  'radio_button_off',
  'radio_button_unchecked',
  'remove_circle_outline',
  'replay',
  'restart_alt',
  'rss_feed',
  'search',
  'settings_outlined',
  'sort',
  'sync_outlined',
  'sync_problem_outlined',
  'system_update_outlined',
  'text_fields',
  'timer_outlined',
  'tune',
  'upload_outlined',
  'view_list',
  'warning_amber_outlined',
  'warning_amber_rounded',
};

void main() {
  test('lib/ only uses icons the release icon font contains', () {
    final used = <String, Set<String>>{};
    final icon = RegExp(r'\bIcons\.(\w+)');
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      // Comments (like the generated PatchIcons docs) do not draw anything.
      final code = f.readAsStringSync().replaceAll(RegExp(r'//.*'), '');
      for (final m in icon.allMatches(code)) {
        used.putIfAbsent(m[1]!, () => {}).add(f.path);
      }
    }
    final missing = {
      for (final e in used.entries)
        if (!releaseIcons.contains(e.key)) e.key: e.value,
    };
    expect(missing, isEmpty, reason: 'Not in the release icon font');
  });
}
