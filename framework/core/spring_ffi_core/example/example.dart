// A compiled module in a Spring Boot application: a WebAssembly module
// built from Rust (framework/rust/spring_ffi_test_module) comes with the
// build (example/lib/resources/modules/greeter.wasm) and is configured in
// application.yml. An @FfiExchange interface calls its functions; the
// generator writes its class (dart run build_runner build). Modules run on
// a JavaScript host:
//
//   dart compile js example/example.dart -o /tmp/example.js
//   node -e 'globalThis.self = globalThis; require("/tmp/example.js")'

import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_ffi_core/spring_ffi_core.dart';

import 'spring_gen/example.spring.dart';
import 'spring_gen/log.spring.dart';

/// A person the module greets, written to JSON.
@Introspected()
class Person {
  const Person({required this.name, required this.age});
  final String name;
  final int age;
}

/// The module's greeting, read from JSON.
@Introspected()
class Greeting {
  const Greeting({required this.text, required this.adult});
  final String text;
  final bool adult;
}

/// The functions of the module `greeter`: each method calls the function
/// of its name in snake_case, or of the name it gives.
@FfiExchange('greeter')
abstract interface class Greeter {
  Future<int> add(int a, int b);

  Future<Greeting> greet(Person person);

  Future<Uint8List> reverse(Uint8List data);

  Future<int> checksum(Uint8List data, int seed);

  Future<void> nothing();

  Future<int> optional({int? limit});

  Future<int> divide(int a, int b);

  @FfiExchange('count-to')
  Stream<int> countTo(int limit);

  Stream<Uint8List> chunks(Uint8List data, int size);

  Stream<int> countdown(int from, int failAt);

  @FfiExchange('фыв-фыв')
  Future<String> custom();

  Future<List<int>> random();
}

/// A service over the interface.
@Service()
class Arithmetic {
  Arithmetic(this._greeter);

  final Greeter _greeter;

  Future<int> sumOf(List<int> numbers) async {
    var sum = 0;
    for (final number in numbers) {
      sum = await _greeter.add(sum, number);
    }
    return sum;
  }
}

/// Greets, adds and counts once the application has started; the same
/// module through the interface and through the template.
@Component()
@Log(topic: 'example')
class GreeterTour implements CommandLineRunner {
  GreeterTour(this._greeter, this._arithmetic, this._ffi);

  final Greeter _greeter;
  final Arithmetic _arithmetic;
  final FfiTemplate _ffi;

  @override
  Future<void> run(List<String> args) async {
    final greeting = await _greeter.greet(const Person(name: 'Ada', age: 36));
    log.info(greeting.text); // Hello, Ada!
    final sum = await _arithmetic.sumOf([1, 2, 3]);
    log.info('sum: $sum'); // sum: 6
    await for (final number in _greeter.countTo(3)) {
      log.info('counted: $number'); // 1, 2, 3
    }
    final reversed = await _ffi.call<Uint8List>(
      'greeter',
      'reverse',
      parts: {
        'data': Uint8List.fromList([1, 2, 3]),
      },
    );
    log.info('reversed: $reversed'); // [3, 2, 1]
  }
}

@SpringBootApplication()
Future<void> main(List<String> args) async {
  final context = await springApplication.runAsync(args);
  await context.closeAsync();
}
