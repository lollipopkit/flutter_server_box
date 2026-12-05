import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/private_key_info.dart';

void main() {
  test('PrivateKeyInfo implements value equality and hashCode', () {
    final a = PrivateKeyInfo(
      id: 'k1',
      name: 'prod',
      key: 'PEM-1',
      comment: 'ops@host',
    );
    final b = PrivateKeyInfo(
      id: 'k1',
      name: 'prod',
      key: 'PEM-1',
      comment: 'ops@host',
    );
    expect(a, equals(b));
    expect(a.hashCode, equals(b.hashCode));

    expect(a, isNot(equals(a.copyWith(id: 'k2'))));
    expect(a, isNot(equals(a.copyWith(name: 'staging'))));
    expect(a, isNot(equals(a.copyWith(key: 'PEM-2'))));
    expect(a, isNot(equals(a.copyWith(comment: () => null))));
  });
}
