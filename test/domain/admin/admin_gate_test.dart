import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/admin/admin_gate.dart';

void main() {
  test('the console opens only on the web with the claim', () {
    expect(adminGate(enabled: true, isAdmin: true), AdminGate.allow);
  });

  test('without the claim it is denied', () {
    expect(adminGate(enabled: true, isAdmin: false), AdminGate.deny);
  });

  test('while the claim is not known it waits', () {
    expect(adminGate(enabled: true, isAdmin: null), AdminGate.wait);
  });

  test('off the web it is denied, whatever the claim', () {
    expect(adminGate(enabled: false, isAdmin: true), AdminGate.deny);
    expect(adminGate(enabled: false, isAdmin: null), AdminGate.deny);
  });
}
