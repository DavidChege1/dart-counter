import 'dart:math';

/// The secret that gives a phone access to a family's history. Anyone who has
/// it can read and add games, so it must be too long to guess: 16 characters
/// from a 31-letter alphabet is about 79 bits.
abstract final class FamilyCode {
  static const length = 16;

  /// Leaves out 0/O and 1/I/L, which are easy to mix up when copying by hand.
  static const _alphabet = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';

  static String generate() {
    final random = Random.secure();
    return [
      for (var i = 0; i < length; i++) _alphabet[random.nextInt(_alphabet.length)],
    ].join();
  }

  /// Cleans up a typed code (case, spaces and dashes don't matter). Returns
  /// null if it can't be a family code.
  static String? parse(String input) {
    final code = input.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    final valid = code.length == length && code.split('').every(_alphabet.contains);
    return valid ? code : null;
  }

  /// `ABCD-EFGH-JKMN-PQRS`, easier to read out and write down.
  static String format(String code) => [
    for (var i = 0; i < code.length; i += 4) code.substring(i, min(i + 4, code.length)),
  ].join('-');
}
