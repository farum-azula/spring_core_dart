/// What a package does not support, and why: the tag it misses on pub.dev →
/// the reason. The check fails on a missing tag that is not here, on a tag
/// listed here that the package has, and on an empty reason.
///
/// Every package not named here supports the six platforms and WebAssembly.
const Map<String, Map<String, String>> exceptions = {
  'spring_core_dart_generator': {
    'platform:web': _buildTool,
    'is:wasm-ready': _buildTool,
  },
  'spring_security_core': {'is:wasm-ready': _pointycastle},
  'spring_boot_starter_security': {'is:wasm-ready': _pointycastle},
  'spring_boot_starter_oauth2_client': {'is:wasm-ready': _pointycastle},
  'spring_boot_starter_flutter_security': {'is:wasm-ready': _pointycastle},
  'spring_boot_starter_supabase': {'is:wasm-ready': _pointycastle},
  'spring_boot_starter_telegram': {'is:wasm-ready': _pointycastle},
};

const _buildTool =
    'a build tool: it reads and writes source files with dart:io, runs on the '
    "developer's machine and is in no application";

const _pointycastle =
    'pointycastle picks its platform by dart.library.js, which pub.dev counts '
    'against WebAssembly; the code compiles to it all the same '
    '(tool/check_wasm.dart). It goes when the cryptography of the security '
    'packages is rewritten';
