sealed class HangoutFailure {
  const HangoutFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

final class HangoutFullFailure extends HangoutFailure {
  const HangoutFullFailure([super.message = 'This hangout just filled up.']);
}

final class AlreadyJoinedFailure extends HangoutFailure {
  const AlreadyJoinedFailure([
    super.message = "You've already joined this hangout.",
  ]);
}

final class NotJoinedFailure extends HangoutFailure {
  const NotJoinedFailure([
    super.message = "You haven't joined this hangout yet.",
  ]);
}

final class HangoutNotFoundFailure extends HangoutFailure {
  const HangoutNotFoundFailure([
    super.message = "This hangout isn't available anymore.",
  ]);
}

final class HangoutEndedFailure extends HangoutFailure {
  const HangoutEndedFailure([
    super.message = 'This hangout has already ended.',
  ]);
}

final class LateWindowClosedFailure extends HangoutFailure {
  const LateWindowClosedFailure([
    super.message = 'The 5-minute window to join or leave has closed.',
  ]);
}

final class NotAuthorizedFailure extends HangoutFailure {
  const NotAuthorizedFailure([
    super.message = 'Only the host or admin can do this.',
  ]);
}

final class ValidationFailure extends HangoutFailure {
  const ValidationFailure(super.message, {this.field});
  final String? field;
}

final class NetworkFailure extends HangoutFailure {
  const NetworkFailure([
    super.message = 'Could not sync right now. Please try again.',
  ]);
}
