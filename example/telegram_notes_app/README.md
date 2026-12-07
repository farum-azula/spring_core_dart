# telegram_notes_app

The notes Mini App of the Telegram starter's example: the notes of the
bot's user, added, ticked and deleted in an app Telegram opens. Its
endpoints are the bot's server's
([../../framework/starters/integrations/spring_boot_starter_telegram/example](../../framework/starters/integrations/spring_boot_starter_telegram/example/example.dart),
`/api/notes`, the notes the bot keeps), which also serves its build: one
origin, Telegram's init data with each call, nobody logs in.

## Run it in Telegram's test environment

1. A bot of the test environment (BotFather of the test account) and its
   token.
2. Build the app: `flutter build web --wasm` here (the build writes
   Telegram's script into `web/index.html`).
3. A public address of this machine for Telegram, for example a tunnel
   to port 8080 (the test environment accepts plain HTTP).
4. Start the bot's server from `spring_boot_starter_telegram`:

   ```sh
   TELEGRAM_BOT_TOKEN=<token> TELEGRAM_MINI_APP_URL=<the public address> \
     dart run example/example.dart
   ```

5. In the bot, send `/app` and press Open.

## Tests

`flutter test`: the screen over a server played in memory. The server's
side is tested in the starter (`test/example/notes_app_test.dart`).
