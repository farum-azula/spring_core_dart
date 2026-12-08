import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/tokenizer/o200k/o200k.spring.dart';

/// The module of the `o200k_base` tokenizer, scanned in this folder: in the
/// build only when `spring.ai.tokenizer.encoding` is `o200k_base`.
@ComponentScan()
final BeanModule o200kTokenizerBeans = $o200kTokenizerBeans;
