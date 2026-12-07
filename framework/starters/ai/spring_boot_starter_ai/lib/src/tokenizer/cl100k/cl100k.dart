import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/tokenizer/cl100k/cl100k.spring.dart';

/// The module of the `cl100k_base` tokenizer, scanned in this folder: in the
/// build only when `spring.ai.tokenizer.encoding` is `cl100k_base`.
@ComponentScan()
final BeanModule cl100kTokenizerBeans = $cl100kTokenizerBeans;
