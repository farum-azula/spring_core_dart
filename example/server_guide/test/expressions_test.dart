// The expressions the build compiles, run by the context: @ValidWhen
// through the validator, a @Valid request body (400) and method validation
// (ConstraintViolationException), and expressions that name the beans of
// the starters with their own types (a mapper's, a @Cacheable key's). The
// generator writes spring_gen/expressions/app/expressions_app.spring.dart.
@TestOn('vm')
library;

import 'dart:convert';

import 'package:spring_boot_starter_cache/spring_auto_configuration.dart';
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_boot_starter_web/spring_auto_configuration.dart';
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';
import 'package:test/test.dart';

import 'expressions/app/expressions_app.dart';

SpringApplication _application() => SpringApplication(
  [expressionsBeans],
  autoConfigurations: [
    springBootAutoConfiguration,
    springBootStarterLoggingAutoConfiguration,
    springBootStarterCacheAutoConfiguration,
    springBootStarterWebAutoConfiguration,
  ],
);

final _nine = DateTime.utc(2026, 3, 2, 9);
final _ten = DateTime.utc(2026, 3, 2, 10);

Meeting _meeting({
  DateTime? startsAt,
  DateTime? endsAt,
  String room = 'blue',
  String title = 'Planning',
}) => Meeting()
  ..startsAt = startsAt
  ..endsAt = endsAt
  ..room = room
  ..title = title;

void main() {
  group('@ValidWhen', () {
    final app = springBootTest(
      _application(),
      properties: {'spring.main.banner-mode': 'off'},
    );

    BeanValidator validator() => app.getBean<BeanValidator>();

    test('the validator passes a valid object and one with a null '
        'operand', () {
      expect(
        validator().validateObject(_meeting(startsAt: _nine, endsAt: _ten)),
        isEmpty,
      );
      expect(validator().validateObject(_meeting(startsAt: _nine)), isEmpty);
    });

    test('a false condition is a violation of its field, with its code and '
        'message; one without a field is on the class', () {
      final violations = validator().validateObject(
        _meeting(startsAt: _ten, endsAt: _nine, title: ''),
      );
      expect(
        {
          for (final violation in violations)
            violation.propertyPath: (
              violation.constraint.name,
              violation.message,
            ),
        },
        {
          'endsAt': ('beforeStart', 'must end after it starts'),
          '': ('ValidWhen', 'a meeting needs a title'),
        },
      );
    });

    test('a group: checked when asked for, with a bean of the '
        'application', () {
      final closed = _meeting(startsAt: _nine, endsAt: _ten, room: 'closed');
      expect(validator().validateObject(closed), isEmpty);
      final violation = validator()
          .validateObject(closed, groups: [OnBooking])
          .single;
      expect(violation.propertyPath, 'room');
      expect(violation.constraint.name, 'roomClosed');
    });

    test('a @Valid request body that breaks it is a 400 with the field '
        'error', () async {
      final result = await app.mockMvc
          .perform(
            MockRequestBuilder(HttpMethod.post, '/api/meetings')..json({
              'title': 'Planning',
              'startsAt': '2026-03-02T10:00:00.000Z',
              'endsAt': '2026-03-02T09:00:00.000Z',
            }),
          )
          .andExpect(status: 400, contentType: MediaType.applicationProblemJson)
          .andReturn();
      final errors =
          (jsonDecode(result.response.bodyText) as Map)['errors'] as List;
      expect(errors, [
        containsPair('field', 'endsAt'),
      ]);
      expect(
        (errors.single as Map)['message'],
        'must end after it starts',
      );
      expect(app.getBean<Meetings>().booked, isEmpty);
    });

    test('a valid request body is booked', () async {
      await app.mockMvc
          .perform(
            MockRequestBuilder(HttpMethod.post, '/api/meetings')..json({
              'title': 'Review',
              'startsAt': '2026-03-02T09:00:00.000Z',
              'endsAt': '2026-03-02T10:00:00.000Z',
            }),
          )
          .andExpect(status: 200);
      expect(app.getBean<Meetings>().booked.single.title, 'Review');
    });

    test('method validation of a @Validated bean throws a '
        'ConstraintViolationException', () {
      expect(
        () => app.getBean<Meetings>().book(
          _meeting(startsAt: _ten, endsAt: _nine),
        ),
        throwsA(
          isA<ConstraintViolationException>().having(
            (e) => e.constraintViolations.single.propertyPath,
            'propertyPath',
            'book.meeting.endsAt',
          ),
        ),
      );
    });
  });

  group('expressions naming the beans of the starters', () {
    final app = springBootTest(
      _application(),
      properties: {
        'spring.main.banner-mode': 'off',
        'meetings.label': 'weekly',
        'logging.buffer.capacity': '250',
      },
    );

    test("a mapper reads the context's environment and the logging "
        "starter's LogBuffer with their own types", () {
      final view = app.getBean<MeetingMapper>().toView(_meeting());
      expect(view.title, 'Planning');
      expect(view.label, 'weekly');
      expect(view.logCapacity, 250);
    });

    test('a @Cacheable key calls the ObjectMapper of spring_boot_dart', () {
      final labels = app.getBean<Labels>();
      expect(labels.label('a'), 'label a');
      expect(labels.label('a'), 'label a');
      expect(labels.calls, 1);
      final cache = app.getBean<CacheManager>().getCache('labels')!;
      expect(cache.get('"a"')?.value, 'label a');
    });
  });

  group('a conditional bean of a starter that is absent', () {
    final app = springBootTest(
      _application(),
      properties: {
        'spring.main.banner-mode': 'off',
        'logging.enabled': 'false',
      },
    );

    test('fails the mapping with an error naming the bean and its '
        'condition', () {
      expect(
        () => app.getBean<MeetingMapper>().toView(_meeting()),
        throwsA(
          isA<NoSuchBeanDefinitionException>().having(
            (e) => e.message,
            'message',
            allOf([
              contains("No bean named 'logBuffer'"),
              contains(
                "@ConditionalOnProperty('logging.enabled', matchIfMissing: "
                'true)',
              ),
            ]),
          ),
        ),
      );
    });
  });
}
