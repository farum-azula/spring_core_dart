import 'dart:async';

import 'package:spring_boot_starter_telegram/src/api/bot_api_method.dart';
import 'package:spring_boot_starter_telegram/src/api/input_file.dart';

/// The response of the webhook call an update came in: it may carry one
/// Bot API call, which Telegram makes after the response, saving a
/// request (`spring.telegram.bot.webhook.reply-in-response`).
///
/// The webhook runs the update's handling in [run]; the update's
/// `BotContext` defers the last call of the handler's answer into it
/// ([offer]), and makes a deferred call itself when another follows, so
/// the calls keep their order. A call that uploads a file cannot go into
/// the response. Neither its success nor its result is known.
final class WebhookReply {
  static final Object _zone = Object();

  /// The reply of the update handled in the current zone; `null` when the
  /// update did not come by a webhook that replies in its response.
  static WebhookReply? get current => Zone.current[_zone] as WebhookReply?;

  BotApiMethod<Object?>? _method;
  Map<String, Object?>? _parameters;

  /// Runs [body] with this reply as [current].
  Future<T> run<T>(Future<T> Function() body) =>
      runZoned(body, zoneValues: {_zone: this});

  /// Takes [method] into the response: `false` when it cannot go there
  /// (it uploads a file, or another call is there).
  bool offer(BotApiMethod<Object?> method) {
    if (_method != null) {
      return false;
    }
    final parameters = _json(method.parameters());
    if (parameters is! Map<String, Object?>) {
      return false;
    }
    _method = method;
    _parameters = parameters;
    return true;
  }

  /// The call in the response, taken out of it (to be made now).
  BotApiMethod<Object?>? take() {
    final method = _method;
    _method = null;
    _parameters = null;
    return method;
  }

  /// The response's body: the call's parameters with its `method`, or
  /// `null` for none.
  Map<String, Object?>? get body => switch (_method) {
    final method? => {'method': method.methodName, ..._parameters!},
    null => null,
  };

  static final Object _upload = Object();

  // [value] as JSON: a file by id or URL as its text; [_upload] when a
  // file is uploaded anywhere in it.
  static Object? _json(Object? value) {
    switch (value) {
      case InputFileId(:final fileId):
        return fileId;
      case InputFileUrl(:final url):
        return '$url';
      case InputFileBytes():
        return _upload;
      case final Map<String, Object?> map:
        final json = <String, Object?>{};
        for (final MapEntry(:key, :value) in map.entries) {
          if (value == null) continue;
          final converted = _json(value);
          if (identical(converted, _upload)) return _upload;
          json[key] = converted;
        }
        return json;
      case final List<Object?> list:
        final json = <Object?>[];
        for (final element in list) {
          final converted = _json(element);
          if (identical(converted, _upload)) return _upload;
          json.add(converted);
        }
        return json;
      default:
        return value;
    }
  }
}
