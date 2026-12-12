// A ValueConverter bean (a hand-written one, or a generated mapper's
// method) joins the conversion service the context converts with: the
// conversionService bean, or one the context makes when there is none.
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

class Reading {
  const Reading(this.celsius);
  final double celsius;
}

class ReadingView {
  const ReadingView(this.text);
  final String text;
}

// The programmatic equivalent of a mapper's method: a converter bean.
class ReadingConverter extends ValueConverter<Reading, ReadingView> {
  const ReadingConverter();

  @override
  ReadingView convert(Reading source) => ReadingView('${source.celsius} C');
}

class Holder {
  Holder(this.view);
  final ReadingView view;
}

AnnotationConfigApplicationContext _context(
  List<BeanDefinition<Object>> definitions,
) => AnnotationConfigApplicationContext([
  BeanModule('readings', definitions),
], environment: StandardEnvironment(systemEnvironment: {}));

BeanDefinition<ValueConverter<Reading, ReadingView>> _converter() =>
    BeanDefinition<ValueConverter<Reading, ReadingView>>(
      name: 'readingConverter',
      types: const [ValueConverter<Reading, ReadingView>, ValueConverter],
      create: (_) => const ReadingConverter(),
    );

void main() {
  group('ValueConverter', () {
    test('of wraps a function', () {
      final converter = ValueConverter<Reading, ReadingView>.of(
        (reading) => ReadingView('${reading.celsius}'),
      );
      expect(converter.convert(const Reading(21)).text, '21.0');
      expect('$converter', 'ValueConverter<Reading, ReadingView>');
    });

    test('addTo adds it to a registry under its types', () {
      final service = DefaultConversionService();
      const ReadingConverter().addTo(service);
      expect(
        service.convert<ReadingView>(const Reading(3)).text,
        '3.0 C',
      );
    });
  });

  group('the context', () {
    test('makes a conversionService bean with the ValueConverter beans', () {
      final context = _context([_converter()])..refresh();
      final service = context.getBean<ConversionService>();
      expect(service, isNot(same(DefaultConversionService.sharedInstance)));
      expect(
        service.convert<ReadingView>(const Reading(18)).text,
        '18.0 C',
      );
      expect(
        DefaultConversionService.sharedInstance.canConvert(
          const Reading(1),
          ReadingView,
        ),
        isFalse,
      );
      context.close();
    });

    test('adds them to the conversionService bean', () {
      final service = DefaultConversionService();
      final context = _context([
        BeanDefinition<DefaultConversionService>(
          name: 'conversionService',
          types: const [DefaultConversionService, ConversionService],
          create: (_) => service,
        ),
        _converter(),
      ])..refresh();
      expect(context.getBean<ConversionService>(), same(service));
      expect(service.convert<ReadingView>(const Reading(5)).text, '5.0 C');
      context.close();
    });

    test('converts @Value text with the service they joined', () {
      final context = _context([
        _converter(),
        BeanDefinition<ValueConverter<String, Reading>>(
          name: 'textToReading',
          types: const [ValueConverter<String, Reading>, ValueConverter],
          create: (_) => ValueConverter<String, Reading>.of(
            (text) => Reading(double.parse(text)),
          ),
        ),
        BeanDefinition<Holder>(
          name: 'holder',
          create: (r) => Holder(
            r.dependency<ConversionService>().convert(r.value<Reading>('7')),
          ),
        ),
      ])..refresh();
      expect(context.getBean<Holder>().view.text, '7.0 C');
      context.close();
    });

    test('does nothing without ValueConverter beans', () {
      final context = _context([])..refresh();
      expect(context.containsBean('conversionService'), isFalse);
      context.close();
    });

    test('fails when the conversionService bean is no registry', () {
      final context = _context([
        BeanDefinition<_ReadOnly>(
          name: 'conversionService',
          types: const [_ReadOnly, ConversionService],
          create: (_) => _ReadOnly(),
        ),
        _converter(),
      ]);
      expect(
        context.refresh,
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains(
              'The ValueConverter beans readingConverter cannot be added to '
              'the conversionService bean, a _ReadOnly',
            ),
          ),
        ),
      );
    });
  });
}

class _ReadOnly implements ConversionService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
