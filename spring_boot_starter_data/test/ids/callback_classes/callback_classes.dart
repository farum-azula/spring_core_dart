// Entity callback classes the tests register in code. They are in a
// library the build reads, so its module's EntityCallbackTypes bean knows
// their entity types: Dart cannot read a class's type argument at run
// time.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

import '../../../example/example.dart';
import '../../spring_gen/ids/callback_classes/callback_classes.spring.dart';

/// The module of the classes: its only bean is their EntityCallbackTypes.
@ComponentScan()
final BeanModule callbackClasses = $callbackClasses;

/// A book of a kind the application makes; not an entity of its own.
class SpecialBook extends Book {
  SpecialBook() : super(title: 'special', year: 2000);
}

/// A callback for the special books only.
class SpecialBooksOnly implements BeforeSaveCallback<SpecialBook> {
  final List<String> seen = [];

  @override
  SpecialBook onBeforeSave(SpecialBook aggregate) {
    seen.add(aggregate.title);
    return aggregate;
  }
}

/// A callback for every aggregate, as Spring applications write one.
class EveryAggregate implements BeforeSaveCallback<Object> {
  final List<String> seen = [];

  @override
  Object onBeforeSave(Object aggregate) {
    seen.add('${aggregate.runtimeType}');
    return aggregate;
  }
}

/// A callback for the books, which logs their titles.
class BookTitles implements BeforeSaveCallback<Book> {
  BookTitles(this.log);

  final List<String> log;

  @override
  Book onBeforeSave(Book aggregate) {
    log.add(aggregate.title);
    return aggregate;
  }
}

/// A callback of order 5 for the books.
class OrderedTitles implements BeforeSaveCallback<Book>, Ordered {
  OrderedTitles(this.log);

  final List<String> log;

  @override
  int get order => 5;

  @override
  Book onBeforeSave(Book aggregate) {
    log.add('class 5');
    return aggregate;
  }
}

/// A base for callbacks of every aggregate; its subclasses may be in
/// libraries the build does not read.
abstract class EveryConversion implements BeforeConvertCallback<Object> {}
