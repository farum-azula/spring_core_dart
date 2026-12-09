import 'dart:convert';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_web_dart/spring_web_dart.dart';
import 'package:spring_web_dart/testing.dart';
import 'package:test/test.dart';

// What the generator writes for this class.
class Forecast {
  Forecast(this.city);
  final String city;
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
      ],
      constructor: IntrospectedConstructor<Forecast>(
        parameters: const [
          IntrospectedParameter(
            'city',
            type: ClassType<String>(),
            isRequired: true,
          ),
        ],
        create: (positional, named) => Forecast(positional[0]! as String),
      ),
    ),
  ],
);

void main() {
  test('a client whose mapper wraps and unwraps the root sends wrapped '
      'bodies, typed or not, and reads wrapped answers', () async {
    final server = MockHttpTransport();
    server
        .when(HttpMethod.post, '/v1/forecasts')
        .respondWith(
          (request) => HttpResponse(
            200,
            headers: HttpHeaders({'Content-Type': 'application/json'}),
            body: request.body!,
          ),
        );
    final mapper = ObjectMapper(introspector: _introspector)
        .rebuild()
        .enable(SerializationFeature.wrapRootValue)
        .enable(DeserializationFeature.unwrapRootValue)
        .build();
    final rest = RestClient.builder()
        .baseUrl('https://api.example.org/v1')
        .transport(server)
        .objectMapper(mapper)
        .build();

    final echoed = await rest
        .post()
        .uri('/forecasts')
        .body(Forecast('Lyon'), const ClassType<Forecast>())
        .retrieve()
        .body<Forecast>();
    expect(jsonDecode(utf8.decode(server.lastRequest.body!)), {
      'data': {'city': 'Lyon'},
    });
    expect(echoed.city, 'Lyon');

    await rest
        .post()
        .uri('/forecasts')
        .body(Forecast('Nice'))
        .retrieve()
        .toBodilessEntity();
    expect(jsonDecode(utf8.decode(server.lastRequest.body!)), {
      'data': {'city': 'Nice'},
    });
  });
}
