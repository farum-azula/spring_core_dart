// Written by tool/telegram_bot_api.dart: do not edit.
// ignore_for_file: lines_longer_than_80_chars

part of 'telegram_bot_api.dart';

/// This object represents a portion of the price for goods or services.
final class LabeledPrice {
  /// A LabeledPrice of its fields.
  const LabeledPrice({required this.label, required this.amount});

  /// Reads a LabeledPrice from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory LabeledPrice.fromJson(Map<String, Object?> json) => LabeledPrice(
    label: json['label']! as String,
    amount: (json['amount']! as num).toInt(),
  );

  /// Portion label
  final String label;

  /// Price of the product in the smallest units of the currency (integer, not
  /// float/double). For example, for a price of US$ 1.45 pass amount = 145. See
  /// the exp parameter in currencies.json; it shows the number of digits past
  /// the decimal point for each currency (2 for the majority of currencies).
  final int amount;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {'label': label, 'amount': amount};
}

/// This object contains basic information about an invoice.
final class Invoice {
  /// An Invoice of its fields.
  const Invoice({
    required this.title,
    required this.description,
    required this.startParameter,
    required this.currency,
    required this.totalAmount,
  });

  /// Reads an Invoice from the JSON of the Bot API; unknown fields are ignored.
  factory Invoice.fromJson(Map<String, Object?> json) => Invoice(
    title: json['title']! as String,
    description: json['description']! as String,
    startParameter: json['start_parameter']! as String,
    currency: json['currency']! as String,
    totalAmount: (json['total_amount']! as num).toInt(),
  );

  /// Product name
  final String title;

  /// Product description
  final String description;

  /// Unique bot deep-linking parameter that can be used to generate this
  /// invoice
  final String startParameter;

  /// Three-letter ISO 4217 currency code, or “XTR” for payments in Telegram
  /// Stars
  final String currency;

  /// Total price in the smallest units of the currency (integer, not
  /// float/double). For example, for a price of US$ 1.45, total_amount = 145.
  /// See the exp parameter in currencies.json; it shows the number of digits
  /// past the decimal point for each currency (2 for the majority of
  /// currencies).
  final int totalAmount;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'title': title,
    'description': description,
    'start_parameter': startParameter,
    'currency': currency,
    'total_amount': totalAmount,
  };
}

/// This object represents a shipping address.
final class ShippingAddress {
  /// A ShippingAddress of its fields.
  const ShippingAddress({
    required this.countryCode,
    required this.state,
    required this.city,
    required this.streetLine1,
    required this.streetLine2,
    required this.postCode,
  });

  /// Reads a ShippingAddress from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ShippingAddress.fromJson(Map<String, Object?> json) =>
      ShippingAddress(
        countryCode: json['country_code']! as String,
        state: json['state']! as String,
        city: json['city']! as String,
        streetLine1: json['street_line1']! as String,
        streetLine2: json['street_line2']! as String,
        postCode: json['post_code']! as String,
      );

  /// Two-letter ISO 3166-1 alpha-2 country code
  final String countryCode;

  /// State, if applicable
  final String state;

  /// City
  final String city;

  /// First line for the address
  final String streetLine1;

  /// Second line for the address
  final String streetLine2;

  /// Address post code
  final String postCode;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'country_code': countryCode,
    'state': state,
    'city': city,
    'street_line1': streetLine1,
    'street_line2': streetLine2,
    'post_code': postCode,
  };
}

/// This object represents information about an order.
final class OrderInfo {
  /// An OrderInfo of its fields.
  const OrderInfo({
    this.name,
    this.phoneNumber,
    this.email,
    this.shippingAddress,
  });

