import 'dart:convert';
import 'dart:typed_data';

const _i32 = 0x7F;

/// A module written by hand that exports the ABI's functions (which do
/// nothing) and [version] from `spring_abi_version`: for the checks of a
/// module's imports, exports, memory and version.
///
/// [memoryFlags] are the limits flags of its memory (`0x01` a maximum,
/// `0x03` shared, `0x04` 64-bit), [minimumPages] and [maximumPages] its
/// limits; [importMemory] imports it instead; [importGlobal] adds the
/// import `env.g`; [exportAbi] `false` leaves out the ABI's exports.
Uint8List abiModule({
  int version = 1,
  int memoryFlags = 0x00,
  int minimumPages = 1,
  int maximumPages = 2,
  bool importMemory = false,
  bool importGlobal = false,
  bool exportAbi = true,
}) {
  final limits = [
    memoryFlags,
    ..._leb(minimumPages),
    if (memoryFlags & 0x01 != 0) ..._leb(maximumPages),
  ];
  final imports = [
    if (importGlobal) [..._name('env'), ..._name('g'), 0x03, _i32, 0x00],
    if (importMemory) [..._name('env'), ..._name('memory'), 0x02, ...limits],
  ];
  const functions = [
    ('spring_abi_version', 0),
    ('spring_alloc', 1),
    ('spring_free', 2),
    ('spring_call', 3),
    ('spring_next', 1),
    ('spring_close', 4),
  ];
  return Uint8List.fromList([
    0x00,
    0x61,
    0x73,
    0x6D,
    0x01,
    0x00,
    0x00,
    0x00,
    ..._section(1, [
      0x60,
      0,
      1,
      _i32,
      0x60,
      1,
      _i32,
      1,
      _i32,
      0x60,
      2,
      _i32,
      _i32,
      0,
      0x60,
      2,
      _i32,
      _i32,
      1,
      _i32,
      0x60,
      1,
      _i32,
      0,
    ], count: 5),
    if (imports.isNotEmpty)
      ..._section(2, [
        for (final import in imports) ...import,
      ], count: imports.length),
    if (exportAbi)
      ..._section(3, [
        for (final (_, type) in functions) type,
      ], count: functions.length),
    if (!importMemory) ..._section(5, limits, count: 1),
    ..._section(7, [
      if (!importMemory) ...[..._name('memory'), 0x02, 0x00],
      if (exportAbi)
        for (final (index, (name, _)) in functions.indexed) ...[
          ..._name(name),
          0x00,
          index,
        ],
    ], count: (importMemory ? 0 : 1) + (exportAbi ? functions.length : 0)),
    if (exportAbi)
      ..._section(10, [
        for (final (name, _) in functions)
          ..._body(switch (name) {
            'spring_abi_version' => [0x41, ..._leb(version)],
            'spring_free' || 'spring_close' => const <int>[],
            _ => const [0x41, 0x00],
          }),
      ], count: functions.length),
  ]);
}

List<int> _section(int id, List<int> content, {required int count}) {
  final body = [..._leb(count), ...content];
  return [id, ..._leb(body.length), ...body];
}

List<int> _body(List<int> instructions) {
  final body = [0x00, ...instructions, 0x0B];
  return [..._leb(body.length), ...body];
}

List<int> _name(String name) {
  final bytes = utf8.encode(name);
  return [..._leb(bytes.length), ...bytes];
}

List<int> _leb(int value) {
  final bytes = <int>[];
  var rest = value;
  do {
    var byte = rest & 0x7F;
    rest >>= 7;
    if (rest != 0) {
      byte |= 0x80;
    }
    bytes.add(byte);
  } while (rest != 0);
  return bytes;
}
