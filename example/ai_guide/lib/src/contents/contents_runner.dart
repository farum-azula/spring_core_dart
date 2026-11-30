// A run without a chapter: the list of chapters and how to run one.
//
//   dart run bin/main.dart
//
// `default` is the profile Spring activates when no other one is: without
// --spring.profiles.active this is the only runner, and no chapter's beans
// are made.
import 'package:ai_guide/spring_gen/src/app.spring.dart';
import 'package:ai_guide/src/contents/chapter.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

@Component()
@Profile(['default'])
@Log()
class ContentsRunner implements ApplicationRunner {
  @override
  Future<void> run(ApplicationArguments args) async {
    final width = chapters
        .map((chapter) => chapter.profile.length)
        .reduce((a, b) => a > b ? a : b);
    log.info(
      [
        'The AI guide: Spring AI on a local Ollama, a chapter per profile.',
        'Run one from example/ai_guide:',
        '  dart run bin/main.dart --spring.profiles.active=<chapter>',
        'The chapters:',
        for (final chapter in chapters)
          '  ${chapter.profile.padRight(width)}  ${chapter.shows}',
      ].join('\n'),
    );
  }
}
