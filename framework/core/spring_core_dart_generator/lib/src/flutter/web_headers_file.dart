/// A line the build writes into a rule of the host's headers file, and the
/// configuration it comes from: `Name: value`, or `! Name` (Cloudflare's,
/// which takes off what an earlier rule of the same files set).
typedef HeaderLine = ({String text, String source});

/// A rule the build writes into the host's headers file: the [lines] for
/// the files of [path] (`/*`, `/assets/*`).
///
/// [level] is its place among the build's rules: a rule of a lower level
/// matches the files of a higher one too, so it must come first, as the
/// rule that comes last has the last word on a header both set.
final class HeadersRule {
  /// A rule of [lines] for [path] at [level].
  const HeadersRule(this.path, this.lines, {this.level = 0});

  /// The path pattern, as the file writes it.
  final String path;

  /// The lines, in order.
  final List<HeaderLine> lines;

  /// Its place among the build's rules, the most general first.
  final int level;
}

/// The app's `web/_headers`, the headers file of Cloudflare Pages, which
/// `flutter build web` copies into the build, with the rules the build
/// writes from the configuration.
///
/// The host keeps one rule per path pattern: it reads the file into an
/// object keyed by the pattern, so a second rule of `/*` takes the place
/// of the first, whose headers are then not sent. Rules of different
/// patterns all apply to a file they match, in the order their patterns
/// first appear (Workers Static Assets sorts them by pattern instead); a
/// header two of them set is sent with both values, unless the later one
/// takes it off first (`! Cache-Control`).
///
/// So the build never writes a rule for a pattern the file has: its lines
/// for that pattern go into the app's own rule, between [start] and [end]
/// (comment lines, which the host skips inside a rule as anywhere else),
/// and a rule of a pattern the app has none of goes into a block between
/// the same markers, where the order of the rules needs it: after the
/// app's rules of the patterns that match more files and before those that
/// match fewer, at the end of the file when none comes after. Every build
/// replaces exactly what is between the markers, removes it when the
/// configuration has nothing to write, and gives the same bytes for the
/// same file and configuration; the rest of the file is the app's and kept
/// as it is, its line breaks (`\r\n` too) included.
///
/// Spring has no counterpart: a Spring Boot server sends the headers
/// itself.
abstract final class WebHeadersFile {
  /// The file, below the app's directory.
  static const path = 'web/_headers';

  /// Where the build's lines start: in a rule of the app, or before rules
  /// of its own.
  static const start = '# spring:headers:start';

  /// Where they end.
  static const end = '# spring:headers:end';

  /// The longest line the host reads: it skips a longer one, so the
  /// header is not sent.
  static const maxLineLength = 2000;

  // The markers of the block of 0.11, which held the cache rules alone and
  // wrote a second rule of `/*`; a build replaces it.
  static const _oldStart = '# spring:cache:start';
  static const _oldEnd = '# spring:cache:end';

  static const Set<String> _markers = {start, end, _oldStart, _oldEnd};

  // A line the host reads as a path (`/...`, `https://...`), as Cloudflare's
  // parser tells one.
  static final _pathLine = RegExp(r'^(\S+://|/)');

  /// [headers] (the file's text, `null` when there is none) with the lines
  /// of [rules] (several rules of one path are one rule, their lines in
  /// order) in place of what the build wrote before; without them when
  /// [rules] is empty. An empty text when the build's lines were all the
  /// file had, so the file need not be there.
  ///
  /// `null` when the file cannot take the rules, each reason told to
  /// [problem] (the file is then left as it is): a marker without its
  /// pair, a header the app's rule of a pattern sets itself as well, the
  /// app's rules of two of the patterns in the wrong order, one header from
  /// two sources of the configuration, a line longer than [maxLineLength].
  /// Two rules of one pattern in the app's file are told to [warning]: the
  /// host keeps only the last, where the first is, and the build writes
  /// into the last.
  static String? apply(
    String? headers,
    List<HeadersRule> rules, {
    required void Function(String message) problem,
    void Function(String message)? warning,
  }) {
    final text = headers ?? '';
    final file = _HeadersText.parse(text, problem);
    if (file == null) {
      return null;
    }
    if (!file.written && rules.isEmpty) {
      return text;
    }
    final problems = <String>[];
    final merged = _merged(rules, problems.add);
    final result = file.withRules(
      merged,
      problem: problems.add,
      warning: warning ?? (_) {},
    );
    if (problems.isNotEmpty) {
      problems.forEach(problem);
      return null;
    }
    return result;
  }

