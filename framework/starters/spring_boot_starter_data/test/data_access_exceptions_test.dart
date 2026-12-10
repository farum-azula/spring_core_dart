// The failures of data that could not be read: where they sit in the
// hierarchy (what retry code repeats, what a caller catches), as Spring's.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

void main() {
  group('DataRetrievalFailureException', () {
    test('is a lasting failure: retry code does not repeat the call', () {
      final error = DataRetrievalFailureException(
        'tasks: the answer is not rows',
      );
      expect(error, isA<NonTransientDataAccessException>());
      expect(error, isNot(isA<TransientDataAccessException>()));
      expect(error, isNot(isA<ConcurrencyFailureException>()));
    });

    test('says its message, and the cause after it', () {
      final cause = StateError('cut short');
      final error = DataRetrievalFailureException(
        'tasks: the answer is not rows',
        cause: cause,
      );
      expect(error.message, 'tasks: the answer is not rows');
      expect(error.cause, same(cause));
      expect(
        error.toString(),
        'DataRetrievalFailureException: tasks: the answer is not rows; '
        'caused by Bad state: cut short',
      );
    });

    test('a wrong number of results is one, as in Spring', () {
      final tooMany = IncorrectResultSizeDataAccessException(1, 2);
      final none = EmptyResultDataAccessException(1);
      expect(tooMany, isA<DataRetrievalFailureException>());
      expect(none, isA<DataRetrievalFailureException>());
      expect(none, isA<IncorrectResultSizeDataAccessException>());
      expect(none, isA<NonTransientDataAccessException>());
      expect(tooMany.message, 'Incorrect result size: expected 1, actual 2');
      expect(none.actualSize, 0);
    });
  });
}
