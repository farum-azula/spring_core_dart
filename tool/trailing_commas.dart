// A list of three or more arguments, parameters or collection elements ends
// with a comma (docs/framework-style.md, "Trailing commas"), which makes the
// formatter (`trailing_commas: preserve`) keep it one item per line. The
// analyzer has no lint for it (`require_trailing_commas` only looks at lists
// that are split already), so this tool adds the commas, and
// tool/test/trailing_commas_test.dart holds the packages written in the
// framework's style to it.
//
//   dart run tool/trailing_commas.dart             # the packages in the style
//   dart run tool/trailing_commas.dart lib/a.dart  # these files
//   dart run tool/trailing_commas.dart --check     # name the files, change none
//   dart run tool/trailing_commas.dart --stdin     # an editor: source in and out
//
// Run `dart format` after it. A list inside a string interpolation is left
// alone (the formatter cannot split it), and so is a file that does not
// parse.
import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'styled_packages.dart';

/// From how many items on a list ends with a comma.
const itemsNeedingComma = 3;

Future<void> main(List<String> arguments) async {
  if (arguments.contains('--stdin')) {
    final source = await utf8.decodeStream(stdin);
    stdout.write(withTrailingCommas(source));
    return;
  }
  final check = arguments.contains('--check');
  final paths = [
    for (final argument in arguments)
      if (!argument.startsWith('--')) argument,
  ];
  final files = paths.isEmpty ? styledSources() : paths.map(File.new).toList();
  final lacking = [
    for (final file in files)
      if (_lacksCommas(file, write: !check)) file.path,
  ];
  if (!check) {
    stdout.writeln('Trailing commas added in ${lacking.length} files.');
    return;
  }
  if (lacking.isNotEmpty) {
    stderr
      ..writeln('A list of $itemsNeedingComma or more ends with a comma:')
      ..writeln(lacking.map((path) => '  $path').join('\n'))
      ..writeln(
        'Run `dart run tool/trailing_commas.dart`, then `dart format`.',
      );
    exitCode = 1;
  }
}

bool _lacksCommas(File file, {required bool write}) {
  final source = file.readAsStringSync();
  final rewritten = withTrailingCommas(source);
  if (rewritten == source) {
    return false;
  }
  if (write) {
    file.writeAsStringSync(rewritten);
  }
  return true;
}

/// [source] with a comma after the last item of every list of
/// [itemsNeedingComma] or more (arguments, parameters, the elements of a
/// list, set, map or record literal) that has none; unchanged when it does
/// not parse.
String withTrailingCommas(String source) {
  final parsed = parseString(
    content: source,
    featureSet: FeatureSet.latestLanguageVersion(),
    throwIfDiagnostics: false,
  );
  if (parsed.errors.isNotEmpty) {
    return source;
  }
  final lists = _ListsWithoutComma();
  parsed.unit.accept(lists);
  final buffer = StringBuffer();
  var written = 0;
  for (final offset in lists.offsets.toList()..sort()) {
    buffer
      ..write(source.substring(written, offset))
      ..write(',');
    written = offset;
  }
  buffer.write(source.substring(written));
  return '$buffer';
}

// Where a comma is missing: the end of the last item of each list of
// [itemsNeedingComma] or more.
final class _ListsWithoutComma extends RecursiveAstVisitor<void> {
  final offsets = <int>{};
  var _interpolationDepth = 0;

  void _check(List<AstNode> items) {
    if (_interpolationDepth > 0 || items.length < itemsNeedingComma) {
      return;
    }
    final last = items.last;
    if (last.endToken.next?.type != TokenType.COMMA) {
      offsets.add(last.end);
    }
  }

  @override
  void visitInterpolationExpression(InterpolationExpression node) {
    _interpolationDepth++;
    super.visitInterpolationExpression(node);
    _interpolationDepth--;
  }

  @override
  void visitArgumentList(ArgumentList node) {
    _check(node.arguments);
    super.visitArgumentList(node);
  }

  @override
  void visitFormalParameterList(FormalParameterList node) {
    _check(node.parameters);
    super.visitFormalParameterList(node);
  }

  @override
  void visitListLiteral(ListLiteral node) {
    _check(node.elements);
    super.visitListLiteral(node);
  }

  @override
  void visitSetOrMapLiteral(SetOrMapLiteral node) {
    _check(node.elements);
    super.visitSetOrMapLiteral(node);
  }

  @override
  void visitRecordLiteral(RecordLiteral node) {
    _check(node.fields);
    super.visitRecordLiteral(node);
  }
}