  // One rule per path, in the order the paths first come, the lines of
  // each in order; a header two sources set, and a line the host would
  // skip, go to [problem].
  static List<_Rule> _merged(
    List<HeadersRule> rules,
    void Function(String message) problem,
  ) {
    final byPath = <String, _Rule>{};
    for (final rule in rules) {
      (byPath[rule.path] ??= _Rule(rule.path, rule.level, [])).lines.addAll(
        rule.lines,
      );
    }
    for (final rule in byPath.values) {
      final sources = <String, String>{};
      for (final (:text, :source) in rule.lines) {
        if (text.length > maxLineLength) {
          problem(
            'the line of ${_nameOf(text) ?? text} the build writes for '
            '${rule.path} from $source is ${text.length} characters long, '
            'and the host skips a line over $maxLineLength characters (the '
            'header would not be sent): shorten the value.',
          );
        }
        final name = _nameOf(text)?.toLowerCase();
        if (name == null) {
          continue;
        }
        final other = sources.putIfAbsent(name, () => source);
        if (other != source) {
          problem(
            '${_nameOf(text)} of ${rule.path} comes from $other and from '
            '$source: keep one of them.',
          );
        }
      }
    }
    return byPath.values.toList();
  }

  // The name of the header a `Name: value` line sets; `null` for `! Name`.
  static String? _nameOf(String line) {
    final text = line.trim();
    final colon = text.indexOf(':');
    return colon <= 0 || text.startsWith('!')
        ? null
        : text.substring(0, colon).trim();
  }

  // The comment after a start marker: where the lines come from.
  static String _comment(Iterable<HeaderLine> lines) {
    final sources = {for (final line in lines) line.source}.toList();
    final named = sources.length == 1
        ? sources.single
        : '${sources.sublist(0, sources.length - 1).join(', ')} and '
              '${sources.last}';
    return '# Generated from $named on every build: change the '
        'configuration, not these lines.';
  }
}

// A rule of the build, its lines from every source.
final class _Rule {
  _Rule(this.path, this.level, this.lines);

  final String path;
  final int level;
  final List<HeaderLine> lines;
}

enum _Kind { blank, comment, path, header }

// A line of the file without its line break (a `\r` kept), its number in
// the file and what it is.
typedef _Line = ({String text, int number, _Kind kind});

// A rule of the app: the index of its path line, its pattern, the index of
// its last header line (its path line when it has none), the index of the
// next path line (or the end) and the indent of its headers.
typedef _AppRule = ({int at, String path, int last, int next, String indent});

// The file without what the build wrote: the app's lines, and where the
// build's blocks and its lines in the app's rules were (the index of the
// app's line they came before).
final class _HeadersText {
  _HeadersText._(
    this._lines,
    this._blocks,
    this._sections,
    this._eol,
    this.written,
  );

  final List<_Line> _lines;
  final List<int> _blocks;
  final List<int> _sections;

  // The line break the build's lines get: the file's.
  final String _eol;

  /// Whether the file has lines the build wrote.
  final bool written;

  static _Kind _kindOf(String line) {
    final text = line.trim();
    if (text.isEmpty) {
      return _Kind.blank;
    }
    if (text.startsWith('#')) {
      return _Kind.comment;
    }
    return WebHeadersFile._pathLine.hasMatch(text) ? _Kind.path : _Kind.header;
  }

