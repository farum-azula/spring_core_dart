/// What a dialogue of a model that writes A2UI holds to, whichever side
/// leads it: the `A2uiAgent` of a server, or the `A2uiConversation` of a
/// Flutter app. Not exported: the public names are the constants of those
/// two.
///
/// Apart from the agent, whose file needs A2UI's agent package: the Flutter
/// AI starter's main library reads these (from `src/`, so this file stays
/// where it is) and may not import that one.
abstract final class A2uiDialogue {
  /// How the model is told to answer by default, before the catalogs'
  /// prompt: in a sentence or two, and with forms, choices, lists and cards
  /// as surfaces of the catalog; a new `surfaceId` for each new surface; a
  /// user turn of JSON whose `a2ui` holds the renderer's messages is an
  /// action or an error; an action is answered by updating its surface or
  /// with a new one, and an error by correcting its surface under the same
  /// `surfaceId`.
  static const defaultInstructions = '''
You are the assistant of an app that renders A2UI. Answer in a sentence or
two, and show forms, choices, lists and cards as A2UI surfaces of the app's
catalog.
- Give each new surface a new surfaceId.
- When the user acts on a surface, the next user turn is JSON whose "a2ui"
  holds the renderer's messages: an action with its name and context, or an
  error the renderer met. Answer an action by updating its surface or with a
  new one.
- Answer an error by correcting the surface it names, under the same
  surfaceId: send updateComponents for that surfaceId with the corrected
  components, or send the whole surface again, which replaces it. Do not
  give the corrected surface a new surfaceId.
''';

  /// What follows the catalogs' prompt whatever the instructions say, since
  /// neither format's prompt teaches it: `sendDataModel` on a surface with
  /// inputs, in both notations (`"sendDataModel": true` in A2UI's JSON,
  /// `surface("id", sendDataModel=true)` in Express), and where the user's
  /// values come back (the turn's `metadata.a2uiRendererDataModel`), as
  /// A2UI's specification has the renderer send them.
  static const dataModelInstructions = r'''
## The data model of a surface

- Set sendDataModel to true on a surface with inputs (text fields, choices,
  sliders), so the user's values come back to you: "sendDataModel": true in
  the createSurface of A2UI's JSON, surface("id", sendDataModel=true) in the
  compact format.
- Bind each input to a path of the surface's data model ({"@path": "/form/city"}
  in A2UI's JSON, $/form/city in the compact format), and give it a first
  value there.
- The renderer then sends the data model of those surfaces with each user
  turn, after the user's text or in the JSON of an action, as
  {"metadata": {"a2uiRendererDataModel": {"version": "1.0", "surfaces":
  {"<surfaceId>": {...}}}}}. Read the user's values there; an action's
  context may also carry them, by the same paths.
''';

  /// The context window, in tokens, under which the model writes A2UI's
  /// compact Express format, unless the application names a format.
  static const smallWindow = 32000;

  /// The text of the failure event of a turn in a conversation the agent
  /// did not issue, or issued to another owner: the client that reads it
  /// starts a new conversation.
  static const unknownConversation =
      'The conversation is unknown: start a new one without a '
      'conversationId.';
}
