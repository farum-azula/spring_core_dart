# The generator, built as Spring AOT is (planned, first priority)

The owner, 25 December 2026: the generator takes the structure of Spring's
own ahead-of-time engine as its model. The code is written in the style of
`spring_messaging_core`, the reference module
([docs/framework-style.md](../docs/framework-style.md)). The work starts
when the FFI rewrite in progress is finished
([spring_ffi_core.md](spring_ffi_core.md)).

## Why

[generator_by_starter.md](generator_by_starter.md) gave every package its
folder and one interface to the core, `PackageGeneration`. The core itself
is still a few large files (25 December 2026):

| File | Lines |
|---|---|
| `core/beans/bean_scanner.dart` | 6,325 |
| `core/beans/module_emitter.dart` | 3,652 |
| `core/builder/spring_builder.dart` | 3,311 |
| `core/beans/bean_model.dart` | 2,975 |

`PackageGeneration` is one class with a method for every moment of a build.
A new feature of the core means editing the scanner, the model and the
emitter together.

## Spring's structure

Spring Framework 6 and later process an application at build time:

1. The context is refreshed for AOT processing: the bean definitions are
   registered, and the beans are not created.
2. Every `BeanRegistrationAotProcessor` is asked about every bean, and every
   `BeanFactoryInitializationAotProcessor` about the whole factory. Each
   returns a contribution or nothing.
3. The contributions write into one `GenerationContext`, which collects the
   generated classes and files.
4. The result is ordinary Java source: a class of bean definitions beside
   each bean, and an initializer of the context.

Modules register their processors in `META-INF/spring/aot.factories`, so
Spring Data adds its part without a change in the core.

## What we take

- **Stages apart.** Read the sources, build an immutable model, collect the
  contributions, write the files. A stage sees only the result of the one
  before it; the emitters do not read analyzer elements.
- **A processor per concern.** Factory methods, lookup methods, scopes,
  conditions, configuration properties, events and the like are separate
  classes behind one interface, asked in turn, as `SchedulingGeneration`
  already is.
- **A contribution per bean.** A processor gets one bean and returns what it
  adds: a definition, a proxy, a description, a build error. The core's own
  features use the same interface as a starter's.
- **One place that collects the output.** Names, imports and files are given
  out by one object, as `GenerationContext` does.

## What stays ours

- **The application is not run at build time.** `build_runner` reads the
  sources through the analyzer. Spring starts the context instead, because
  the JVM can load the application's classes in the build.
- **Conditions are decided at start, except those the build can settle.**
  Spring AOT fixes all of them in the build, so a profile that changes the
  set of beans cannot be switched afterwards.
- **No counterpart of `RuntimeHints`.** They allow reflection in a native
  image; there is no reflection here to allow.
- **The generator is the only way.** On the JVM Spring works without AOT.
  Here it also writes the descriptions of classes that JSON and binding
  read, proxies, SpEL and mappers, so these get processors too.

## How

1. The model of the stages and the interface of a processor, agreed with the
   owner on one small feature written in full.
2. One concern of the core at a time, then one package at a time. The
   generated code stays byte for byte the same at every step; a change of
   the output is a change of its own; the faster code is planned in
   [blazing/generator.md](blazing/generator.md).
3. `PackageGeneration` is replaced by the new interface once every package
   has moved.
4. The time of a full and of an incremental build is measured before the
   first step and after each one, and must not grow.

## Done when

- the four files above are gone, their work in classes of one task each;
- a new annotation of the core is added by a new processor and its
  registration, without a change in the scanner or the emitter;
- the generated code of the examples and of the site is unchanged, or every
  difference is explained in the changelog;
- all checks of the generator pass, and the build is not slower.
