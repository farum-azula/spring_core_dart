import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/src/mcp/schema/mcp_json_rpc.dart';

/// The largest message an MCP client reads from its server by default, in
/// bytes: 16 MB (`spring.ai.mcp.client.max-message-size`).
const int defaultMcpMaxMessageSize = 16 * 1024 * 1024;

/// The failure of a message larger than [maxSize] bytes.
McpError mcpMessageTooLarge(int maxSize) => McpError(
  McpError.internalError,
  'An MCP message from the server is larger than $maxSize bytes '
  '(spring.ai.mcp.client.max-message-size)',
);

/// Cuts the bytes of a stdio server's output into lines (a line feed ends
/// one, a carriage return before it is dropped), each decoded as UTF-8.
/// A line longer than [maxLength] bytes is not given: it is skipped to its
/// end and [onTooLong] gets its length. A line that is not valid UTF-8
/// goes to [onMalformed] instead, when there is one; else it is given with
/// its malformed bytes replaced, as text for people (stderr).
final class McpLineSplitter extends StreamTransformerBase<List<int>, String> {
  /// The splitter of lines of at most [maxLength] bytes.
  const McpLineSplitter(this.maxLength, {this.onTooLong, this.onMalformed});

  /// The longest line given, in bytes.
  final int maxLength;

  /// Gets the length of each line skipped for its size.
  final void Function(int length)? onTooLong;

  /// Gets each line that is not valid UTF-8 in place of the stream: its
  /// text with replacement characters, its length in bytes and the
  /// failure.
  final void Function(String text, int length, FormatException error)?
  onMalformed;

  @override
  Stream<String> bind(Stream<List<int>> stream) => Stream.eventTransformed(
    stream,
    (sink) => _LineSink(sink, maxLength, onTooLong, onMalformed),
  );
}

final class _LineSink implements EventSink<List<int>> {
  _LineSink(this._out, this._maxLength, this._onTooLong, this._onMalformed);

  static const _lineFeed = 0x0A;
  static const _carriageReturn = 0x0D;

  final EventSink<String> _out;
  final int _maxLength;
  final void Function(int length)? _onTooLong;
  final void Function(String text, int length, FormatException error)?
  _onMalformed;
  final _line = BytesBuilder(copy: false);
  var _tooLong = false;
  var _skipped = 0;

  @override
  void add(List<int> chunk) {
    var start = 0;
    while (start < chunk.length) {
      final end = chunk.indexOf(_lineFeed, start);
      _append(chunk, start, end < 0 ? chunk.length : end);
      if (end < 0) {
        return;
      }
      _endLine();
      start = end + 1;
    }
  }

  void _append(List<int> chunk, int start, int end) {
    final length = end - start;
    if (length == 0) {
      return;
    }
    if (_tooLong) {
      _skipped += length;
    } else if (_line.length + length > _maxLength) {
      _tooLong = true;
      _skipped = _line.length + length;
      _line.clear();
    } else {
      _line.add(chunk.sublist(start, end));
    }
  }

  void _endLine() {
    if (_tooLong) {
      _onTooLong?.call(_skipped);
      _tooLong = false;
      _skipped = 0;
      return;
    }
    final bytes = _line.takeBytes();
    var length = bytes.length;
    if (length > 0 && bytes[length - 1] == _carriageReturn) {
      length--;
    }
    final line = Uint8List.sublistView(bytes, 0, length);
    final onMalformed = _onMalformed;
    if (onMalformed == null) {
      _out.add(utf8.decode(line, allowMalformed: true));
      return;
    }
    final String text;
    try {
      text = utf8.decode(line);
    } on FormatException catch (error) {
      onMalformed(utf8.decode(line, allowMalformed: true), length, error);
      return;
    }
    _out.add(text);
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _out.addError(error, stackTrace);

  @override
  void close() {
    if (_tooLong || _line.isNotEmpty) {
      _endLine();
    }
    _out.close();
  }
}

/// Passes on the bytes of a `text/event-stream` body, failing with
/// [mcpMessageTooLarge] as soon as one event (the bytes of its lines up to
/// the blank line that ends it) is larger than [maxSize] bytes.
final class McpEventSizeLimit
    extends StreamTransformerBase<List<int>, List<int>> {
  /// The limit of [maxSize] bytes an event.
  const McpEventSizeLimit(this.maxSize);

  /// The largest event, in bytes.
  final int maxSize;

  @override
  Stream<List<int>> bind(Stream<List<int>> stream) =>
      Stream.eventTransformed(stream, (sink) => _EventSizeSink(sink, maxSize));
}

final class _EventSizeSink implements EventSink<List<int>> {
  _EventSizeSink(this._out, this._maxSize);

  final EventSink<List<int>> _out;
  final int _maxSize;
  var _event = 0;
  var _line = 0;
  var _afterCarriageReturn = false;
  var _failed = false;

  @override
  void add(List<int> chunk) {
    if (_failed) {
      return;
    }
    for (final byte in chunk) {
      if (byte == _LineSink._lineFeed) {
        if (!_afterCarriageReturn) {
          _endLine();
        }
        _afterCarriageReturn = false;
      } else if (byte == _LineSink._carriageReturn) {
        _endLine();
        _afterCarriageReturn = true;
      } else {
        _afterCarriageReturn = false;
        _line++;
        if (++_event > _maxSize) {
          _failed = true;
          _out.addError(mcpMessageTooLarge(_maxSize));
          return;
        }
      }
    }
    _out.add(chunk);
  }

  void _endLine() {
    if (_line == 0) {
      _event = 0;
    }
    _line = 0;
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _out.addError(error, stackTrace);

  @override
  void close() => _out.close();
}

/// Reads [body] to its end without keeping it (the body of a notification
/// or of a refused request, read so its connection may serve again),
/// failing with [mcpMessageTooLarge] once it is larger than [maxSize]
/// bytes (the rest is not read).
Future<void> drainMcpBody(Stream<List<int>> body, int maxSize) async {
  var length = 0;
  await for (final chunk in body) {
    length += chunk.length;
    if (length > maxSize) {
      throw mcpMessageTooLarge(maxSize);
    }
  }
}

/// The whole of [body], failing with [mcpMessageTooLarge] once it is
/// larger than [maxSize] bytes (the rest is not read).
Future<Uint8List> readMcpBody(Stream<List<int>> body, int maxSize) async {
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in body) {
    if (bytes.length + chunk.length > maxSize) {
      throw mcpMessageTooLarge(maxSize);
    }
    bytes.add(chunk);
  }
  return bytes.takeBytes();
}
