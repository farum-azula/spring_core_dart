import 'package:spring_boot_starter_data/src/exceptions.dart';

/// The failure of query expressions that read a bare name more than one
/// `EvaluationContextExtension` gives, one of [problems] for each
/// (`NoteRepository.mine: the expression :#{principal}: ...`): which
/// extension such an expression means is not known.
InvalidDataAccessApiUsageException ambiguousExtensionNamesFailure(
  List<String> problems,
) => InvalidDataAccessApiUsageException(
  'query expressions read a name more than one '
  'EvaluationContextExtension gives, which their evaluation refuses:\n'
  '${problems.map((problem) => '  - $problem').join('\n')}',
);
