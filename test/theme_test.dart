import 'package:dart_counter/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG contrast ratio, from 1 (the same) to 21 (black on white).
double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

void main() {
  for (final (name, theme) in [('dark', DartTheme.dark), ('light', DartTheme.light)]) {
    test('every text colour is easy to read in the $name theme', () {
      final c = theme.colorScheme;
      final pairs = {
        'main button': (c.onPrimaryContainer, c.primaryContainer),
        'checkout button': (c.onTertiaryContainer, c.tertiaryContainer),
        'score button': (c.onSecondaryContainer, c.secondaryContainer),
        'message': (c.onInverseSurface, c.inverseSurface),
        // Text sits on the page, on cards and in dialogs.
        for (final (place, back) in [
          ('page', c.surface),
          ('card', c.surfaceContainerLow),
          ('dialog', c.surfaceContainerHigh),
        ]) ...{
          'text on $place': (c.onSurface, back),
          'quiet text on $place': (c.onSurfaceVariant, back),
          'red text on $place': (c.primary, back),
          'green text on $place': (c.tertiary, back),
          'error on $place': (c.error, back),
        },
        'hint on page': (c.outline, c.surface),
      };
      pairs.forEach((what, pair) {
        expect(_contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5), reason: what);
      });
    });
  }
}