  /// Reads an OrderInfo from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory OrderInfo.fromJson(Map<String, Object?> json) => OrderInfo(
    name: json['name'] == null ? null : json['name']! as String,
    phoneNumber: json['phone_number'] == null
        ? null
        : json['phone_number']! as String,
    email: json['email'] == null ? null : json['email']! as String,
    shippingAddress: json['shipping_address'] == null
        ? null
        : ShippingAddress.fromJson(
            json['shipping_address']! as Map<String, Object?>,
          ),
  );

  /// Optional. User name
  final String? name;

  /// Optional. User's phone number
  final String? phoneNumber;

  /// Optional. User email
  final String? email;

  /// Optional. User shipping address
  final ShippingAddress? shippingAddress;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'name': ?name,
    'phone_number': ?phoneNumber,
    'email': ?email,
    'shipping_address': ?shippingAddress?.toJson(),
  };
}

/// This object represents one shipping option.
final class ShippingOption {
  /// A ShippingOption of its fields.
  const ShippingOption({
    required this.id,
    required this.title,
    required this.prices,
  });

  /// Reads a ShippingOption from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ShippingOption.fromJson(Map<String, Object?> json) => ShippingOption(
    id: json['id']! as String,
    title: json['title']! as String,
    prices: [
      for (final e in json['prices']! as List<Object?>)
        LabeledPrice.fromJson(e! as Map<String, Object?>),
    ],
  );

  /// Shipping option identifier
  final String id;

  /// Option title
  final String title;

  /// List of price portions
  final List<LabeledPrice> prices;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'prices': [for (final e in prices) e.toJson()],
  };
}

/// This object contains basic information about a successful payment. Note that
/// if the buyer initiates a chargeback with the relevant payment provider
/// following this transaction, the funds may be debited from your balance. This
/// is outside of Telegram's control.
final class SuccessfulPayment {
  /// A SuccessfulPayment of its fields.
  const SuccessfulPayment({
    required this.currency,
    required this.totalAmount,
    required this.invoicePayload,
    required this.telegramPaymentChargeId,
    required this.providerPaymentChargeId,
    this.subscriptionExpirationDate,
    this.isRecurring,
    this.isFirstRecurring,
    this.shippingOptionId,
    this.orderInfo,
  });

  /// Reads a SuccessfulPayment from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory SuccessfulPayment.fromJson(Map<String, Object?> json) =>
      SuccessfulPayment(
        currency: json['currency']! as String,
        totalAmount: (json['total_amount']! as num).toInt(),
        invoicePayload: json['invoice_payload']! as String,
        subscriptionExpirationDate: json['subscription_expiration_date'] == null
            ? null
            : (json['subscription_expiration_date']! as num).toInt(),
        isRecurring: json['is_recurring'] == null
            ? null
            : json['is_recurring']! as bool,
        isFirstRecurring: json['is_first_recurring'] == null
            ? null
            : json['is_first_recurring']! as bool,
        shippingOptionId: json['shipping_option_id'] == null
            ? null
            : json['shipping_option_id']! as String,
        orderInfo: json['order_info'] == null
            ? null
            : OrderInfo.fromJson(json['order_info']! as Map<String, Object?>),
        telegramPaymentChargeId: json['telegram_payment_charge_id']! as String,
        providerPaymentChargeId: json['provider_payment_charge_id']! as String,
      );

  /// Three-letter ISO 4217 currency code, or “XTR” for payments in Telegram
  /// Stars
  final String currency;

  /// Total price in the smallest units of the currency (integer, not
  /// float/double). For example, for a price of US$ 1.45, total_amount = 145.
  /// See the exp parameter in currencies.json; it shows the number of digits
  /// past the decimal point for each currency (2 for the majority of
  /// currencies).
  final int totalAmount;

  /// Bot-specified invoice payload
  final String invoicePayload;

  /// Optional. Expiration date of the subscription, in Unix time; for recurring
  /// payments only
  final int? subscriptionExpirationDate;

  /// Optional. True, if the payment is a recurring payment for a subscription
  final bool? isRecurring;

  /// Optional. True, if the payment is the first payment for a subscription
  final bool? isFirstRecurring;

  /// Optional. Identifier of the shipping option chosen by the user
  final String? shippingOptionId;

  /// Optional. Order information provided by the user
  final OrderInfo? orderInfo;

