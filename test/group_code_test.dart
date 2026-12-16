import 'package:dart_counter/cloud/group_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GroupCode', () {
    test('generated codes are valid, distinct and survive formatting', () {
      final codes = {for (var i = 0; i < 200; i++) GroupCode.generate()};
      expect(codes.length, 200);
      for (final code in codes) {
        expect(GroupCode.parse(GroupCode.format(code)), code);
      }
    });

    test('format groups the code in fours', () {
      expect(GroupCode.format('ABCDEFGHJKMNPQRS'), 'ABCD-EFGH-JKMN-PQRS');
    });

    test('parse ignores case, spaces and dashes', () {
      expect(GroupCode.parse(' abcd-efgh jkmn-pqrs '), 'ABCDEFGHJKMNPQRS');
    });

    test('parse rejects wrong lengths and characters', () {
      expect(GroupCode.parse(''), isNull);
      expect(GroupCode.parse('ABCD-EFGH-JKMN-PQR'), isNull);
      expect(GroupCode.parse('ABCD-EFGH-JKMN-PQR0'), isNull);
      expect(GroupCode.parse('ABCD/EFGH/JKMN/P'), isNull);
    });
  });
}
