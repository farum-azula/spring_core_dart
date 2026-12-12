// Limit, and what a Pageable is as a Limit and as a ScrollPosition, as
// Spring Data's Limit and Pageable.toLimit/toScrollPosition have them.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

void main() {
  group('Limit', () {
    test('of a number: limited, its max, equal by the number', () {
      const ten = Limit.of(10);
      expect(ten.isLimited, isTrue);
      expect(ten.isUnlimited, isFalse);
      expect(ten.max, 10);
      expect(ten, const Limit.of(10));
      expect(ten.hashCode, const Limit.of(10).hashCode);
      expect(ten, isNot(const Limit.of(11)));
      expect(ten, isNot(const Limit.unlimited()));
      expect('$ten', 'Limit [10]');
    });

    test('unlimited: no max, equal to every unlimited', () {
      const all = Limit.unlimited();
      expect(all.isUnlimited, isTrue);
      expect(all.isLimited, isFalse);
      expect(() => all.max, throwsStateError);
      expect(all, const Limit.unlimited());
      expect(all.hashCode, const Limit.unlimited().hashCode);
      expect('$all', 'Limit [unlimited]');
    });

    test('zero and negative numbers are kept as Spring keeps them', () {
      expect(const Limit.of(0).max, 0);
      expect(const Limit.of(-1).isLimited, isTrue);
    });
  });

  group('Pageable', () {
    test('toLimit: the page size, unlimited when unpaged', () {
      expect(PageRequest.of(3, 20).toLimit(), const Limit.of(20));
      expect(const Pageable.unpaged().toLimit(), const Limit.unlimited());
    });

    test('toScrollPosition: the start for the first page, else after the '
        'last item of the page before', () {
      expect(PageRequest.of(0, 10).toScrollPosition(), ScrollPosition.offset());
      expect(PageRequest.of(0, 10).toScrollPosition().isInitial, isTrue);
      expect(
        PageRequest.of(1, 10).toScrollPosition(),
        ScrollPosition.offset(9),
      );
      expect(
        PageRequest.of(4, 25, Sort.by(['title'])).toScrollPosition(),
        ScrollPosition.offset(99),
      );
    });

    test('toScrollPosition of an unpaged request is a StateError', () {
      expect(
        () => const Pageable.unpaged().toScrollPosition(),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'Cannot create an OffsetScrollPosition from an unpaged request',
          ),
        ),
      );
    });
  });
}