  // The file of [text] read; `null` when a marker has no pair (told to
  // [problem]).
  static _HeadersText? parse(String text, void Function(String) problem) {
    final raw = text.isEmpty ? <String>[] : text.split('\n');
    final terminated = text.endsWith('\n');
    if (terminated) {
      raw.removeLast();
    }
    final lines = [
      for (final (index, line) in raw.indexed)
        (text: line, number: index + 1, kind: _kindOf(line)),
    ];
    // The build's lines: (first, last, whether they hold rules).
    final regions = <(int, int, bool)>[];
    for (var i = 0; i < lines.length; i++) {
      final marker = lines[i].text.trim();
      if (marker == WebHeadersFile.end || marker == WebHeadersFile._oldEnd) {
        problem(
          'line ${i + 1} has $marker without a start before it: delete it, '
          'or put back the start the build wrote, and build again.',
        );
        return null;
      }
      if (marker != WebHeadersFile.start &&
          marker != WebHeadersFile._oldStart) {
        continue;
      }
      final close = marker == WebHeadersFile.start
          ? WebHeadersFile.end
          : WebHeadersFile._oldEnd;
      var rules = marker == WebHeadersFile._oldStart;
      var j = i + 1;
      for (; j < lines.length; j++) {
        final inner = lines[j].text.trim();
        if (inner == close) {
          break;
        }
        if (WebHeadersFile._markers.contains(inner)) {
          problem(
            'line ${j + 1} has $inner inside the lines the build wrote from '
            'line ${i + 1}: put the markers back as the build wrote them, or '
            'delete those lines with their markers, and build again.',
          );
          return null;
        }
        rules = rules || lines[j].kind == _Kind.path;
      }
      if (j == lines.length) {
        problem(
          'line ${i + 1} has $marker without $close after it: put the end '
          'back after the lines the build wrote, or delete them with the '
          'start, and build again.',
        );
        return null;
      }
      regions.add((i, j, rules));
      i = j;
    }
    final inRegion = List.filled(lines.length, false);
    for (final (first, last, _) in regions) {
      for (var i = first; i <= last; i++) {
        inRegion[i] = true;
      }
    }
    // The empty line the build wrote with a block: after it at the top of
    // the file, else before it.
    final written = <int>{};
    for (final (first, last, rules) in regions) {
      if (!rules) {
        continue;
      }
      final top = Iterable<int>.generate(first).every((i) => inRegion[i]);
      final gap = top ? last + 1 : first - 1;
      if (gap >= 0 &&
          gap < lines.length &&
          !inRegion[gap] &&
          lines[gap].kind == _Kind.blank) {
        written.add(gap);
      }
    }
    var kept = <_Line>[];
    final blocks = <int>[];
    final sections = <int>[];
    var next = 0;
    for (var i = 0; i < lines.length; i++) {
      if (next < regions.length && regions[next].$1 == i) {
        (regions[next].$3 ? blocks : sections).add(kept.length);
        i = regions[next].$2;
        next++;
      } else if (!written.contains(i)) {
        kept.add(lines[i]);
      }
    }
    if (kept.every((line) => line.kind == _Kind.blank)) {
      kept = [];
      blocks.setAll(0, List.filled(blocks.length, 0));
      sections.clear();
    }
    final eol = text.contains('\r\n') ? '\r\n' : '\n';
    if (eol == '\r\n' &&
        !terminated &&
        kept.isNotEmpty &&
        !kept.last.text.endsWith('\r')) {
      kept.last = (
        text: '${kept.last.text}\r',
        number: kept.last.number,
        kind: kept.last.kind,
      );
    }
    return _HeadersText._(kept, blocks, sections, eol, regions.isNotEmpty);
  }

  List<_AppRule> get _appRules {
    final rules = <_AppRule>[];
    for (var i = 0; i < _lines.length; i++) {
      if (_lines[i].kind != _Kind.path) {
        continue;
      }
      var last = i;
      String? indent;
      var j = i + 1;
      for (; j < _lines.length && _lines[j].kind != _Kind.path; j++) {
        if (_lines[j].kind == _Kind.header) {
          last = j;
          indent ??= RegExp(r'^\s*').stringMatch(_lines[j].text);
        }
      }
      rules.add((
        at: i,
        path: _lines[i].text.trim(),
        last: last,
        next: j,
        indent: indent == null || indent.isEmpty ? '  ' : indent,
      ));
      i = j - 1;
    }
    return rules;
  }

  // Whether rules can go before line [at]: no header line comes before the
  // next path line, which it would take from its rule.
  bool _boundary(int at) {
    for (var i = at; i < _lines.length; i++) {
      switch (_lines[i].kind) {
        case _Kind.header:
          return false;
        case _Kind.path:
          return true;
        case _Kind.blank || _Kind.comment:
          continue;
      }
    }
    return true;
  }

  // The place of rules that must come before the path line [at]: before the
  // comments right above it and the empty lines above those, not before
  // [from].
  int _above(int at, int from) {
    var i = at;
    while (i > from && _lines[i - 1].kind == _Kind.comment) {
      i--;
    }
    while (i > from && _lines[i - 1].kind == _Kind.blank) {
      i--;
    }
    return i;
  }

