# Payments and Telegram Stars

Read on 2 December 2026 from the [Bot API](https://core.telegram.org/bots/api)
(10.5) and [Bot Features](https://core.telegram.org/bots/features).

Digital goods are paid in Telegram Stars (currency `XTR`); physical
goods through third-party providers. Telegram takes no fee and keeps no
payment data. The test provider is "Stripe TEST MODE".

## The flow

1. `sendInvoice` (or a link from `createInvoiceLink`, or an invoice in an
   inline result).
2. `shipping_query` (flexible invoices only), answered with
   `answerShippingQuery`.
3. `pre_checkout_query`, answered with `answerPreCheckoutQuery` **within
   10 seconds**.
4. The `successful_payment` service message; later possibly
   `refunded_payment`.

## Methods

**sendInvoice**
- Required: `chat_id`, `title` (1–32), `description` (1–255), `payload`
  (1–128 bytes, the bot's own, not shown), `currency` (ISO 4217, or
  `XTR`), `prices` (LabeledPrice[]; exactly one for Stars).
- Optional: `provider_token` (empty for Stars), `max_tip_amount` and
  `suggested_tip_amounts` (at most 4; not for Stars), `start_parameter`,
  `provider_data`, `photo_*`, the `need_*` flags, `send_*_to_provider`,
  `is_flexible`, the usual send options.
- `reply_markup`: none shows one Pay button; given, its first button must
  be a Pay button.

**createInvoiceLink** (returns the link): the same required fields;
`business_connection_id` and `subscription_period` (Stars only; must be
2592000, 30 days; at most 10000 Stars) besides.

**answerShippingQuery:** `shipping_query_id`, `ok`, `shipping_options`
(when ok), `error_message` (when not).

**answerPreCheckoutQuery:** `pre_checkout_query_id`, `ok`,
`error_message` (when not). Within 10 seconds.

**Stars:** `getMyStarBalance` (StarAmount), `getStarTransactions`
(`offset`, `limit` 1–100), `refundStarPayment` (`user_id`,
`telegram_payment_charge_id`), `editUserStarSubscription` (`user_id`,
`telegram_payment_charge_id`, `is_canceled`).

## Types

- **LabeledPrice:** `label`, `amount` (smallest units).
- **Invoice:** `title`, `description`, `start_parameter`, `currency`,
  `total_amount`.
- **ShippingQuery:** `id`, `from`, `invoice_payload`, `shipping_address`.
- **ShippingAddress:** `country_code` (ISO 3166-1 alpha-2), `state`,
  `city`, `street_line1`, `street_line2`, `post_code`.
- **ShippingOption:** `id`, `title`, `prices`.
- **PreCheckoutQuery:** `id`, `from`, `currency`, `total_amount`,
  `invoice_payload`; `shipping_option_id`, `order_info`.
- **OrderInfo:** `name`, `phone_number`, `email`, `shipping_address`.
- **SuccessfulPayment:** `currency`, `total_amount`, `invoice_payload`,
  `telegram_payment_charge_id`, `provider_payment_charge_id`;
  `subscription_expiration_date`, `is_recurring`, `is_first_recurring`,
  `shipping_option_id`, `order_info`.
- **RefundedPayment:** `currency` (always `XTR`), `total_amount`,
  `invoice_payload`, `telegram_payment_charge_id`,
  `provider_payment_charge_id`.

## Subscriptions and paid media

- The `subscription` update (`BotSubscriptionUpdated`, 10.2): `user`,
  `invoice_payload`, `state` (`canceled`, `active`, `failed`).
- Paid media: `sendPaidMedia` (1–25000 Stars); the
  `purchased_paid_media` update (`PaidMediaPurchased`: `from`,
  `paid_media_payload`); `PaidMediaInfo` (`star_count`, `paid_media`);
  kinds `PaidMediaPhoto`, `PaidMediaVideo`, `PaidMediaLivePhoto`,
  `PaidMediaPreview`.
- Paid broadcasts: `allow_paid_broadcast` (see [bot-api.md](bot-api.md)).
