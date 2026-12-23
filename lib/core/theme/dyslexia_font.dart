import 'package:flutter/material.dart';

/// The same theme with its text in OpenDyslexic, whose weighted letters are
/// harder to mix up.
ThemeData dyslexiaFont(ThemeData theme) {
  TextTheme swap(TextTheme text) => text.apply(fontFamily: 'OpenDyslexic');
  return theme.copyWith(
    textTheme: swap(theme.textTheme),
    primaryTextTheme: swap(theme.primaryTextTheme),
  );
}