  // The text with [rules] in place, problems told to [problem].
  String withRules(
    List<_Rule> rules, {
    required void Function(String message) problem,
    required void Function(String message) warning,
  }) {
    final appRules = _appRules;
    // The rules of the app with a pattern of the build's: the build's rule,
    // the app's first rule of the pattern (where the host applies it) and
    // its last (the one the host keeps, which takes the lines).
    final anchors = <({_Rule rule, _AppRule first, _AppRule target})>[];
    final missing = <_Rule>[];
    for (final rule in rules) {
      final matches = [
        for (final appRule in appRules)
          if (appRule.path == rule.path) appRule,
      ];
      if (matches.isEmpty) {
        missing.add(rule);
        continue;
      }
      if (matches.length > 1) {
        warning(
          'the rules of ${rule.path} at lines '
          '${matches.map((m) => _lines[m.at].number).join(', ')}: the host '
          'keeps only the last of them, where the first is, so the headers '
          'of the others are not sent; the build writes into the last. '
          'Merge them into one.',
        );
      }
      final target = matches.last;
      final own = <String, int>{
        for (var i = target.at + 1; i < target.next; i++)
          if (_lines[i].kind == _Kind.header)
            if (WebHeadersFile._nameOf(_lines[i].text) case final name?)
              name.toLowerCase(): _lines[i].number,
      };
      for (final (:text, :source) in rule.lines) {
        final name = WebHeadersFile._nameOf(text);
        final line = name == null ? null : own[name.toLowerCase()];
        if (line != null) {
          problem(
            'line $line sets $name for ${rule.path} itself, and the build '
            'writes it there from $source: keep one of them.',
          );
        }
      }
      anchors.add((rule: rule, first: matches.first, target: target));
    }
    anchors.sort((a, b) => a.first.at.compareTo(b.first.at));
    for (var i = 1; i < anchors.length; i++) {
      final (rule: earlier, first: earlierRule, target: _) = anchors[i - 1];
      final (rule: later, first: laterRule, target: _) = anchors[i];
      if (later.level >= earlier.level) {
        continue;
      }
      final shared = _shared(earlier, later);
      problem(
        'the rule of ${later.path} (line ${_lines[laterRule.at].number}) '
        'must come before the rule of ${earlier.path} (line '
        '${_lines[earlierRule.at].number}): it matches the files of '
        '${earlier.path} too, and its $shared, coming later, would take the '
        'place of what the build writes into ${earlier.path}. Move the rule '
        'of ${later.path} above line ${_lines[earlierRule.at].number}.',
      );
    }
    // Each rule the app has none of goes after the app's rules of a lower
    // level and before those of a higher one.
    final runs = List.generate(anchors.length + 1, (_) => <_Rule>[]);
    for (final rule in missing) {
      runs[anchors.where((a) => a.rule.level < rule.level).length].add(rule);
    }
    final blocks = <int, List<_Rule>>{};
    final reused = <int>{};
    for (final (index, run) in runs.indexed) {
      if (run.isEmpty) {
        continue;
      }
      final from = index == 0 ? 0 : anchors[index - 1].first.at + 1;
      final to = index == anchors.length
          ? _lines.length
          : anchors[index].first.at;
      final old = _blocks
          .where(
            (at) =>
                at >= from && at <= to && _boundary(at) && !reused.contains(at),
          )
          .firstOrNull;
      final at =
          old ?? (index == anchors.length ? _lines.length : _above(to, from));
      reused.add(at);
      blocks[at] = run;
    }
    // The lines of each rule of the app with a pattern of the build's, where
    // they were in it, else after its last header.
    final sections = <int, (_AppRule, _Rule)>{};
    for (final (:rule, first: _, :target) in anchors) {
      final old = _sections
          .where((at) => at > target.at && at <= target.next)
          .firstOrNull;
      sections[old ?? target.last + 1] = (target, rule);
    }
    final out = <String>[];
    final suffix = _eol == '\r\n' ? '\r' : '';
    void emit(String line) => out.add('$line$suffix');
    for (var at = 0; at <= _lines.length; at++) {
      if (sections[at] case (final appRule, final rule)?) {
        final indent = appRule.indent;
        emit('$indent${WebHeadersFile.start}');
        emit('$indent${WebHeadersFile._comment(rule.lines)}');
        for (final line in rule.lines) {
          emit('$indent${line.text}');
        }
        emit('$indent${WebHeadersFile.end}');
      }
      if (blocks[at] case final run?) {
        if (at > 0) {
          emit('');
        }
        emit(WebHeadersFile.start);
        emit(WebHeadersFile._comment([for (final rule in run) ...rule.lines]));
        for (final rule in run) {
          emit(rule.path);
          for (final line in rule.lines) {
            emit('  ${line.text}');
          }
        }
        emit(WebHeadersFile.end);
        if (at == 0 && _lines.isNotEmpty) {
          emit('');
        }
      }
      if (at < _lines.length) {
        out.add(_lines[at].text);
      }
    }
    return out.isEmpty ? '' : '${out.join('\n')}\n';
  }

  // The headers both rules write, for a message.
  static String _shared(_Rule a, _Rule b) {
    final names = {
      for (final line in a.lines)
        WebHeadersFile._nameOf(line.text)?.toLowerCase(),
    };
    final shared = {
      for (final line in b.lines)
        if (WebHeadersFile._nameOf(line.text) case final name?)
          if (names.contains(name.toLowerCase())) name,
    };
    return shared.isEmpty ? 'headers' : shared.join(', ');
  }
}