  /// Telegram payment identifier
  final String telegramPaymentChargeId;

  /// Provider payment identifier
  final String providerPaymentChargeId;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'currency': currency,
    'total_amount': totalAmount,
    'invoice_payload': invoicePayload,
    'subscription_expiration_date': ?subscriptionExpirationDate,
    'is_recurring': ?isRecurring,
    'is_first_recurring': ?isFirstRecurring,
    'shipping_option_id': ?shippingOptionId,
    'order_info': ?orderInfo?.toJson(),
    'telegram_payment_charge_id': telegramPaymentChargeId,
    'provider_payment_charge_id': providerPaymentChargeId,
  };
}

/// This object contains basic information about a refunded payment.
final class RefundedPayment {
  /// A RefundedPayment of its fields.
  const RefundedPayment({
    required this.currency,
    required this.totalAmount,
    required this.invoicePayload,
    required this.telegramPaymentChargeId,
    this.providerPaymentChargeId,
  });

  /// Reads a RefundedPayment from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory RefundedPayment.fromJson(Map<String, Object?> json) =>
      RefundedPayment(
        currency: json['currency']! as String,
        totalAmount: (json['total_amount']! as num).toInt(),
        invoicePayload: json['invoice_payload']! as String,
        telegramPaymentChargeId: json['telegram_payment_charge_id']! as String,
        providerPaymentChargeId: json['provider_payment_charge_id'] == null
            ? null
            : json['provider_payment_charge_id']! as String,
      );

  /// Three-letter ISO 4217 currency code, or “XTR” for payments in Telegram
  /// Stars. Currently, always “XTR”.
  final String currency;

  /// Total refunded price in the smallest units of the currency (integer, not
  /// float/double). For example, for a price of US$ 1.45, total_amount = 145.
  /// See the exp parameter in currencies.json; it shows the number of digits
  /// past the decimal point for each currency (2 for the majority of
  /// currencies).
  final int totalAmount;

  /// Bot-specified invoice payload
  final String invoicePayload;

  /// Telegram payment identifier
  final String telegramPaymentChargeId;

  /// Optional. Provider payment identifier
  final String? providerPaymentChargeId;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'currency': currency,
    'total_amount': totalAmount,
    'invoice_payload': invoicePayload,
    'telegram_payment_charge_id': telegramPaymentChargeId,
    'provider_payment_charge_id': ?providerPaymentChargeId,
  };
}

/// This object contains information about an incoming shipping query.
final class ShippingQuery {
  /// A ShippingQuery of its fields.
  const ShippingQuery({
    required this.id,
    required this.from,
    required this.invoicePayload,
    required this.shippingAddress,
  });

  /// Reads a ShippingQuery from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory ShippingQuery.fromJson(Map<String, Object?> json) => ShippingQuery(
    id: json['id']! as String,
    from: User.fromJson(json['from']! as Map<String, Object?>),
    invoicePayload: json['invoice_payload']! as String,
    shippingAddress: ShippingAddress.fromJson(
      json['shipping_address']! as Map<String, Object?>,
    ),
  );

  /// Unique query identifier
  final String id;

  /// User who sent the query
  final User from;

  /// Bot-specified invoice payload
  final String invoicePayload;

  /// User-specified shipping address
  final ShippingAddress shippingAddress;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'from': from.toJson(),
    'invoice_payload': invoicePayload,
    'shipping_address': shippingAddress.toJson(),
  };
}

/// This object contains information about an incoming pre-checkout query.
final class PreCheckoutQuery {
  /// A PreCheckoutQuery of its fields.
  const PreCheckoutQuery({
    required this.id,
    required this.from,
    required this.currency,
    required this.totalAmount,
    required this.invoicePayload,
    this.shippingOptionId,
    this.orderInfo,
  });

