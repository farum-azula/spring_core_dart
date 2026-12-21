import 'package:spring_boot_starter_edge/spring_boot_starter_edge.dart';
import 'package:spring_ffi_core/spring_ffi_core.dart';

@Introspected()
class Person {
  const Person({required this.name, required this.age});
  final String name;
  final int age;
}

@Introspected()
class Greeting {
  const Greeting({required this.text, required this.adult});
  final String text;
  final bool adult;
}

@FfiExchange('greeter')
abstract interface class Greeter {
  Future<int> add(int a, int b);

  Future<Greeting> greet(Person person);

  Future<int> divide(int a, int b);

  @FfiExchange('count-to')
  Stream<int> countTo(int limit);

  Future<String> crash(String message);

  Future<int> calls();
}

@RestController()
class ModuleController {
  ModuleController(this._greeter);

  final Greeter _greeter;

  @GetMapping('/add')
  Future<Map<String, Object?>> add(
    @RequestParam() int a,
    @RequestParam() int b,
  ) async {
    final sum = await _greeter.add(a, b);
    return {'sum': sum};
  }

  @GetMapping('/greet')
  Future<Greeting> greet(
    @RequestParam() String name,
    @RequestParam() int age,
  ) => _greeter.greet(Person(name: name, age: age));

  @GetMapping('/count')
  Future<List<int>> count(@RequestParam() int limit) =>
      _greeter.countTo(limit).toList();

  @GetMapping('/divide')
  Future<Map<String, Object?>> divide(
    @RequestParam() int a,
    @RequestParam() int b,
  ) async {
    try {
      final quotient = await _greeter.divide(a, b);
      return {'quotient': quotient};
    } on FfiCallException catch (error) {
      return {'error': error.message};
    }
  }

  @GetMapping('/crash')
  Future<Map<String, Object?>> crash() async {
    try {
      await _greeter.crash('on purpose');
      return {'trapped': false};
    } on FfiTrapException {
      final calls = await _greeter.calls();
      return {'trapped': true, 'callsOfTheNewInstance': calls};
    }
  }
}
