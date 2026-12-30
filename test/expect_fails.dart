import 'package:flutter_test/flutter_test.dart';

/// Expects [check] to fail with a message that contains [message].
Future<void> expectFails(Future<void> Function() check, String message) =>
    expectLater(
      check,
      throwsA(
        isA<TestFailure>().having(
          (e) => e.message,
          'message',
          contains(message),
        ),
      ),
    );

/// The message [check] fails with.
Future<String?> failureOf(Future<void> Function() check) async {
  try {
    await check();
  } on TestFailure catch (failure) {
    return failure.message;
  }
  fail('the check did not fail');
}