  /// Reads a PreCheckoutQuery from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory PreCheckoutQuery.fromJson(Map<String, Object?> json) =>
      PreCheckoutQuery(
        id: json['id']! as String,
        from: User.fromJson(json['from']! as Map<String, Object?>),
        currency: json['currency']! as String,
        totalAmount: (json['total_amount']! as num).toInt(),
        invoicePayload: json['invoice_payload']! as String,
        shippingOptionId: json['shipping_option_id'] == null
            ? null
            : json['shipping_option_id']! as String,
        orderInfo: json['order_info'] == null
            ? null
            : OrderInfo.fromJson(json['order_info']! as Map<String, Object?>),
      );

  /// Unique query identifier
  final String id;

  /// User who sent the query
  final User from;

  /// Three-letter ISO 4217 currency code, or “XTR” for payments in Telegram
  /// Stars
  final String currency;

  /// Total price in the smallest units of the currency (integer, not
  /// float/double). For example, for a price of US$ 1.45, total_amount = 145.
  /// See the exp parameter in currencies.json; it shows the number of digits
  /// past the decimal point for each currency (2 for the majority of
  /// currencies).
  final int totalAmount;

  /// Bot-specified invoice payload
  final String invoicePayload;

  /// Optional. Identifier of the shipping option chosen by the user
  final String? shippingOptionId;

  /// Optional. Order information provided by the user
  final OrderInfo? orderInfo;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'from': from.toJson(),
    'currency': currency,
    'total_amount': totalAmount,
    'invoice_payload': invoicePayload,
    'shipping_option_id': ?shippingOptionId,
    'order_info': ?orderInfo?.toJson(),
  };
}

/// This object contains information about a paid media purchase.
final class PaidMediaPurchased {
  /// A PaidMediaPurchased of its fields.
  const PaidMediaPurchased({
    required this.from,
    required this.paidMediaPayload,
  });

  /// Reads a PaidMediaPurchased from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory PaidMediaPurchased.fromJson(Map<String, Object?> json) =>
      PaidMediaPurchased(
        from: User.fromJson(json['from']! as Map<String, Object?>),
        paidMediaPayload: json['paid_media_payload']! as String,
      );

  /// User who purchased the media
  final User from;

  /// Bot-specified paid media payload
  final String paidMediaPayload;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'from': from.toJson(),
    'paid_media_payload': paidMediaPayload,
  };
}

/// This object describes the state of a revenue withdrawal operation.
/// Currently, it can be one of
sealed class RevenueWithdrawalState {
  const RevenueWithdrawalState();

  /// Reads the member the JSON describes; an unknown one is [UnknownRevenueWithdrawalState].
  factory RevenueWithdrawalState.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'pending':
        return RevenueWithdrawalStatePending.fromJson(json);
      case 'succeeded':
        return RevenueWithdrawalStateSucceeded.fromJson(json);
      case 'failed':
        return RevenueWithdrawalStateFailed.fromJson(json);
      default:
        return UnknownRevenueWithdrawalState(json);
    }
  }

  /// The kind of RevenueWithdrawalState.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A RevenueWithdrawalState of a kind newer than the model, kept as Telegram sent it.
