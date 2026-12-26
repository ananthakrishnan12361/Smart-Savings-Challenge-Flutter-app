/// Business-rule violations raised by repositories. The UI maps these to
/// friendly messages.
sealed class DomainFailure implements Exception {
  const DomainFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

class NotFoundFailure extends DomainFailure {
  const NotFoundFailure(super.message);
}

class DuplicateCompletionFailure extends DomainFailure {
  const DuplicateCompletionFailure() : super('This box is already completed.');
}

class AlreadyReversedFailure extends DomainFailure {
  const AlreadyReversedFailure() : super('This entry was already reversed.');
}

class InvalidEntryFailure extends DomainFailure {
  const InvalidEntryFailure(super.message);
}
