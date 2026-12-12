// The mapper example of spring_core_dart's README, as written there: a
// mapper with a default expression, and a service injecting it and the
// ConversionService its method joins, with no conversionService bean of
// the application. A scan root of its own, which
// test/mapping_readme_test.dart starts alone and the application of
// test/mapping_readme/readme_application.dart imports. The generator
// writes test/spring_gen/mapping_readme/app/readme_mapper.spring.dart.
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';

import '../../spring_gen/mapping_readme/app/readme_mapper.spring.dart';

@ComponentScan()
final BeanModule readmeMapperBeans = $readmeMapperBeans;

class Note {
  Note(this.title, {this.body});
  final String title;
  final String? body;
}

class NoteView {
  NoteView({required this.title, required this.summary});
  final String title;
  final String summary;
}

@Mapper()
abstract class NoteMapper {
  @PropertyMapping(
    target: 'summary',
    source: 'body',
    defaultExpression: "#note.title + ' (no body)'",
  )
  NoteView toView(Note note);
}

@Service()
class Notes {
  Notes(this.mapper, this.conversions);

  final NoteMapper mapper;
  final ConversionService conversions;

  NoteView view(Note note) => mapper.toView(note);

  // Each method is also a converter of the context.
  NoteView converted(Note note) => conversions.convert<NoteView>(note);
}
