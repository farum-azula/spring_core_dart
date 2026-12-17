/// The A2UI catalog of a Telegram message, as an A2UI v1.0 catalog
/// document: what an agent's model may write for a bot to send. A
/// `Message` holds, in order, a `Text` (its formatting as Telegram's
/// entities), a `Photo` or a `Document`, an `InlineKeyboard` of
/// `KeyboardRow`s of `ActionButton`s (each an A2UI action, which the bot
/// answers as a callback query) and `UrlButton`s, or a `Poll`.
///
/// The starter has no renderer of it: the application's bot sends what a
/// surface holds with the Bot API's methods. An agent on a server (the AI
/// starter's `A2uiAgent`) prompts its model with it and checks each reply
/// against it, when `spring.ai.a2ui.catalogs` names [location]; that also
/// puts the resource in the build (the starter's
/// `springBootStarterTelegramA2uiCatalogAutoConfiguration`), and nothing
/// else of it ships otherwise. The starter does not depend on the AI
/// starter.
///
/// ```yaml
/// spring:
///   ai:
///     a2ui:
///       catalogs:
///         - resources:a2ui/telegram_message_catalog.json
/// ```
///
/// Its URLs are marked (`"x-a2ui-url"`) for the agent's origin checks: a
/// photo's or a document's URL must be of an origin of
/// `spring.ai.a2ui.media.allowed-origins`, a link button's or a text_link's
/// of `spring.ai.a2ui.links.allowed-origins`; both lists are empty by
/// default, so a URL is refused until its origin is allowed. A Telegram
/// `file_id` is no URL and passes.
///
/// A client that draws Telegram messages names [id] among its
/// `supportedCatalogIds`.
abstract final class TelegramMessageCatalog {
  /// The catalog's id, `telegram:a2ui/message/v1`: the `catalogId` of a
  /// surface of a Telegram message.
  static const id = 'telegram:a2ui/message/v1';

  /// The path of the resource below `resources:`.
  static const path = 'a2ui/telegram_message_catalog.json';

  /// The resource's location, `resources:a2ui/telegram_message_catalog.json`,
  /// as `spring.ai.a2ui.catalogs` names it.
  static const location = 'resources:$path';

