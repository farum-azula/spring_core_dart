/// Where `dart:ffi` is missing (an edge function compiled to Wasm, which
/// still has isolates), no memory reaches both isolates: [allocate] gives
/// `null`, and a full queue drops records instead of waiting, as the
/// ffi version does when its memory cannot be had. Not exported.
final class WrittenRecords {
  WrittenRecords._();

  /// Always `null` here.
  static WrittenRecords? allocate() => null;

  /// Never reached: no count is ever allocated.
  int get address => 0;

  /// Never reached: no count is ever allocated.
  int get value => 0;

  /// Nothing to add to: no count is ever allocated.
  static void add(int address, int records) {}

  /// Nothing to give back.
  void free() {}
}
