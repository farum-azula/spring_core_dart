import 'dart:convert';

import 'package:spring_security_core/spring_security_core.dart'
    show constantTimeEquals, hmacSha256;

/// The signature of a call of pg_cron (`spring.supabase.scheduling.mode:
/// pg-cron`): the HMAC-SHA256 of the task, a line feed and the slot under
/// the shared secret, in lowercase hex. The database computes the same
/// with pgcrypto's `hmac` when a job runs, so the secret never travels,
/// and a call signed for one task and slot is no good for another.
///
/// ```dart
/// final signature = ScheduledTaskSignature(secret);
/// final slot = ScheduledTaskSignature.slotText(DateTime.utc(2026, 12, 16));
/// signature.sign('reportJobs.nightly', slot); // 64 hex digits
/// ```
///
/// Spring (Java): none; `javax.crypto.Mac` with `HmacSHA256`.
final class ScheduledTaskSignature {
  /// The signature under [secret] (its UTF-8 bytes are the key).
  ScheduledTaskSignature(String secret) : _key = utf8.encode(secret);

  final List<int> _key;

  static final RegExp _hex = RegExp(r'^[0-9a-fA-F]{64}$');

  static final RegExp _slot = RegExp(
    r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$',
  );

  /// The signature of a call for [task] (its id, `bean.method`) and
  /// [slot] ([slotText]).
  String sign(String task, String slot) {
    final mac = hmacSha256(_key, utf8.encode('$task\n$slot'));
    return [
      for (final byte in mac) byte.toRadixString(16).padLeft(2, '0'),
    ].join();
  }

  /// Whether [signature] is the one of [task] and [slot], compared in
  /// constant time; `false` for anything that is not 64 hex digits.
  bool verify(String task, String slot, String signature) {
    if (!_hex.hasMatch(signature)) {
      return false;
    }
    return constantTimeEquals(
      utf8.encode(sign(task, slot)),
      utf8.encode(signature.toLowerCase()),
    );
  }

  /// [time] as a slot is written: UTC to the second,
  /// `2026-12-16T10:05:00Z`.
  static String slotText(DateTime time) {
    final utc = time.toUtc();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${utc.year.toString().padLeft(4, '0')}-${two(utc.month)}-'
        '${two(utc.day)}T${two(utc.hour)}:${two(utc.minute)}:'
        '${two(utc.second)}Z';
  }

  /// The time of a slot written as [slotText] writes it; `null` for any
  /// other text.
  static DateTime? parseSlot(String text) {
    if (!_slot.hasMatch(text)) {
      return null;
    }
    final time = DateTime.tryParse(text);
    if (time == null || slotText(time) != text) {
      return null;
    }
    return time;
  }
}
