import 'package:flutter_test/flutter_test.dart';
import 'package:praigo_hangouts/features/auth/domain/rules/auth_rules.dart';

void main() {
  group('AuthRules', () {
    test('validates name', () {
      expect(AuthRules.validateName('').failureOrNull?.field, 'name');
      expect(AuthRules.validateName('A').failureOrNull?.field, 'name');
      expect(AuthRules.validateName('Gaurav').isSuccess, isTrue);
    });

    test('validates email', () {
      expect(AuthRules.validateEmail('').failureOrNull?.field, 'email');
      expect(AuthRules.validateEmail('not-an-email').failureOrNull?.field, 'email');
      expect(AuthRules.validateEmail('gaurav@college.edu').isSuccess, isTrue);
    });

    test('validates password between 4 and 8 chars', () {
      expect(AuthRules.validatePassword('').failureOrNull?.field, 'password');
      expect(AuthRules.validatePassword('123').failureOrNull?.field, 'password');
      expect(AuthRules.validatePassword('1234').isSuccess, isTrue);
      expect(AuthRules.validatePassword('12345678').isSuccess, isTrue);
      expect(
        AuthRules.validatePassword('123456789').failureOrNull?.field,
        'password',
      );
    });
  });
}
