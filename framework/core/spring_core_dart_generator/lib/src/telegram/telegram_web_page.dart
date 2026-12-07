import 'package:spring_core_dart/core.dart' show Environment;
import 'package:spring_core_dart_generator/src/flutter/web_page_head.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_part.dart';

/// The Telegram starter's part of a Mini App's page (APP-8, APP-16), with
/// `spring.telegram.mini-app.enabled: true`: Telegram's script, then an
/// early script that asks for the full height (unless
/// `spring.telegram.mini-app.expand: false`) and turns off the vertical
/// swipe that closes the app (from Bot API 7.7, unless
/// `spring.telegram.mini-app.vertical-swipes: true`) before Flutter
/// loads, so a swipe during the splash does not close it either; and the
/// Flutter starter's swipe block, whatever
/// `spring.flutter.web.page.swipe-to-close` says, for the clients before
/// 7.7 and Telegram's in-app browser.
final class TelegramWebPage implements WebPagePart {
  /// The part.
  const TelegramWebPage();

  /// Where the block starts.
  static const start = '<!-- spring:page:telegram:start -->';

  /// Where it ends.
  static const end = '<!-- spring:page:telegram:end -->';

  /// Telegram's script, loaded before the app's.
  static const scriptUrl = 'https://telegram.org/js/telegram-web-app.js?65';

  /// The origin of [scriptUrl], for the policy.
  static const scriptOrigin = 'https://telegram.org';

  @override
  String get package => 'spring_boot_starter_telegram';

  @override
  (String, String) get markers => (start, end);

  /// The early script for [expand] and [verticalSwipes]; `null` when it
  /// has nothing to do.
  static String? earlyScript({
    required bool expand,
    required bool verticalSwipes,
  }) {
    if (!expand && verticalSwipes) {
      return null;
    }
    const swipes = "if(w.isVersionAtLeast('7.7')){w.disableVerticalSwipes();}";
    // One piece, as the page has it: a policy hashes the exact text.
    return [
      '(function(){var w=window.Telegram&&window.Telegram.WebApp;',
      'if(!w)return;',
      if (expand) 'w.expand();',
      if (!verticalSwipes) swipes,
      '})();',
    ].join();
  }

  @override
  WebPageBlock? block(Environment environment) {
    String? value(String key) => environment
        .getProperty('spring.telegram.mini-app.$key')
        ?.trim()
        .toLowerCase();
    if (value('enabled') != 'true') {
      return null;
    }
    final verticalSwipes = value('vertical-swipes') == 'true';
    final early = earlyScript(
      expand: value('expand') != 'false',
      verticalSwipes: verticalSwipes,
    );
    return WebPageBlock(
      start: start,
      end: end,
      html: [
        '  $start',
        '  <script src="$scriptUrl"></script>',
        if (early != null) '  <script>$early</script>',
        '  $end',
      ].join('\n'),
      scriptSources: [
        scriptOrigin,
        if (early != null) WebPageHead.hashOf(early),
        if (!verticalSwipes) WebPageHead.hashOf(WebPageHead.swipeScript),
      ],
      keepsPageOpen: !verticalSwipes,
    );
  }
}