final class UnknownRevenueWithdrawalState extends RevenueWithdrawalState {
  /// The member [json].
  const UnknownRevenueWithdrawalState(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// The withdrawal is in progress.
final class RevenueWithdrawalStatePending implements RevenueWithdrawalState {
  /// A RevenueWithdrawalStatePending of its fields.
  const RevenueWithdrawalStatePending();

  /// Reads a RevenueWithdrawalStatePending from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory RevenueWithdrawalStatePending.fromJson(Map<String, Object?> _) =>
      const RevenueWithdrawalStatePending();

  @override
  String get type => 'pending';

  @override
  Map<String, Object?> toJson() => {'type': 'pending'};
}

/// The withdrawal succeeded.
final class RevenueWithdrawalStateSucceeded implements RevenueWithdrawalState {
  /// A RevenueWithdrawalStateSucceeded of its fields.
  const RevenueWithdrawalStateSucceeded({
    required this.date,
    required this.url,
  });

  /// Reads a RevenueWithdrawalStateSucceeded from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory RevenueWithdrawalStateSucceeded.fromJson(Map<String, Object?> json) =>
      RevenueWithdrawalStateSucceeded(
        date: (json['date']! as num).toInt(),
        url: json['url']! as String,
      );

  /// Date the withdrawal was completed in Unix time
  final int date;

  /// An HTTPS URL that can be used to see transaction details
  final String url;

  @override
  String get type => 'succeeded';

  @override
  Map<String, Object?> toJson() => {
    'type': 'succeeded',
    'date': date,
    'url': url,
  };
}

/// The withdrawal failed and the transaction was refunded.
final class RevenueWithdrawalStateFailed implements RevenueWithdrawalState {
  /// A RevenueWithdrawalStateFailed of its fields.
  const RevenueWithdrawalStateFailed();

  /// Reads a RevenueWithdrawalStateFailed from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory RevenueWithdrawalStateFailed.fromJson(Map<String, Object?> _) =>
      const RevenueWithdrawalStateFailed();

  @override
  String get type => 'failed';

  @override
  Map<String, Object?> toJson() => {'type': 'failed'};
}

/// Contains information about the affiliate that received a commission via this
/// transaction.
final class AffiliateInfo {
  /// An AffiliateInfo of its fields.
  const AffiliateInfo({
    required this.commissionPerMille,
    required this.amount,
    this.affiliateUser,
    this.affiliateChat,
    this.nanostarAmount,
  });

  /// Reads an AffiliateInfo from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory AffiliateInfo.fromJson(Map<String, Object?> json) => AffiliateInfo(
    affiliateUser: json['affiliate_user'] == null
        ? null
        : User.fromJson(json['affiliate_user']! as Map<String, Object?>),
    affiliateChat: json['affiliate_chat'] == null
        ? null
        : Chat.fromJson(json['affiliate_chat']! as Map<String, Object?>),
    commissionPerMille: (json['commission_per_mille']! as num).toInt(),
    amount: (json['amount']! as num).toInt(),
    nanostarAmount: json['nanostar_amount'] == null
        ? null
        : (json['nanostar_amount']! as num).toInt(),
  );

  /// Optional. The bot or the user that received an affiliate commission if it
  /// was received by a bot or a user
  final User? affiliateUser;

  /// Optional. The chat that received an affiliate commission if it was
  /// received by a chat
  final Chat? affiliateChat;

  /// The number of Telegram Stars received by the affiliate for each 1000
  /// Telegram Stars received by the bot from referred users
  final int commissionPerMille;

  /// Integer amount of Telegram Stars received by the affiliate from the
  /// transaction, rounded to 0; can be negative for refunds
  final int amount;

  /// Optional. The number of 1/1000000000 shares of Telegram Stars received by
  /// the affiliate; from -999999999 to 999999999; can be negative for refunds
  final int? nanostarAmount;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'affiliate_user': ?affiliateUser?.toJson(),
    'affiliate_chat': ?affiliateChat?.toJson(),
    'commission_per_mille': commissionPerMille,
    'amount': amount,
    'nanostar_amount': ?nanostarAmount,
  };
}

/// This object describes the source of a transaction, or its recipient for
/// outgoing transactions. Currently, it can be one of
sealed class TransactionPartner {
  const TransactionPartner();

  /// Reads the member the JSON describes; an unknown one is [UnknownTransactionPartner].
  factory TransactionPartner.fromJson(Map<String, Object?> json) {
    switch (json['type']) {
      case 'user':
        return TransactionPartnerUser.fromJson(json);
      case 'chat':
        return TransactionPartnerChat.fromJson(json);
      case 'affiliate_program':
        return TransactionPartnerAffiliateProgram.fromJson(json);
      case 'fragment':
        return TransactionPartnerFragment.fromJson(json);
      case 'telegram_ads':
        return TransactionPartnerTelegramAds.fromJson(json);
      case 'telegram_api':
        return TransactionPartnerTelegramApi.fromJson(json);
      case 'other':
        return TransactionPartnerOther.fromJson(json);
      default:
        return UnknownTransactionPartner(json);
    }
  }

