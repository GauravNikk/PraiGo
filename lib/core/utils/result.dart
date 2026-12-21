sealed class Result<T, F> {
  const Result();

  bool get isSuccess => this is Success<T, F>;
  bool get isFailure => this is Failure<T, F>;

  T? get valueOrNull => switch (this) {
    Success(:final value) => value,
    Failure() => null,
  };

  F? get failureOrNull => switch (this) {
    Success() => null,
    Failure(:final failure) => failure,
  };
}

final class Success<T, F> extends Result<T, F> {
  const Success(this.value);
  final T value;
}

final class Failure<T, F> extends Result<T, F> {
  const Failure(this.failure);
  final F failure;
}
