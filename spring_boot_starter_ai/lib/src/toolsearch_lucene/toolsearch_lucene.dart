import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/toolsearch_lucene/toolsearch_lucene.spring.dart';

/// The `lucene` tool index's module, scanned in this folder: in the build
/// only with tool search and when
/// `spring.ai.chat.client.tool-search-advisor.tool-index-type` is
/// `lucene`.
@ComponentScan()
final BeanModule toolSearchLuceneBeans = $toolSearchLuceneBeans;
