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

    test('matches exact OpenSSH no-TTY refusal alone', () {
      expect(
        isPasswordChangeRequiredMessage(
          'Password change required but no TTY available.',
        ),
        isTrue,
      );
    });

    test('ignores partial, lowercased, or generic password-change messages', () {
      expect(
        isPasswordChangeRequiredMessage(
          'You are required to change your password immediately '
          '(administrator enforced).',
        ),
        isFalse,
      );
      expect(
        isPasswordChangeRequiredMessage(
          'Your password has expired. Please change your password now.',
        ),
        isFalse,
      );
      expect(
        isPasswordChangeRequiredMessage('password change required'),
        isFalse,
      );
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
