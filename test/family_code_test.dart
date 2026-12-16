import 'package:dart_counter/cloud/family_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FamilyCode', () {
    test('generated codes are valid, distinct and survive formatting', () {
      final codes = {for (var i = 0; i < 200; i++) FamilyCode.generate()};
      expect(codes.length, 200);
      for (final code in codes) {
        expect(FamilyCode.parse(FamilyCode.format(code)), code);
      }
    });

    test('format groups the code in fours', () {
      expect(FamilyCode.format('ABCDEFGHJKMNPQRS'), 'ABCD-EFGH-JKMN-PQRS');
    });

    test('parse ignores case, spaces and dashes', () {
      expect(FamilyCode.parse(' abcd-efgh jkmn-pqrs '), 'ABCDEFGHJKMNPQRS');
    });

    test('parse rejects wrong lengths and characters', () {
      expect(FamilyCode.parse(''), isNull);
      expect(FamilyCode.parse('ABCD-EFGH-JKMN-PQR'), isNull);
      expect(FamilyCode.parse('ABCD-EFGH-JKMN-PQR0'), isNull);
      expect(FamilyCode.parse('ABCD/EFGH/JKMN/P'), isNull);
    });
  });
}
