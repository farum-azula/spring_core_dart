// Every kind of update of the Bot API model (BOT-1): an update of each
// kind, as Telegram sends it (its required fields, unions by their
// discriminator), read with its kind and payload, and written back to the
// same JSON; no kind of UpdateKind without one.
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:test/test.dart';

const Map<String, Object?> _user = {
  'id': 7,
  'is_bot': false,
  'first_name': 'Ada',
};
const Map<String, Object?> _chat = {'id': -100, 'type': 'supergroup'};
const Map<String, Object?> _message = {
  'message_id': 1,
  'date': 1764700000,
  'chat': _chat,
  'from': _user,
  'text': 'hi',
};
const Map<String, Object?> _emoji = {'type': 'emoji', 'emoji': '👍'};
const Map<String, Object?> _member = {'status': 'member', 'user': _user};
const Map<String, Object?> _left = {'status': 'left', 'user': _user};
const Map<String, Object?> _premium = {'source': 'premium', 'user': _user};

const Map<String, Map<String, Object?>> _payloads = {
  'message': _message,
  'edited_message': {..._message, 'edit_date': 1764700100},
  'channel_post': {
    'message_id': 2,
    'date': 1764700000,
    'chat': {'id': -1001, 'type': 'channel', 'title': 'News'},
    'text': 'Release',
  },
  'edited_channel_post': {
    'message_id': 2,
    'date': 1764700000,
    'chat': {'id': -1001, 'type': 'channel', 'title': 'News'},
    'text': 'Release, edited',
  },
  'business_connection': {
    'id': 'bc',
    'user': _user,
    'user_chat_id': 7,
    'date': 1764700000,
    'is_enabled': true,
  },
  'business_message': {..._message, 'business_connection_id': 'bc'},
  'edited_business_message': {..._message, 'business_connection_id': 'bc'},
  'deleted_business_messages': {
    'business_connection_id': 'bc',
    'chat': _chat,
    'message_ids': [1, 2],
  },
  'guest_message': _message,
  'message_reaction': {
    'chat': _chat,
    'message_id': 1,
    'date': 1764700000,
    'user': _user,
    'old_reaction': <Object?>[],
    'new_reaction': [_emoji],
  },
  'message_reaction_count': {
    'chat': _chat,
    'message_id': 1,
    'date': 1764700000,
    'reactions': [
      {'type': _emoji, 'total_count': 3},
    ],
  },
  'inline_query': {
    'id': 'i',
    'from': _user,
    'query': 'find books',
    'offset': '',
  },
  'chosen_inline_result': {
    'result_id': 'r',
    'from': _user,
    'query': 'find books',
  },
  'callback_query': {
    'id': 'q',
    'from': _user,
    'chat_instance': '1',
    'data': 'done:1',
  },
  'widget_query': {
    'id': 'w',
    'from': _user,
    'chat_instance': '1',
    'type': {'type': 'data'},
    'data': 'vote:yes',
  },
  'shared_widget_query': {
    'id': 'sw',
    'from': _user,
    'type': {'type': 'data'},
    'data': 'vote:no',
    'widget_id': 'widget',
  },
  'shipping_query': {
    'id': 's',
    'from': _user,
    'invoice_payload': 'order-1',
    'shipping_address': {
      'country_code': 'NL',
      'state': '',
      'city': 'Amsterdam',
      'street_line1': 'Damrak 1',
      'street_line2': '',
      'post_code': '1012',
    },
  },
  'pre_checkout_query': {
    'id': 'p',
    'from': _user,
    'currency': 'XTR',
    'total_amount': 50,
    'invoice_payload': 'order-1',
  },
  'purchased_paid_media': {'from': _user, 'paid_media_payload': 'media-1'},
  'poll': {
    'id': 'poll',
    'question': 'Tea or coffee?',
    'options': [
      {'persistent_id': 'a', 'text': 'Tea', 'voter_count': 2},
      {'persistent_id': 'b', 'text': 'Coffee', 'voter_count': 1},
    ],
    'total_voter_count': 3,
    'is_closed': false,
    'is_anonymous': true,
    'type': 'regular',
    'allows_multiple_answers': false,
    'allows_revoting': true,
    'members_only': false,
  },
  'poll_answer': {
    'poll_id': 'poll',
    'user': _user,
    'option_ids': [0],
    'option_persistent_ids': ['a'],
  },
  'my_chat_member': {
    'chat': _chat,
    'from': _user,
    'date': 1764700000,
    'old_chat_member': _left,
    'new_chat_member': _member,
  },
  'chat_member': {
    'chat': _chat,
    'from': _user,
    'date': 1764700000,
    'old_chat_member': _member,
    'new_chat_member': _left,
  },
  'chat_join_request': {
    'chat': _chat,
    'from': _user,
    'user_chat_id': 7,
    'date': 1764700000,
  },
  'chat_boost': {
    'chat': _chat,
    'boost': {
      'boost_id': 'b',
      'add_date': 1764700000,
      'expiration_date': 1767300000,
      'source': _premium,
    },
  },
  'removed_chat_boost': {
    'chat': _chat,
    'boost_id': 'b',
    'remove_date': 1764700000,
    'source': _premium,
  },
  'managed_bot': {
    'user': _user,
    'bot': {'id': 2000, 'is_bot': true, 'first_name': 'Helper'},
  },
  'subscription': {
    'user': _user,
    'invoice_payload': 'plan-1',
    'state': 'active',
  },
  'stopped_message_generation': {'chat': _chat, 'draft_id': 5},
};

void main() {
  test('every kind of update has a case', () {
    expect(_payloads.keys.toSet(), {
      for (final kind in UpdateKind.values) kind.apiName,
    });
  });

  for (final MapEntry(key: name, value: payload) in _payloads.entries) {
    test('$name: read with its kind and payload, written back', () {
      final json = {'update_id': 100, name: payload};
      final update = Update.fromJson(json);
      final kind = UpdateKind.of(update)!;
      expect(kind.apiName, name);
      expect(kind.payloadOf(update).runtimeType, kind.payloadType);
      expect(update.toJson(), json);
    });
  }
}