  /// The kind of TransactionPartner.
  String get type;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A TransactionPartner of a kind newer than the model, kept as Telegram sent it.
final class UnknownTransactionPartner extends TransactionPartner {
  /// The member [json].
  const UnknownTransactionPartner(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get type => json['type'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// Describes a transaction with a user.
final class TransactionPartnerUser implements TransactionPartner {
  /// A TransactionPartnerUser of its fields.
  const TransactionPartnerUser({
    required this.transactionType,
    required this.user,
    this.affiliate,
    this.invoicePayload,
    this.subscriptionPeriod,
    this.paidMedia,
    this.paidMediaPayload,
    this.gift,
    this.premiumSubscriptionDuration,
  });

  /// Reads a TransactionPartnerUser from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory TransactionPartnerUser.fromJson(
    Map<String, Object?> json,
  ) => TransactionPartnerUser(
    transactionType: json['transaction_type']! as String,
    user: User.fromJson(json['user']! as Map<String, Object?>),
    affiliate: json['affiliate'] == null
        ? null
        : AffiliateInfo.fromJson(json['affiliate']! as Map<String, Object?>),
    invoicePayload: json['invoice_payload'] == null
        ? null
        : json['invoice_payload']! as String,
    subscriptionPeriod: json['subscription_period'] == null
        ? null
        : (json['subscription_period']! as num).toInt(),
    paidMedia: json['paid_media'] == null
        ? null
        : [
            for (final e in json['paid_media']! as List<Object?>)
              PaidMedia.fromJson(e! as Map<String, Object?>),
          ],
    paidMediaPayload: json['paid_media_payload'] == null
        ? null
        : json['paid_media_payload']! as String,
    gift: json['gift'] == null
        ? null
        : Gift.fromJson(json['gift']! as Map<String, Object?>),
    premiumSubscriptionDuration: json['premium_subscription_duration'] == null
        ? null
        : (json['premium_subscription_duration']! as num).toInt(),
  );

  /// Type of the transaction, currently one of “invoice_payment” for payments
  /// via invoices, “paid_media_payment” for payments for paid media,
  /// “gift_purchase” for gifts sent by the bot, “premium_purchase” for Telegram
  /// Premium subscriptions gifted by the bot, “business_account_transfer” for
  /// direct transfers from managed business accounts
  final String transactionType;

  /// Information about the user
  final User user;

  /// Optional. Information about the affiliate that received a commission via
  /// this transaction. Can be available only for “invoice_payment” and
  /// “paid_media_payment” transactions.
  final AffiliateInfo? affiliate;

  /// Optional. Bot-specified invoice payload. Can be available only for
  /// “invoice_payment” transactions.
  final String? invoicePayload;

  /// Optional. The duration of the paid subscription. Can be available only for
  /// “invoice_payment” transactions.
  final int? subscriptionPeriod;

  /// Optional. Information about the paid media bought by the user; for
  /// “paid_media_payment” transactions only
  final List<PaidMedia>? paidMedia;

  /// Optional. Bot-specified paid media payload. Can be available only for
  /// “paid_media_payment” transactions.
  final String? paidMediaPayload;

  /// Optional. The gift sent to the user by the bot; for “gift_purchase”
  /// transactions only
  final Gift? gift;

  /// Optional. Number of months the gifted Telegram Premium subscription will
  /// be active for; for “premium_purchase” transactions only
  final int? premiumSubscriptionDuration;

  @override
  String get type => 'user';

  @override
  Map<String, Object?> toJson() => {
    'type': 'user',
    'transaction_type': transactionType,
    'user': user.toJson(),
    'affiliate': ?affiliate?.toJson(),
    'invoice_payload': ?invoicePayload,
    'subscription_period': ?subscriptionPeriod,
    if (paidMedia case final paidMedia?)
      'paid_media': [for (final e in paidMedia) e.toJson()],
    'paid_media_payload': ?paidMediaPayload,
    'gift': ?gift?.toJson(),
    'premium_subscription_duration': ?premiumSubscriptionDuration,
  };
}

/// Describes a transaction with a chat.
final class TransactionPartnerChat implements TransactionPartner {
  /// A TransactionPartnerChat of its fields.
  const TransactionPartnerChat({required this.chat, this.gift});

  /// Reads a TransactionPartnerChat from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory TransactionPartnerChat.fromJson(Map<String, Object?> json) =>
      TransactionPartnerChat(
        chat: Chat.fromJson(json['chat']! as Map<String, Object?>),
        gift: json['gift'] == null
            ? null
            : Gift.fromJson(json['gift']! as Map<String, Object?>),
      );

  /// Information about the chat
  final Chat chat;

  /// Optional. The gift sent to the chat by the bot
  final Gift? gift;

  @override
  String get type => 'chat';

  @override
  Map<String, Object?> toJson() => {
    'type': 'chat',
    'chat': chat.toJson(),
    'gift': ?gift?.toJson(),
  };
}

/// Describes the affiliate program that issued the affiliate commission
/// received via this transaction.
final class TransactionPartnerAffiliateProgram implements TransactionPartner {
  /// A TransactionPartnerAffiliateProgram of its fields.
  const TransactionPartnerAffiliateProgram({
    required this.commissionPerMille,
    this.sponsorUser,
  });

  /// Reads a TransactionPartnerAffiliateProgram from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory TransactionPartnerAffiliateProgram.fromJson(
    Map<String, Object?> json,
  ) => TransactionPartnerAffiliateProgram(
    sponsorUser: json['sponsor_user'] == null
        ? null
        : User.fromJson(json['sponsor_user']! as Map<String, Object?>),
    commissionPerMille: (json['commission_per_mille']! as num).toInt(),
  );

  /// Optional. Information about the bot that sponsored the affiliate program
  final User? sponsorUser;

  /// The number of Telegram Stars received by the bot for each 1000 Telegram
  /// Stars received by the affiliate program sponsor from referred users
  final int commissionPerMille;

  @override
  String get type => 'affiliate_program';

  @override
  Map<String, Object?> toJson() => {
    'type': 'affiliate_program',
    'sponsor_user': ?sponsorUser?.toJson(),
    'commission_per_mille': commissionPerMille,
  };
}

/// Describes a withdrawal transaction with Fragment.
final class TransactionPartnerFragment implements TransactionPartner {
  /// A TransactionPartnerFragment of its fields.
  const TransactionPartnerFragment({this.withdrawalState});

