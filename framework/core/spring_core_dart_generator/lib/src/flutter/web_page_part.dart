import 'package:build/build.dart';
import 'package:spring_core_dart/core.dart' show Environment;
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/flutter/web_page_head.dart';

/// A block a package's part writes into the head of a Flutter app's
/// `web/index.html`, between [start] and [end], and what the page's
/// Content-Security-Policy must allow for it.
final class WebPageBlock {
  /// The block [html] (its markers included), the [scriptSources] the
  /// policy's `script-src` needs (an inline script's `'sha256-...'`
  /// hash, an origin), and whether the page must never close on a swipe
  /// ([keepsPageOpen]: the Flutter starter's swipe block is written
  /// whatever `spring.flutter.web.page.swipe-to-close` says).
  const WebPageBlock({
    required this.start,
    required this.end,
    required this.html,
    this.scriptSources = const [],
    this.keepsPageOpen = false,
  });

  /// The block's first marker.
  final String start;

  /// Its last marker.
  final String end;

  /// The block as the page has it, markers included.
  final String html;

  /// What `script-src` needs for it.
  final List<String> scriptSources;

  /// Whether the swipe block goes into the page.
  final bool keepsPageOpen;

  /// What finds the block in a page.
  RegExp get pattern => markersOf(start, end);

  /// What finds a block between [start] and [end] in a page.
  static RegExp markersOf(String start, String end) => RegExp(
    r'\n?[ \t]*' + RegExp.escape(start) + r'[\s\S]*?' + RegExp.escape(end),
  );
}

/// A package's part of a Flutter app's page: the block it writes when the
/// app reaches [package], from the app's configuration as the browser
/// reads it. The page builder writes it before the swipe block, rewrites
/// it on every build and removes it when [block] gives none; the
/// development server's policy allows its scripts.
abstract interface class WebPagePart {
  /// The package whose presence among the app's dependencies brings it.
  String get package;

  /// Its markers, to remove a block written before.
  (String start, String end) get markers;

  /// The block for the configuration [environment]; `null`: none.
  WebPageBlock? block(Environment environment);
}

/// The page parts of the generator; one more entry for a new package.
abstract final class WebPageParts {
  /// The blocks of [parts] the app of [buildStep] has, from
  /// [environment]; a part of a package it does not reach gives none.
  static Future<List<({WebPagePart part, WebPageBlock? block})>> of(
    BuildStep buildStep,
    Environment? environment,
    List<WebPagePart> parts,
  ) async {
    final reachable = await SpringBuilder.reachablePackages(buildStep);
    return [
      for (final part in parts)
        (
          part: part,
          block:
              environment != null &&
                  (reachable == null || reachable.contains(part.package))
              ? part.block(environment)
              : null,
        ),
    ];
  }

  /// [html] with the [blocks] in place: each written before the swipe
  /// block when new (or before `</head>`), rewritten where it is, removed
  /// when its block is `null`.
  static String apply(
    String html,
    List<({WebPagePart part, WebPageBlock? block})> blocks,
  ) {
    var result = html;
    for (final (:part, :block) in blocks) {
      final (start, end) = part.markers;
      final pattern = WebPageBlock.markersOf(start, end);
      if (block != null &&
          !pattern.hasMatch(result) &&
          result.contains(WebPageHead.swipeStart)) {
        final at = result.lastIndexOf(
          '\n',
          result.indexOf(WebPageHead.swipeStart),
        );
        result =
            '${result.substring(0, at)}\n${block.html}'
            '${result.substring(at)}';
        continue;
      }
      result = WebPageHead.place(result, pattern, block?.html);
    }
    return result;
  }
}