  /// The catalog document's JSON, the resource's content.
  static const document = r'''
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "protocolVersion": "1.0",
  "catalogId": "telegram:a2ui/message/v1",
  "title": "Telegram message",
  "description": "One message a Telegram bot sends: text, a photo or a document, buttons under it, or a poll.",
  "instructions": "Write each message as one surface whose root is a Message. Its children come in this order: at most one Text, at most one Photo or Document, at most one InlineKeyboard; a Poll goes alone in a Message. A Text holds 1 to 4096 characters, a caption 0 to 1024. An InlineKeyboard holds KeyboardRows, a KeyboardRow holds ActionButtons and UrlButtons. An ActionButton's action comes back as an action of its name and context; a UrlButton opens its https link. Format text with entities, not with Markdown or HTML: each entity names a type and the offset and length of its text in UTF-16 code units.",
  "components": {
    "Message": {
      "type": "object",
      "description": "A Telegram message: its parts, in order.",
      "properties": {
        "children": {
          "$ref": "common_types.json#/$defs/ChildList",
          "description": "The ids of its parts: a Text, a Photo or a Document, an InlineKeyboard; or a Poll alone."
        }
      },
      "required": [
        "children"
      ]
    },
    "Text": {
      "type": "object",
      "description": "The text of a message, formatted by entities.",
      "properties": {
        "text": {
          "$ref": "common_types.json#/$defs/DynamicString",
          "description": "The text, 1 to 4096 characters."
        },
        "entities": {
          "type": "array",
          "description": "The formatting of parts of the text.",
          "items": {
            "type": "object",
            "properties": {
              "type": {
                "type": "string",
                "enum": [
                  "bold",
                  "italic",
                  "underline",
                  "strikethrough",
                  "spoiler",
                  "blockquote",
                  "expandable_blockquote",
                  "code",
                  "pre",
                  "text_link"
                ],
                "description": "The formatting; text_link makes the part a link to url."
              },
              "offset": {
                "type": "integer",
                "minimum": 0,
                "description": "Where the part starts, in UTF-16 code units."
              },
              "length": {
                "type": "integer",
                "minimum": 1,
                "description": "The part's length, in UTF-16 code units."
              },
              "url": {
                "type": "string",
                "pattern": "^https://",
                "x-a2ui-url": "link",
                "description": "The https link of a text_link, of an origin the agent allows for links."
              }
            },
            "required": [
              "type",
              "offset",
              "length"
            ],
            "additionalProperties": false
          }
        }
      },
      "required": [
        "text"
      ]
    },
    "Photo": {
      "type": "object",
      "description": "A photo, with a caption.",
      "properties": {
        "photo": {
          "$ref": "common_types.json#/$defs/DynamicString",
          "x-a2ui-url": "media",
          "description": "The https URL of the photo, of an origin the agent allows for media, or the file_id of a photo Telegram has."
        },
        "caption": {
          "$ref": "common_types.json#/$defs/DynamicString",
          "description": "The caption, 0 to 1024 characters."
        }
      },
      "required": [
        "photo"
      ]
    },
    "Document": {
      "type": "object",
      "description": "A file, with a caption.",
      "properties": {
        "document": {
          "$ref": "common_types.json#/$defs/DynamicString",
          "x-a2ui-url": "media",
          "description": "The https URL of the file, of an origin the agent allows for media, or the file_id of a file Telegram has."
        },
        "caption": {
          "$ref": "common_types.json#/$defs/DynamicString",
          "description": "The caption, 0 to 1024 characters."
        }
      },
      "required": [
        "document"
      ]
    },
    "InlineKeyboard": {
      "type": "object",
      "description": "The buttons under a message, in rows.",
      "properties": {
        "children": {
          "$ref": "common_types.json#/$defs/ChildList",
          "description": "The ids of its KeyboardRows, top to bottom."
        }
      },
      "required": [
        "children"
      ]
    },
    "KeyboardRow": {
      "type": "object",
      "description": "One row of an InlineKeyboard.",
      "properties": {
        "children": {
          "$ref": "common_types.json#/$defs/ChildList",
          "description": "The ids of its ActionButtons and UrlButtons, left to right."
        }
      },
      "required": [
        "children"
      ]
    },
    "ActionButton": {
      "type": "object",
      "description": "A button whose tap comes back as an action.",
      "properties": {
        "text": {
          "$ref": "common_types.json#/$defs/DynamicString",
          "description": "The button's label."
        },
        "action": {
          "$ref": "common_types.json#/$defs/Action",
          "description": "The action a tap sends: an event of a name and a context."
        }
      },
      "required": [
        "text",
        "action"
      ]
    },
    "UrlButton": {
      "type": "object",
      "description": "A button that opens a link.",
      "properties": {
        "text": {
          "$ref": "common_types.json#/$defs/DynamicString",
          "description": "The button's label."
        },
        "url": {
          "type": "string",
          "pattern": "^https://",
          "x-a2ui-url": "link",
          "description": "The https link a tap opens, of an origin the agent allows for links."
        }
      },
      "required": [
        "text",
        "url"
      ]
    },
    "Poll": {
      "type": "object",
      "description": "A poll: a question and its answer options.",
      "properties": {
        "question": {
          "$ref": "common_types.json#/$defs/DynamicString",
          "description": "The question, 1 to 300 characters."
        },
        "options": {
          "type": "array",
          "description": "The answer options, 1 to 12, each 1 to 100 characters.",
          "items": {
            "type": "string",
            "minLength": 1,
            "maxLength": 100
          },
          "minItems": 1,
          "maxItems": 12
        }
      },
      "required": [
        "question",
        "options"
      ]
    }
  }
}
''';
}
