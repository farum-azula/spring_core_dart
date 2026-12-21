// NOT an example. The Supabase Edge Function spring_ffi_core's stack test
// runs (test/stack_test.dart): built as `ffi-test` (JavaScript) and
// `ffi-test-wasm` (WebAssembly) into the stack of
// framework/starters/spring_boot_starter_supabase/test/stack, where it
// reads its module from Storage and calls it. The package's example is
// framework/core/spring_ffi_core/example.
import 'package:spring_boot_starter_edge/spring_boot_starter_edge.dart';

import 'spring_gen/main.spring.dart';

@SpringBootApplication()
void main() => runFetchApplication(() => springApplication);
