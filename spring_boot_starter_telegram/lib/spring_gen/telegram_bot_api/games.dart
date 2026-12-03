// Written by tool/telegram_bot_api.dart: do not edit.

part of 'telegram_bot_api.dart';

/// This object represents a game. Use BotFather to create and edit games; their
/// short names will act as unique identifiers.
final class Game {
  /// A Game of its fields.
  const Game({
    required this.title,
    required this.description,
    required this.photo,
    this.text,
    this.textEntities,
    this.animation,
  });

  /// Reads a Game from the JSON of the Bot API; unknown fields are ignored.
  factory Game.fromJson(Map<String, Object?> json) => Game(
    title: json['title']! as String,
    description: json['description']! as String,
    photo: [
      for (final e in json['photo']! as List<Object?>)
        PhotoSize.fromJson(e! as Map<String, Object?>),
    ],
    text: json['text'] == null ? null : json['text']! as String,
    textEntities: json['text_entities'] == null
        ? null
        : [
            for (final e in json['text_entities']! as List<Object?>)
              MessageEntity.fromJson(e! as Map<String, Object?>),
          ],
    animation: json['animation'] == null
        ? null
        : Animation.fromJson(json['animation']! as Map<String, Object?>),
  );

  /// Title of the game
  final String title;

  /// Description of the game
  final String description;

  /// Photo that will be displayed in the game message in chats
  final List<PhotoSize> photo;

  /// Optional. Brief description of the game or high scores included in the
  /// game message. Can be automatically edited to include current high scores
  /// for the game when the bot calls setGameScore, or manually edited using
  /// editMessageText. 0-4096 characters.
  final String? text;

  /// Optional. Special entities that appear in text, such as usernames, URLs,
  /// bot commands, etc.
  final List<MessageEntity>? textEntities;

  /// Optional. Animation that will be displayed in the game message in chats.
  /// Upload via BotFather.
  final Animation? animation;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'title': title,
    'description': description,
    'photo': [for (final e in photo) e.toJson()],
    'text': ?text,
    if (textEntities case final textEntities?)
      'text_entities': [for (final e in textEntities) e.toJson()],
    'animation': ?animation?.toJson(),
  };
}

/// A placeholder, currently holds no information. Use BotFather to set up your
/// game.
final class CallbackGame {
  /// A CallbackGame of its fields.
  const CallbackGame();

  /// Reads a CallbackGame from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory CallbackGame.fromJson(Map<String, Object?> _) => const CallbackGame();

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {};
}

/// This object represents one row of the high scores table for a game.
///
/// And that's about all we've got for now.If you've got any questions, please
/// check out our Bot FAQ »
final class GameHighScore {
  /// A GameHighScore of its fields.
  const GameHighScore({
    required this.position,
    required this.user,
    required this.score,
  });

  /// Reads a GameHighScore from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory GameHighScore.fromJson(Map<String, Object?> json) => GameHighScore(
    position: (json['position']! as num).toInt(),
    user: User.fromJson(json['user']! as Map<String, Object?>),
    score: (json['score']! as num).toInt(),
  );

  /// Position in high score table for the game
  final int position;

  /// User
  final User user;

  /// Score
  final int score;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'position': position,
    'user': user.toJson(),
    'score': score,
  };
}
