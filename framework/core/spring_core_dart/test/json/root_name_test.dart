import 'dart:convert';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

// The introspections below are what the generator writes for these classes.

class Forecast {
  Forecast(this.city, this.celsius);
  final String city;
  final int celsius;
}

class Station {
  Station(this.name);
  final String name;
}

class Report {
  Report(this.forecast);
  final Forecast forecast;
}

// A wrapped list: a class whose JSON is its list (@JsonValue).
class Forecasts {
  Forecasts(this.items);
  final List<Forecast> items;
}

final _introspector = Introspector(
  introspections: [
    Introspection<Forecast>(
      className: 'Forecast',
      annotations: const [JsonRootName('data')],
      properties: [
        IntrospectedProperty<Forecast>(
          'city',
          type: String,
          get: (forecast) => forecast.city,
        ),
        IntrospectedProperty<Forecast>(
          'celsius',
          type: int,
          get: (forecast) => forecast.celsius,
        ),
      ],
      constructor: IntrospectedConstructor<Forecast>(
        parameters: const [
          IntrospectedParameter(
            'city',
            type: ClassType<String>(),
            isRequired: true,
          ),
          IntrospectedParameter(
            'celsius',
            type: ClassType<int>(),
            isRequired: true,
          ),
        ],
        create: (positional, named) =>
            Forecast(positional[0]! as String, positional[1]! as int),
      ),
    ),
    Introspection<Station>(
      className: 'Station',
      properties: [
        IntrospectedProperty<Station>(
          'name',
          type: String,
          get: (station) => station.name,
        ),
      ],
      constructor: IntrospectedConstructor<Station>(
        parameters: const [
          IntrospectedParameter(
            'name',
            type: ClassType<String>(),
            isRequired: true,
          ),
        ],
        create: (positional, named) => Station(positional[0]! as String),
      ),
    ),
    Introspection<Report>(
      className: 'Report',
      properties: [
        IntrospectedProperty<Report>(
          'forecast',
          type: Forecast,
          get: (report) => report.forecast,
        ),
      ],
      constructor: IntrospectedConstructor<Report>(
        parameters: const [
          IntrospectedParameter(
            'forecast',
            type: ClassType<Forecast>(),
            isRequired: true,
          ),
        ],
        create: (positional, named) => Report(positional[0]! as Forecast),
      ),
    ),
    Introspection<Forecasts>(
      className: 'Forecasts',
      annotations: const [JsonRootName('data')],
      properties: [
        IntrospectedProperty<Forecasts>(
          'items',
          typeInfo: const ListType<Forecast>(ClassType<Forecast>()),
          get: (forecasts) => forecasts.items,
          annotations: const [JsonValue()],
        ),
      ],
      constructor: IntrospectedConstructor<Forecasts>(
        parameters: const [
          IntrospectedParameter(
            'items',
            type: ListType<Forecast>(ClassType<Forecast>()),
            isRequired: true,
          ),
        ],
        create: (positional, named) =>
            Forecasts(positional[0]! as List<Forecast>),
      ),
    ),
  ],
);

const _wrapped = '{"data": {"city": "Lyon", "celsius": 21}}';

