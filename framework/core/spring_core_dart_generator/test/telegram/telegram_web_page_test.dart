// The Telegram starter's part of a Mini App's page (APP-8, APP-16): with
// spring.telegram.mini-app.enabled, Telegram's script, the early script
// and the swipe block, in this order, whatever swipe-to-close says; the
// policy of spa mode allows them; off, or vertical-swipes: true, without
// what it does not need.
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart/core.dart'
    show MapPropertySource, StandardEnvironment;
import 'package:spring_core_dart_generator/src/flutter/web_dev_config_builder.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_head.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_part.dart';
import 'package:spring_core_dart_generator/src/telegram/telegram_web_page.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const _page =
    '<html>\n<head>\n  <title>x</title>\n</head>\n<body></body>\n</html>\n';

StandardEnvironment _environment(Map<String, String> properties) =>
    StandardEnvironment()
      ..propertySources.addLast(MapPropertySource('test', properties));

String _written(Map<String, String> properties, {String page = _page}) {
  final block = const TelegramWebPage().block(_environment(properties));
  final parts = [(part: const TelegramWebPage() as WebPagePart, block: block)];
  return WebPageHead.swipe(
    WebPageParts.apply(page, parts),
    swipeToClose: !(block?.keepsPageOpen ?? false),
  );
}

final class _Files implements WebDevConfigFiles {
  String? content;

  @override
  Future<String?> read(BuildStep buildStep, String package) async => content;

  @override
  Future<void> write(BuildStep buildStep, String package, String text) async =>
      content = text;

  @override
  Future<void> delete(BuildStep buildStep, String package) async =>
      content = null;
}

void main() {
  test("Telegram's script, the early script, the swipe block", () {
    final page = _written({'spring.telegram.mini-app.enabled': 'true'});
    final script = page.indexOf(TelegramWebPage.scriptUrl);
    final early = page.indexOf('w.disableVerticalSwipes()');
    final swipe = page.indexOf(WebPageHead.swipeStart);
    expect(script, greaterThan(0));
    expect(early, greaterThan(script));
    expect(swipe, greaterThan(early));
    expect(page.indexOf('</head>'), greaterThan(swipe));
    expect(page, contains('w.expand();'));
    expect(
      _written({'spring.telegram.mini-app.enabled': 'true'}, page: page),
      page,
    );
  });

  test('a page with the swipe block gets the block before it', () {
    final withSwipe = WebPageHead.swipe(_page, swipeToClose: false);
    final page = _written(
      {'spring.telegram.mini-app.enabled': 'true'},
      page: withSwipe,
    );
    expect(
      page.indexOf(TelegramWebPage.start),
      lessThan(page.indexOf(WebPageHead.swipeStart)),
    );
  });

  test('expand: false, vertical-swipes: true; off removes it', () {
    final noExpand = _written({
      'spring.telegram.mini-app.enabled': 'true',
      'spring.telegram.mini-app.expand': 'false',
    });
    expect(noExpand, isNot(contains('w.expand();')));
    expect(noExpand, contains('disableVerticalSwipes'));
    final swipes = _written({
      'spring.telegram.mini-app.enabled': 'true',
      'spring.telegram.mini-app.vertical-swipes': 'true',
    });
    expect(swipes, isNot(contains('disableVerticalSwipes')));
    expect(swipes, isNot(contains(WebPageHead.swipeStart)));
    expect(swipes, contains('w.expand();'));
    final on = _written({'spring.telegram.mini-app.enabled': 'true'});
    expect(_written(const {}, page: on), _page);
  });

  test('the policy of spa mode allows its scripts', () async {
    final files = _Files();
    await testBuilder(
      WebDevConfigBuilder(files: files),
      {
        'app|pubspec.yaml':
            'name: app\ndependencies:\n'
            '  spring_boot_starter_flutter: any\n'
            '  spring_boot_starter_telegram: any\n',
        'app|lib/app.dart': 'void main() {}',
        'app|lib/resources/application-web.properties':
            'spring.flutter.security.web.mode=spa\n'
            'spring.telegram.mini-app.enabled=true\n',
      },
      rootPackage: 'app',
    );
    final server = (loadYaml(files.content!) as YamlMap)['server'] as YamlMap;
    final policy = [
      for (final header in server['headers'] as YamlList)
        if ((header as YamlMap)['name'] == 'Content-Security-Policy')
          header['value'] as String,
    ].single;
    final scripts = policy
        .split('; ')
        .singleWhere((directive) => directive.startsWith('script-src '))
        .split(' ');
    final early = TelegramWebPage.earlyScript(
      expand: true,
      verticalSwipes: false,
    )!;
    expect(scripts, contains(TelegramWebPage.scriptOrigin));
    expect(scripts, contains(WebPageHead.hashOf(early)));
    expect(scripts, contains(WebPageHead.hashOf(WebPageHead.swipeScript)));
  });
}