  /// Reads a TransactionPartnerFragment from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory TransactionPartnerFragment.fromJson(Map<String, Object?> json) =>
      TransactionPartnerFragment(
        withdrawalState: json['withdrawal_state'] == null
            ? null
            : RevenueWithdrawalState.fromJson(
                json['withdrawal_state']! as Map<String, Object?>,
              ),
      );

  /// Optional. State of the transaction if the transaction is outgoing
  final RevenueWithdrawalState? withdrawalState;

  @override
  String get type => 'fragment';

  @override
  Map<String, Object?> toJson() => {
    'type': 'fragment',
    'withdrawal_state': ?withdrawalState?.toJson(),
  };
}

/// Describes a withdrawal transaction to the Telegram Ads platform.
final class TransactionPartnerTelegramAds implements TransactionPartner {
  /// A TransactionPartnerTelegramAds of its fields.
  const TransactionPartnerTelegramAds();

  /// Reads a TransactionPartnerTelegramAds from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory TransactionPartnerTelegramAds.fromJson(Map<String, Object?> _) =>
      const TransactionPartnerTelegramAds();

  @override
  String get type => 'telegram_ads';

  @override
  Map<String, Object?> toJson() => {'type': 'telegram_ads'};
}

/// Describes a transaction with payment for paid broadcasting.
final class TransactionPartnerTelegramApi implements TransactionPartner {
  /// A TransactionPartnerTelegramApi of its fields.
  const TransactionPartnerTelegramApi({required this.requestCount});