void main() {
  final plain = ObjectMapper(introspector: _introspector);
  final unwrapping = plain
      .rebuild()
      .enable(DeserializationFeature.unwrapRootValue)
      .build();
  final wrapping = plain
      .rebuild()
      .enable(SerializationFeature.wrapRootValue)
      .build();

  group('off by default', () {
    test('the annotation alone changes nothing', () {
      expect(
        plain.isEnabled(DeserializationFeature.unwrapRootValue),
        isFalse,
      );
      expect(plain.isEnabled(SerializationFeature.wrapRootValue), isFalse);
      expect(
        plain.readValue<Forecast>('{"city": "Lyon", "celsius": 21}').city,
        'Lyon',
      );
      expect(jsonDecode(plain.writeValueAsString(Forecast('Lyon', 21))), {
        'city': 'Lyon',
        'celsius': 21,
      });
    });

    test('the features are kept by rebuild and set by the builder', () {
      expect(
        unwrapping.rebuild().build().isEnabled(
          DeserializationFeature.unwrapRootValue,
        ),
        isTrue,
      );
      expect(
        JsonMapper.builder()
            .enable(SerializationFeature.wrapRootValue)
            .build()
            .wrapRootValue,
        isTrue,
      );
    });
  });

  group('unwrapRootValue', () {
    test('reads the object out of the property its @JsonRootName names', () {
      final forecast = unwrapping.readValue<Forecast>(_wrapped);
      expect(forecast.city, 'Lyon');
      expect(forecast.celsius, 21);
    });

    test('decoded JSON and a JsonNode are unwrapped as text is', () {
      final decoded = jsonDecode(_wrapped);
      expect(unwrapping.treeToValue<Forecast>(decoded).city, 'Lyon');
      expect(
        unwrapping.treeToValue<Forecast>(JsonNode.from(decoded)).celsius,
        21,
      );
    });

    test('a class without @JsonRootName is wrapped in its name', () {
      expect(
        unwrapping.readValue<Station>('{"Station": {"name": "North"}}').name,
        'North',
      );
    });

    test('only the root: the same class nested, or in a list, is not', () {
      final report = unwrapping.readValue<Report>(
        '{"Report": {"forecast": {"city": "Lyon", "celsius": 21}}}',
      );
      expect(report.forecast.city, 'Lyon');
      final forecasts = unwrapping.readList<Forecast>(
        '[{"city": "Lyon", "celsius": 21}]',
      );
      expect(forecasts.single.celsius, 21);
    });

    test('a wrapped list: a class whose @JsonValue is the list', () {
      final forecasts = unwrapping.readValue<Forecasts>(
        '{"data": [{"city": "Lyon", "celsius": 21}]}',
      );
      expect(forecasts.items.single.city, 'Lyon');
      expect(jsonDecode(wrapping.writeValueAsString(forecasts)), {
        'data': [
          {'city': 'Lyon', 'celsius': 21},
        ],
      });
    });

    test('a null root reads as null', () {
      expect(unwrapping.readValue<Forecast?>('null'), isNull);
    });

    test('another name, more properties or another shape fail, naming the '
        'wrapper and why', () {
      expect(
        () => unwrapping.readValue<Forecast>('{"result": {"city": "Lyon"}}'),
        throwsA(
          isA<JsonMappingException>().having(
            (error) => error.message,
            'message',
            "expected an object whose single property 'data' wraps the "
                'Forecast (DeserializationFeature.unwrapRootValue), got an '
                "object with the properties 'result'",
          ),
        ),
      );
      expect(
        () => unwrapping.readValue<Forecast>(
          '{"data": {"city": "Lyon", "celsius": 21}, "meta": {}}',
        ),
        throwsA(
          isA<JsonMappingException>().having(
            (error) => error.message,
            'message',
            endsWith("got an object with the properties 'data', 'meta'"),
          ),
        ),
      );
      expect(
        () => unwrapping.readValue<Forecast>('{}'),
        throwsA(
          isA<JsonMappingException>().having(
            (error) => error.message,
            'message',
            endsWith('got an object with no properties'),
          ),
        ),
      );
      expect(
        () => unwrapping.readValue<Forecast>('[]'),
        throwsA(
          isA<JsonMappingException>().having(
            (error) => error.message,
            'message',
            endsWith('got a list'),
          ),
        ),
      );
    });

    test('an error inside the wrapper has the path through it', () {
      expect(
        () => unwrapping.readValue<Forecast>(
          '{"data": {"city": "Lyon", "celsius": "warm"}}',
        ),
        throwsA(
          isA<JsonMappingException>().having(
            (error) => error.path,
            'path',
            'data.celsius',
          ),
        ),
      );
    });
  });

  group('wrapRootValue', () {
    test('writes the object in the property its @JsonRootName names', () {
      expect(jsonDecode(wrapping.writeValueAsString(Forecast('Lyon', 21))), {
        'data': {'city': 'Lyon', 'celsius': 21},
      });
      expect(jsonDecode(wrapping.writeValueAsString(Station('North'))), {
        'Station': {'name': 'North'},
      });
    });

    test('the declared type names the wrapper', () {
      expect(
        jsonDecode(
          wrapping.writeValueAsString(
            Forecast('Lyon', 21),
            const ClassType<Forecast>(),
          ),
        ),
        {
          'data': {'city': 'Lyon', 'celsius': 21},
        },
      );
    });

    test('lists, plain values, null and valueToTree are not wrapped', () {
      expect(jsonDecode(wrapping.writeValueAsString([Forecast('Lyon', 21)])), [
        {'city': 'Lyon', 'celsius': 21},
      ]);
      expect(wrapping.writeValueAsString('text'), '"text"');
      expect(wrapping.writeValueAsString(null), 'null');
      expect(wrapping.valueToTree(Forecast('Lyon', 21)), {
        'city': 'Lyon',
        'celsius': 21,
      });
    });

    test('a wrapping mapper and an unwrapping one round-trip', () {
      final both = wrapping
          .rebuild()
          .enable(DeserializationFeature.unwrapRootValue)
          .build();
      final json = both.writeValueAsString(Forecast('Lyon', 21));
      expect(both.readValue<Forecast>(json).celsius, 21);
    });

    test('convertValue neither wraps nor unwraps', () {
      final both = wrapping
          .rebuild()
          .enable(DeserializationFeature.unwrapRootValue)
          .build();
      final copy = both.convertValue<Forecast>(Forecast('Lyon', 21));
      expect(copy.city, 'Lyon');
    });
  });

  group('withRootName', () {
    test('a reader unwraps any root under its name, features off', () {
      final reader = plain.reader().withRootName('items');
      final forecasts = reader.readList<Forecast>(
        '{"items": [{"city": "Lyon", "celsius": 21}]}',
      );
      expect(forecasts.single.city, 'Lyon');
      expect(
        reader.readValue<Forecast>(
          '{"items": {"city": "Lyon", "celsius": 21}}',
        ),
        isA<Forecast>(),
      );
    });

    test("a reader's name wins over the class's", () {
      expect(
        () => unwrapping
            .reader()
            .withRootName('items')
            .readValue<Forecast>(
              _wrapped,
            ),
        throwsA(
          isA<JsonMappingException>().having(
            (error) => error.message,
            'message',
            contains(
              "single property 'items' wraps the Forecast "
              '(ObjectReader.withRootName)',
            ),
          ),
        ),
      );
    });

    test('a writer wraps any root under its name, features off', () {
      final writer = plain.writer().withRootName('items');
      expect(jsonDecode(writer.writeValueAsString([Forecast('Lyon', 21)])), {
        'items': [
          {'city': 'Lyon', 'celsius': 21},
        ],
      });
      expect(writer.writeValueAsString(null), 'null');
    });

    test('an empty name is refused', () {
      expect(() => plain.reader().withRootName(''), throwsArgumentError);
      expect(() => plain.writer().withRootName(''), throwsArgumentError);
    });
  });
}
