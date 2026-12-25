## 0.12.7

- No changes of its own; released with the family version 0.12.7.

## 0.12.6

- No changes of its own; released with the family version 0.12.6.

## 0.12.5

- **Added:** the package: compiled modules as Spring beans. `spring.ffi.modules.<name>` configures a WebAssembly module by its `location` (`resources:`, `asset:` and `package:` in the build; `https:` or any `ProtocolResolver` prefix with a `sha256`), its `memory` limit, `lazy` and `allow-unverified`; `spring.ffi.defaults` holds what every module has, `spring.ffi.total-memory` caps them together. `FfiModules` loads them at start, all at once, and names every failure in one `FfiModulesLoadException`; each is an `FfiModule` bean (`@Qualifier('<name>')`). Not on pub.dev: a git dependency.
- **Added:** `FfiTemplate` (`call<T>`, `stream<T>`): a function of a module by name, its arguments as JSON through the `ObjectMapper`, `Uint8List` arguments and results as binary parts, a `Stream` pulled one element at a time.
- **Added:** `@FfiExchange('<module>')` on an abstract interface: the generator writes its bean on `FfiTemplate`. A method calls the function of its name in `snake_case`, or that of its own `@FfiExchange('<function>')`. The build checks the interfaces (result and parameter types, duplicate names, the module's name against the configuration) and reports every mistake at once.
- **Added:** the ABI (`docs/abi.md`, version 1) and a WASI preview 1 shim: random numbers, clocks and the log; no files, environment or network. A module that imports anything else, or whose memory is imported, shared or 64-bit, is refused; its memory limit is written into the module. `FfiCallException` is the function's error, `FfiTrapException` a panic or a trap, after which the next call gets a fresh instance.
- **Added:** the JavaScript platforms' engine (dart2js and dart2wasm), tested on Node.js, in Supabase's Edge Runtime (a module of a private Storage bucket, by both targets) and in Cloudflare's workerd. The Dart VM has no engine yet.
- **Added:** on Cloudflare Workers, which compile no WebAssembly at run time, a module of the build runs as a module of the Worker: the engine takes a compiled module whose sha256 is that of the bytes from the registry `Symbol.for("spring.wasm.modules")`, which the edge starter's build writes. A module that declares its own memory maximum of at most its limit is run as it is, so its bytes stay those of the build; the error of a platform that refuses to compile says so.
- **Added:** a module's location is read through spring_boot_dart's `ResourceLocations`, as every location of the configuration: `https://` through the context's `UrlFetcher` (with the RestClient starter, the headers of the HTTP service group whose base URL it starts with), `github:`, a `ProtocolResolver` bean's prefix; `spring.ffi.modules.<name>` is a `ResourceLocation` (`FfiModuleProperties`, `FfiModuleSettings`), so the build checks its values. `FfiModule` takes `locations:` (a `ResourceLocations`). The bean is one `SpringApplication` and `ApplicationContextRunner` register; a context made by hand registers `ResourceLocations.of(context, environment)` itself.
- **Added:** `spring.ffi.enabled: false` leaves the package's code out of the build.
- An example application (`example/example.dart`) over the test module of `framework/rust/`, embedded in the build.
- Tests: the ABI's messages, loading (locations, sha256, memory, imports, exports), calls, bytes, streams, failures and traps, the modules' start, the beans in a context, the example by `springBootTest` and as a `@SpringBootTest` class; on Node.js with dart2js and dart2wasm.
- **Added:** a module from outside the build is read up to `spring.remote.max-size` (64 MB by default): a larger one fails the load as soon as that is known.
- **Added:** a file read with `allow-unverified` that is no usable module is asked for again at the next load, not taken from the copy the Flutter starter's cache kept.
