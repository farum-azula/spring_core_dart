import 'package:spring_boot_dart/spring_boot_dart.dart';

/// The platforms a function is built for, each a [CloudPlatform]: the
/// build compiles it in (`spring.main.cloud-platform`), and the entry it
/// writes starts the function with the platform's [name] as
/// `spring.edge.runtime`.
enum EdgePlatform {
  /// Supabase Edge Functions (Deno): `index.ts`, `main.js`. WebAssembly
  /// compiled by Dart 3.13 only, for now ([newestWasmDart]).
  supabase(
    CloudPlatform.supabase,
    'supabase/functions',
    'deno',
    newestWasmDart: '3.13.7',
    wasmLimit:
        "Supabase's Edge Runtime is Deno 2.1, whose V8 (13.0) lacks the "
        'WebAssembly exception handling (exnref) that dart compile wasm '
        'uses from Dart 3.14 on',
  ),

  /// Cloudflare Workers: `worker.mjs`, `main.js`, and `wrangler.toml` in
  /// the application's directory.
  cloudflare(CloudPlatform.cloudflare, 'build/cloudflare', 'cloudflare'),

  /// AWS Lambda on the Node.js runtime: `index.mjs`, `main.cjs`.
  aws(CloudPlatform.awsLambda, 'build/aws', 'node'),

  /// Deno Deploy, and Deno anywhere: `main.ts`, `main.js`. Its platform
  /// is [CloudPlatform.denoDeploy] (on Deno elsewhere too).
  deno(CloudPlatform.denoDeploy, 'build/deno', 'deno'),

  /// Netlify Edge Functions (Deno): `index.js`, `main.js`.
  netlify(CloudPlatform.netlify, 'netlify/edge-functions', 'deno'),

  /// Vercel Functions with the `fetch` export (Node.js): `index.mjs`,
  /// `main.cjs`.
  vercel(CloudPlatform.vercel, 'build/vercel', 'node');

  EdgePlatform(
    this.cloudPlatform,
    this.defaultOutput,
    this.runtime, {
    this.newestWasmDart,
    this.wasmLimit,
  });

  /// The cloud platform the function runs on: what
  /// `CloudPlatform.getActive` gives in the function, and what
  /// `@RequiresCloudPlatform` and `@ConditionalOnCloudPlatform` name.
  final CloudPlatform cloudPlatform;

  /// The platform whose entry names itself [runtime] (`spring.edge.runtime`:
  /// `supabase`, `aws`); `null` for another name (`test`).
  static EdgePlatform? ofRuntime(String? runtime) {
    for (final platform in values) {
      if (platform.name == runtime) {
        return platform;
      }
    }
    return null;
  }

  /// Where the function goes by default, from the application's
  /// directory; on Supabase and Netlify the function's name is added.
  final String defaultOutput;

  /// The JavaScript runtime of the platform: `deno`, `node`,
  /// `cloudflare`.
  final String runtime;

  /// The newest Dart whose WebAssembly the platform runs (its minor
  /// version counts: `3.13.7` allows every 3.13); `null` when it runs that
  /// of every Dart. A deploy workflow installs this one for such a build.
  final String? newestWasmDart;

  /// Why the platform runs no WebAssembly of a newer Dart than
  /// [newestWasmDart].
  final String? wasmLimit;

  /// Whether the function's name is a directory under [defaultOutput].
  bool get namedDirectory => this == supabase || this == netlify;
}
