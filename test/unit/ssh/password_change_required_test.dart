import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/connection_stat.dart';

void main() {
  group('isPasswordChangeRequiredMessage', () {
    test('matches OpenSSH no-TTY expired password refusal', () {
      const output =
          'WARNING: Your password has expired.\n'
          'Password change required but no TTY available.';
      expect(isPasswordChangeRequiredMessage(output), isTrue);
    });

    test('matches PAM immediate password change notice', () {
      const output =
          'You are required to change your password immediately '
          '(administrator enforced).';
      expect(isPasswordChangeRequiredMessage(output), isTrue);
    });

    test('matches expired password message asking for a change', () {
      const output =
          'Your password has expired. Please change your password now.';
      expect(isPasswordChangeRequiredMessage(output), isTrue);
    });

    test('ignores unrelated SSH or script failures', () {
      expect(isPasswordChangeRequiredMessage('Permission denied'), isFalse);
      expect(
        isPasswordChangeRequiredMessage('sh: 1: cannot create /tmp/s: Read-only file system'),
        isFalse,
      );
      expect(isPasswordChangeRequiredMessage(''), isFalse);
    });
  });

  test('ConnectionResult classifies passwordChangeRequired as authFailed', () {
    expect(
      ConnectionResult.fromError(
        const SSHErr(
          type: SSHErrType.passwordChangeRequired,
          message: 'Password change required but no TTY available.',
        ),
      ),
      ConnectionResult.authFailed,
    );
  });
}