  /// Reads a TransactionPartnerTelegramApi from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory TransactionPartnerTelegramApi.fromJson(Map<String, Object?> json) =>
      TransactionPartnerTelegramApi(
        requestCount: (json['request_count']! as num).toInt(),
      );

  /// The number of successful requests that exceeded regular limits and were
  /// therefore billed
  final int requestCount;

  @override
  String get type => 'telegram_api';

  @override
  Map<String, Object?> toJson() => {
    'type': 'telegram_api',
    'request_count': requestCount,
  };
}

/// Describes a transaction with an unknown source or recipient.
final class TransactionPartnerOther implements TransactionPartner {
  /// A TransactionPartnerOther of its fields.
  const TransactionPartnerOther();

  /// Reads a TransactionPartnerOther from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory TransactionPartnerOther.fromJson(Map<String, Object?> _) =>
      const TransactionPartnerOther();

  @override
  String get type => 'other';

  @override
  Map<String, Object?> toJson() => {'type': 'other'};
}

/// Describes a Telegram Star transaction. Note that if the buyer initiates a
/// chargeback with the payment provider from whom they acquired Stars (e.g.,
/// Apple, Google) following this transaction, the refunded Stars will be
/// deducted from the bot's balance. This is outside of Telegram's control.
final class StarTransaction {
  /// A StarTransaction of its fields.
  const StarTransaction({
    required this.id,
    required this.amount,
    required this.date,
    this.nanostarAmount,
    this.source,
    this.receiver,
  });

  /// Reads a StarTransaction from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory StarTransaction.fromJson(Map<String, Object?> json) =>
      StarTransaction(
        id: json['id']! as String,
        amount: (json['amount']! as num).toInt(),
        nanostarAmount: json['nanostar_amount'] == null
            ? null
            : (json['nanostar_amount']! as num).toInt(),
        date: (json['date']! as num).toInt(),
        source: json['source'] == null
            ? null
            : TransactionPartner.fromJson(
                json['source']! as Map<String, Object?>,
              ),
        receiver: json['receiver'] == null
            ? null
            : TransactionPartner.fromJson(
                json['receiver']! as Map<String, Object?>,
              ),
      );

  /// Unique identifier of the transaction. Coincides with the identifier of the
  /// original transaction for refund transactions. Coincides with
  /// SuccessfulPayment.telegram_payment_charge_id for successful incoming
  /// payments from users.
  final String id;

  /// Integer amount of Telegram Stars transferred by the transaction
  final int amount;

  /// Optional. The number of 1/1000000000 shares of Telegram Stars transferred
  /// by the transaction; from 0 to 999999999
  final int? nanostarAmount;

  /// Date the transaction was created in Unix time
  final int date;

  /// Optional. Source of an incoming transaction (e.g., a user purchasing goods
  /// or services, Fragment refunding a failed withdrawal). Only for incoming
  /// transactions.
  final TransactionPartner? source;

  /// Optional. Receiver of an outgoing transaction (e.g., a user for a purchase
  /// refund, Fragment for a withdrawal). Only for outgoing transactions.
  final TransactionPartner? receiver;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'id': id,
    'amount': amount,
    'nanostar_amount': ?nanostarAmount,
    'date': date,
    'source': ?source?.toJson(),
    'receiver': ?receiver?.toJson(),
  };
}

/// Contains a list of Telegram Star transactions.
final class StarTransactions {
  /// A StarTransactions of its fields.
  const StarTransactions({required this.transactions});

  /// Reads a StarTransactions from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory StarTransactions.fromJson(Map<String, Object?> json) =>
      StarTransactions(
        transactions: [
          for (final e in json['transactions']! as List<Object?>)
            StarTransaction.fromJson(e! as Map<String, Object?>),
        ],
      );

  /// The list of transactions
  final List<StarTransaction> transactions;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'transactions': [for (final e in transactions) e.toJson()],
  };
}
