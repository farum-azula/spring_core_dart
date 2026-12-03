// The answers of phase 2: an inline query's (BOT-13), a pre-checkout and
// a shipping query's and the payments by type (BOT-14), an ephemeral
// reply to a press and an ephemeral command (BOT-15); a late answer
// Telegram waits for is warned about, its age counted from when the
// update came.
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support/fake_telegram.dart';

final class _Bot {}

// A stopwatch that has run for [elapsed].
final class _Ran implements Stopwatch {
  _Ran(this.elapsed);

  @override
  final Duration elapsed;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const Map<String, Object?> _ada = {
  'id': 7,
  'is_bot': false,
  'first_name': 'Ada',
};

Update _update(String kind, Map<String, Object?> payload) =>
    Update.fromJson({'update_id': 11, kind: payload});

Update _inline(String query) => _update('inline_query', {
  'id': 'i1',
  'from': _ada,
  'query': query,
  'offset': '',
});

Update _preCheckout() => _update('pre_checkout_query', {
  'id': 'p1',
  'from': _ada,
  'currency': 'XTR',
  'total_amount': 50,
  'invoice_payload': 'order-1',
});

Update _shipping() => _update('shipping_query', {
  'id': 's1',
  'from': _ada,
  'invoice_payload': 'order-1',
  'shipping_address': {
    'country_code': 'DE',
    'state': '',
    'city': 'Berlin',
    'street_line1': 'Main 1',
    'street_line2': '',
    'post_code': '10115',
  },
});

Update _paymentMessage(String field, Map<String, Object?> payment) =>
    _update('message', {
      'message_id': 5,
      'date': 0,
      'chat': {'id': 7, 'type': 'private'},
      'from': _ada,
      field: payment,
    });

void main() {
  final logs = captureLogs();
  late FakeTelegram telegram;

  TelegramMessageHandler handlers({
    List<IntrospectedMethod<_Bot>> methods = const [],
    List<BotRouter> routers = const [],
  }) {
    telegram = FakeTelegram();
    final factory = DefaultListableBeanFactory()
      ..registerBeanDefinition(
        BeanDefinition<_Bot>(
          name: 'bot',
          create: (_) => _Bot(),
          annotations: const [BotController()],
          annotatedMethods: methods,
        ),
      );
    return TelegramMessageHandler(
      beanFactory: factory,
      client: TelegramClient(telegram),
      routers: routers,
    )..afterPropertiesSet();
  }

  group('inline mode', () {
    test('an InlineQueryAnswer: answerInlineQuery with its results', () async {
      final bot = handlers(
        methods: [
          IntrospectedMethod<_Bot>(
            'find',
            invoke: (_, arguments) => InlineQueryAnswer(
              [
                InlineQueryResultArticle(
                  id: '1',
                  title: 'Milk',
                  inputMessageContent: InputTextMessageContent(
                    messageText: '${arguments.single}',
                  ),
                ),
              ],
              cacheTime: 0,
              personal: true,
              nextOffset: '20',
              button: const InlineQueryResultsButton(
                text: 'Open',
                startParameter: 'notes',
              ),
            ),
            parameters: const [
              IntrospectedParameter(
                'term',
                type: ClassType<String>(),
                annotations: [DestinationVariable('term')],
              ),
            ],
            returnTypeInfo: const ClassType<InlineQueryAnswer>(),
            annotations: const [InlineQueryMapping(query: 'find {term}')],
          ),
        ],
      );
      await bot.handleUpdate(_inline('find milk'));
      expect(telegram.callsOf('answerInlineQuery').single, {
        'inline_query_id': 'i1',
        'results': [
          {
            'type': 'article',
            'id': '1',
            'title': 'Milk',
            'input_message_content': {'message_text': 'milk'},
          },
        ],
        'cache_time': 0,
        'is_personal': true,
        'next_offset': '20',
        'button': {'text': 'Open', 'start_parameter': 'notes'},
      });
    });

    test('an InlineQueryAnswer to another update fails it', () async {
      final bot = handlers(
        routers: [
          BotRouter()
            ..command('/find', (_) => const InlineQueryAnswer(<Never>[])),
        ],
      );
      await expectLater(
        bot.handleUpdate(message('/find', command: true)),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'An InlineQueryAnswer answers an inline query only',
          ),
        ),
      );
    });

    test('a chosen result by its type', () async {
      final chosen = <String>[];
      final bot = handlers(
        routers: [
          BotRouter()..on((ChosenInlineResult result, BotContext context) {
            chosen.add('${result.resultId} ${result.query}');
          }),
        ],
      );
      await bot.handleUpdate(
        _update('chosen_inline_result', {
          'result_id': '1',
          'from': _ada,
          'query': 'find milk',
        }),
      );
      expect(chosen, ['1 find milk']);
    });
  });

  group('payments', () {
    test('PreCheckoutAnswer.ok() and .error(...)', () async {
      var stock = 1;
      final bot = handlers(
        routers: [
          BotRouter()..on(
            (PreCheckoutQuery query, BotContext context) => stock-- > 0
                ? const PreCheckoutAnswer.ok()
                : const PreCheckoutAnswer.error('Sold out'),
          ),
        ],
      );
      await bot.handleUpdate(_preCheckout());
      await bot.handleUpdate(_preCheckout());
      expect(telegram.callsOf('answerPreCheckoutQuery'), [
        {'pre_checkout_query_id': 'p1', 'ok': true},
        {
          'pre_checkout_query_id': 'p1',
          'ok': false,
          'error_message': 'Sold out',
        },
      ]);
      expect(logs.atLevel(SpringLogLevel.warning), isEmpty);
    });

    test('a pre-checkout answer after 8 s is warned about', () async {
      final bot = handlers(
        routers: [
          BotRouter()..on(
            (PreCheckoutQuery query, BotContext context) =>
                const PreCheckoutAnswer.ok(),
          ),
        ],
      );
      await bot.handleUpdate(
        _preCheckout(),
        received: _Ran(const Duration(milliseconds: 8500)),
      );
      expect(telegram.methods, ['answerPreCheckoutQuery']);
      expect(
        logs.messages.single,
        'The pre-checkout answer came after 8500 ms (update 11): Telegram '
        'waits 10 s',
      );
    });

    test('ShippingAnswer.ok(options) and .error(...)', () async {
      final bot = handlers(
        routers: [
          BotRouter()..on(
            (ShippingQuery query, BotContext context) =>
                query.shippingAddress.countryCode == 'DE'
                ? const ShippingAnswer.ok([
                    ShippingOption(
                      id: 'post',
                      title: 'Post',
                      prices: [LabeledPrice(label: 'Post', amount: 500)],
                    ),
                  ])
                : const ShippingAnswer.error('Not shipped there'),
          ),
        ],
      );
      await bot.handleUpdate(_shipping());
      expect(telegram.callsOf('answerShippingQuery').single, {
        'shipping_query_id': 's1',
        'ok': true,
        'shipping_options': [
          {
            'id': 'post',
            'title': 'Post',
            'prices': [
              {'label': 'Post', 'amount': 500},
            ],
          },
        ],
      });
    });

    test('a filter on chats over a pre-checkout query stops the start', () {
      expect(
        () => handlers(
          routers: [
            BotRouter()..on(
              (PreCheckoutQuery query, BotContext context) =>
                  const PreCheckoutAnswer.ok(),
              chats: [ChatType.private],
            ),
          ],
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains(
              'BotRouter.on<PreCheckoutQuery>(): pre_checkout_query updates '
              'come from no chat, so its filters on chats',
            ),
          ),
        ),
      );
    });

    test('a successful and a refunded payment by their types', () async {
      final seen = <String>[];
      final bot = handlers(
        routers: [
          BotRouter()
            ..on((SuccessfulPayment payment, BotContext context) {
              seen.add(
                'paid ${payment.totalAmount} ${payment.currency}'
                '${payment.isRecurring ?? false ? ', recurring' : ''}',
              );
            })
            ..on((RefundedPayment payment, BotContext context) {
              seen.add('refunded ${payment.telegramPaymentChargeId}');
            }),
        ],
      );
      await bot.handleUpdate(
        _paymentMessage('successful_payment', {
          'currency': 'XTR',
          'total_amount': 50,
          'invoice_payload': 'order-1',
          'telegram_payment_charge_id': 'c1',
          'provider_payment_charge_id': '',
          'subscription_expiration_date': 1767225600,
          'is_recurring': true,
          'is_first_recurring': true,
        }),
      );
      await bot.handleUpdate(
        _paymentMessage('refunded_payment', {
          'currency': 'XTR',
          'total_amount': 50,
          'invoice_payload': 'order-1',
          'telegram_payment_charge_id': 'c1',
        }),
      );
      expect(seen, ['paid 50 XTR, recurring', 'refunded c1']);
    });
  });

  group('ephemeral replies', () {
    test('an Ephemeral to a press: shown to the presser only', () async {
      final bot = handlers(
        routers: [
          BotRouter()
            ..callback(
              'peek',
              (_) => Ephemeral(
                FormattedText('Only ')..bold('you'),
                replyMarkup: const InlineKeyboardMarkup(
                  inlineKeyboard: [
                    [InlineKeyboardButton(text: 'OK', callbackData: 'ok')],
                  ],
                ),
              ),
            )
            ..callback(
              'swap',
              (_) => const Ephemeral('Swapped', replace: true),
            ),
        ],
      );
      await bot.handleUpdate(press('peek'));
      await bot.handleUpdate(press('swap'));
      expect(telegram.callsOf('sendMessage'), [
        {
          'chat_id': 7,
          'text': 'Only you',
          'entities': [
            {'type': 'bold', 'offset': 5, 'length': 3},
          ],
          'reply_markup': {
            'inline_keyboard': [
              [
                {'text': 'OK', 'callback_data': 'ok'},
              ],
            ],
          },
          'ephemeral_message_parameters': {'callback_query_id': 'q1'},
        },
        {
          'chat_id': 7,
          'text': 'Swapped',
          'ephemeral_message_parameters': {
            'callback_query_id': 'q1',
            'replace_callback_query_message': true,
          },
        },
      ]);
      expect(telegram.callsOf('answerCallbackQuery'), hasLength(2));
    });

    test('an ephemeral reply after 12 s is warned about', () async {
      final bot = handlers(
        routers: [BotRouter()..callback('peek', (_) => const Ephemeral('Hi'))],
      );
      await bot.handleUpdate(
        press('peek'),
        received: _Ran(const Duration(seconds: 13)),
      );
      expect(
        logs.messages.single,
        'The ephemeral reply came after 13000 ms (update 2): Telegram waits '
        '15 s',
      );
    });

    test('an Ephemeral to a message fails it', () async {
      final bot = handlers(
        routers: [BotRouter()..command('/peek', (_) => const Ephemeral('Hi'))],
      );
      await expectLater(
        bot.handleUpdate(message('/peek', command: true)),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'An Ephemeral replies to a press of a button only',
          ),
        ),
      );
    });

    test('an ephemeral command: is_ephemeral in the menu', () async {
      final bot = handlers(
        methods: [
          IntrospectedMethod<_Bot>(
            'balance',
            invoke: (_, _) => 'Balance: 5',
            returnTypeInfo: const ClassType<String>(),
            annotations: const [
              CommandMapping(
                '/balance',
                description: 'Your balance',
                ephemeral: true,
              ),
            ],
          ),
        ],
        routers: [
          BotRouter()..command(
            '/peek',
            (_) => 'Peek',
            description: 'Peek',
            ephemeral: true,
          ),
        ],
      );
      final menu = CommandMenuRegistrar(bot)..afterPropertiesSet();
      await menu.run(ApplicationArguments(const []));
      expect(telegram.callsOf('setMyCommands').single['commands'], [
        {
          'command': 'balance',
          'description': 'Your balance',
          'is_ephemeral': true,
        },
        {'command': 'peek', 'description': 'Peek', 'is_ephemeral': true},
      ]);
    });
  });
}
