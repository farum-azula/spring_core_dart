# Memory shared between isolates: false sharing

Two cores that write to different cells of one cache line pass the line back
and forth, though neither needs the other's data. The line is 128 bytes on
Apple silicon and usually 64 on x86.

## Where it can happen in Dart

Isolates have no mutable objects in common, so the fields of ordinary
objects are safe. It happens in native memory that several isolates write
through a `Pointer` of `dart:ffi`. Nanoseconds per write of an `Int64`:

| | Time |
|---|---|
| one isolate | 0.35 |
| four isolates, their cells interleaved | 3.54 |
| four isolates, a block each | 0.41 |

The isolates of one program also share one heap, so the garbage collector
may in theory place objects of two isolates in one line. Dart gives no
control over that.

## What the SDK offers (3.14.4)

There is no annotation against it, nothing like Java's `@Contended`. Close
to the subject, but for other purposes:

- `@pragma('vm:shared')`: a static field common to the isolates; the SDK
  uses it inside itself;
- `dart:concurrent` (`Mutex`, `ConditionVariable`): marked `{@nodoc}`, so
  nothing here is built on it yet;
- `@pragma('vm:deeply-immutable')`: objects that go to another isolate
  without a copy.

## Rules

- A cell has one writer.
- Each isolate writes to a block of its own. Blocks, and counters that stand
  alone, start 128 bytes apart on every platform.
- A value that is written often is kept in a local variable and stored once
  per batch.
- In Rust, `#[repr(align(128))]` on what a thread owns.
- A new structure in shared memory comes with a benchmark of several
  isolates; a benchmark of one does not show the problem.

## Where it matters here

- Today in one place, and it is no problem: `WrittenRecords` of
  `spring_boot_starter_logging`, a count that only the log isolate writes,
  once per batch.
- Later in the one executor for isolates and in the FFI core, if they get
  queues or counters in shared memory.
