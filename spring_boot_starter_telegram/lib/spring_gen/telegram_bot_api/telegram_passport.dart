// Written by tool/telegram_bot_api.dart: do not edit.
// ignore_for_file: lines_longer_than_80_chars

part of 'telegram_bot_api.dart';

/// Describes Telegram Passport data shared with the bot by the user.
final class PassportData {
  /// A PassportData of its fields.
  const PassportData({required this.data, required this.credentials});

  /// Reads a PassportData from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory PassportData.fromJson(Map<String, Object?> json) => PassportData(
    data: [
      for (final e in json['data']! as List<Object?>)
        EncryptedPassportElement.fromJson(e! as Map<String, Object?>),
    ],
    credentials: EncryptedCredentials.fromJson(
      json['credentials']! as Map<String, Object?>,
    ),
  );

  /// Array with information shared with the bot about documents and other
  /// Telegram Passport elements
  final List<EncryptedPassportElement> data;

  /// Encrypted credentials required to decrypt the data
  final EncryptedCredentials credentials;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'data': [for (final e in data) e.toJson()],
    'credentials': credentials.toJson(),
  };
}

/// This object represents a file uploaded to Telegram Passport. Currently all
/// Telegram Passport files are in JPEG format when decrypted and don't exceed
/// 10MB.
final class PassportFile {
  /// A PassportFile of its fields.
  const PassportFile({
    required this.fileId,
    required this.fileUniqueId,
    required this.fileSize,
    required this.fileDate,
  });

  /// Reads a PassportFile from the JSON of the Bot API; unknown fields are
  /// ignored.
  factory PassportFile.fromJson(Map<String, Object?> json) => PassportFile(
    fileId: json['file_id']! as String,
    fileUniqueId: json['file_unique_id']! as String,
    fileSize: (json['file_size']! as num).toInt(),
    fileDate: (json['file_date']! as num).toInt(),
  );

  /// Identifier for this file, which can be used to download or reuse the file
  final String fileId;

  /// Unique identifier for this file, which is supposed to be the same over
  /// time and for different bots. Can't be used to download or reuse the file.
  final String fileUniqueId;

  /// File size in bytes
  final int fileSize;

  /// Unix time when the file was uploaded
  final int fileDate;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'file_id': fileId,
    'file_unique_id': fileUniqueId,
    'file_size': fileSize,
    'file_date': fileDate,
  };
}

/// Describes documents or other Telegram Passport elements shared with the bot
/// by the user.
final class EncryptedPassportElement {
  /// An EncryptedPassportElement of its fields.
  const EncryptedPassportElement({
    required this.type,
    required this.hash,
    this.data,
    this.phoneNumber,
    this.email,
    this.files,
    this.frontSide,
    this.reverseSide,
    this.selfie,
    this.translation,
  });

  /// Reads an EncryptedPassportElement from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory EncryptedPassportElement.fromJson(
    Map<String, Object?> json,
  ) => EncryptedPassportElement(
    type: json['type']! as String,
    data: json['data'] == null ? null : json['data']! as String,
    phoneNumber: json['phone_number'] == null
        ? null
        : json['phone_number']! as String,
    email: json['email'] == null ? null : json['email']! as String,
    files: json['files'] == null
        ? null
        : [
            for (final e in json['files']! as List<Object?>)
              PassportFile.fromJson(e! as Map<String, Object?>),
          ],
    frontSide: json['front_side'] == null
        ? null
        : PassportFile.fromJson(json['front_side']! as Map<String, Object?>),
    reverseSide: json['reverse_side'] == null
        ? null
        : PassportFile.fromJson(json['reverse_side']! as Map<String, Object?>),
    selfie: json['selfie'] == null
        ? null
        : PassportFile.fromJson(json['selfie']! as Map<String, Object?>),
    translation: json['translation'] == null
        ? null
        : [
            for (final e in json['translation']! as List<Object?>)
              PassportFile.fromJson(e! as Map<String, Object?>),
          ],
    hash: json['hash']! as String,
  );

  /// Element type. One of “personal_details”, “passport”, “driver_license”,
  /// “identity_card”, “internal_passport”, “address”, “utility_bill”,
  /// “bank_statement”, “rental_agreement”, “passport_registration”,
  /// “temporary_registration”, “phone_number”, “email”.
  final String type;

  /// Optional. Base64-encoded encrypted Telegram Passport element data provided
  /// by the user; available only for “personal_details”, “passport”,
  /// “driver_license”, “identity_card”, “internal_passport” and “address”
  /// types. Can be decrypted and verified using the accompanying
  /// EncryptedCredentials.
  final String? data;

  /// Optional. User's verified phone number; available only for “phone_number”
  /// type
  final String? phoneNumber;

  /// Optional. User's verified email address; available only for “email” type
  final String? email;

  /// Optional. Array of encrypted files with documents provided by the user;
  /// available only for “utility_bill”, “bank_statement”, “rental_agreement”,
  /// “passport_registration” and “temporary_registration” types. Files can be
  /// decrypted and verified using the accompanying EncryptedCredentials.
  final List<PassportFile>? files;

  /// Optional. Encrypted file with the front side of the document, provided by
  /// the user; available only for “passport”, “driver_license”, “identity_card”
  /// and “internal_passport”. The file can be decrypted and verified using the
  /// accompanying EncryptedCredentials.
  final PassportFile? frontSide;

  /// Optional. Encrypted file with the reverse side of the document, provided
  /// by the user; available only for “driver_license” and “identity_card”. The
  /// file can be decrypted and verified using the accompanying
  /// EncryptedCredentials.
  final PassportFile? reverseSide;

  /// Optional. Encrypted file with the selfie of the user holding a document,
  /// provided by the user; available if requested for “passport”,
  /// “driver_license”, “identity_card” and “internal_passport”. The file can be
  /// decrypted and verified using the accompanying EncryptedCredentials.
  final PassportFile? selfie;

  /// Optional. Array of encrypted files with translated versions of documents
  /// provided by the user; available if requested for “passport”,
  /// “driver_license”, “identity_card”, “internal_passport”, “utility_bill”,
  /// “bank_statement”, “rental_agreement”, “passport_registration” and
  /// “temporary_registration” types. Files can be decrypted and verified using
  /// the accompanying EncryptedCredentials.
  final List<PassportFile>? translation;

  /// Base64-encoded element hash for using in PassportElementErrorUnspecified
  final String hash;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'type': type,
    'data': ?data,
    'phone_number': ?phoneNumber,
    'email': ?email,
    if (files case final files?) 'files': [for (final e in files) e.toJson()],
    'front_side': ?frontSide?.toJson(),
    'reverse_side': ?reverseSide?.toJson(),
    'selfie': ?selfie?.toJson(),
    if (translation case final translation?)
      'translation': [for (final e in translation) e.toJson()],
    'hash': hash,
  };
}

/// Describes data required for decrypting and authenticating
/// EncryptedPassportElement. See the Telegram Passport Documentation for a
/// complete description of the data decryption and authentication processes.
final class EncryptedCredentials {
  /// An EncryptedCredentials of its fields.
  const EncryptedCredentials({
    required this.data,
    required this.hash,
    required this.secret,
  });

  /// Reads an EncryptedCredentials from the JSON of the Bot API; unknown fields
  /// are ignored.
  factory EncryptedCredentials.fromJson(Map<String, Object?> json) =>
      EncryptedCredentials(
        data: json['data']! as String,
        hash: json['hash']! as String,
        secret: json['secret']! as String,
      );

  /// Base64-encoded encrypted JSON-serialized data with unique user's payload,
  /// data hashes and secrets required for EncryptedPassportElement decryption
  /// and authentication
  final String data;

  /// Base64-encoded data hash for data authentication
  final String hash;

  /// Base64-encoded secret, encrypted with the bot's public RSA key, required
  /// for data decryption
  final String secret;

  /// The JSON of the Bot API; an absent field is left out.
  Map<String, Object?> toJson() => {
    'data': data,
    'hash': hash,
    'secret': secret,
  };
}

/// This object represents an error in the Telegram Passport element which was
/// submitted that should be resolved by the user. It should be one of:
sealed class PassportElementError {
  const PassportElementError();

  /// Reads the member the JSON describes; an unknown one is [UnknownPassportElementError].
  factory PassportElementError.fromJson(Map<String, Object?> json) {
    switch (json['source']) {
      case 'data':
        return PassportElementErrorDataField.fromJson(json);
      case 'front_side':
        return PassportElementErrorFrontSide.fromJson(json);
      case 'reverse_side':
        return PassportElementErrorReverseSide.fromJson(json);
      case 'selfie':
        return PassportElementErrorSelfie.fromJson(json);
      case 'file':
        return PassportElementErrorFile.fromJson(json);
      case 'files':
        return PassportElementErrorFiles.fromJson(json);
      case 'translation_file':
        return PassportElementErrorTranslationFile.fromJson(json);
      case 'translation_files':
        return PassportElementErrorTranslationFiles.fromJson(json);
      case 'unspecified':
        return PassportElementErrorUnspecified.fromJson(json);
      default:
        return UnknownPassportElementError(json);
    }
  }

  /// The kind of PassportElementError.
  String get source;

  /// The JSON of the Bot API.
  Map<String, Object?> toJson();
}

/// A PassportElementError of a kind newer than the model, kept as Telegram sent it.
final class UnknownPassportElementError extends PassportElementError {
  /// The member [json].
  const UnknownPassportElementError(this.json);

  /// The JSON as Telegram sent it.
  final Map<String, Object?> json;

  @override
  String get source => json['source'] as String? ?? '';

  @override
  Map<String, Object?> toJson() => json;
}

/// Represents an issue in one of the data fields that was provided by the user.
/// The error is considered resolved when the field's value changes.
final class PassportElementErrorDataField implements PassportElementError {
  /// A PassportElementErrorDataField of its fields.
  const PassportElementErrorDataField({
    required this.type,
    required this.fieldName,
    required this.dataHash,
    required this.message,
  });

  /// Reads a PassportElementErrorDataField from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory PassportElementErrorDataField.fromJson(Map<String, Object?> json) =>
      PassportElementErrorDataField(
        type: json['type']! as String,
        fieldName: json['field_name']! as String,
        dataHash: json['data_hash']! as String,
        message: json['message']! as String,
      );

  /// The section of the user's Telegram Passport which has the error, one of
  /// “personal_details”, “passport”, “driver_license”, “identity_card”,
  /// “internal_passport”, “address”
  final String type;

  /// Name of the data field which has the error
  final String fieldName;

  /// Base64-encoded data hash
  final String dataHash;

  /// Error message
  final String message;

  @override
  String get source => 'data';

  @override
  Map<String, Object?> toJson() => {
    'source': 'data',
    'type': type,
    'field_name': fieldName,
    'data_hash': dataHash,
    'message': message,
  };
}

/// Represents an issue with the front side of a document. The error is
/// considered resolved when the file with the front side of the document
/// changes.
final class PassportElementErrorFrontSide implements PassportElementError {
  /// A PassportElementErrorFrontSide of its fields.
  const PassportElementErrorFrontSide({
    required this.type,
    required this.fileHash,
    required this.message,
  });

  /// Reads a PassportElementErrorFrontSide from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory PassportElementErrorFrontSide.fromJson(Map<String, Object?> json) =>
      PassportElementErrorFrontSide(
        type: json['type']! as String,
        fileHash: json['file_hash']! as String,
        message: json['message']! as String,
      );

  /// The section of the user's Telegram Passport which has the issue, one of
  /// “passport”, “driver_license”, “identity_card”, “internal_passport”
  final String type;

  /// Base64-encoded hash of the file with the front side of the document
  final String fileHash;

  /// Error message
  final String message;

  @override
  String get source => 'front_side';

  @override
  Map<String, Object?> toJson() => {
    'source': 'front_side',
    'type': type,
    'file_hash': fileHash,
    'message': message,
  };
}

/// Represents an issue with the reverse side of a document. The error is
/// considered resolved when the file with the reverse side of the document
/// changes.
final class PassportElementErrorReverseSide implements PassportElementError {
  /// A PassportElementErrorReverseSide of its fields.
  const PassportElementErrorReverseSide({
    required this.type,
    required this.fileHash,
    required this.message,
  });

  /// Reads a PassportElementErrorReverseSide from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory PassportElementErrorReverseSide.fromJson(Map<String, Object?> json) =>
      PassportElementErrorReverseSide(
        type: json['type']! as String,
        fileHash: json['file_hash']! as String,
        message: json['message']! as String,
      );

  /// The section of the user's Telegram Passport which has the issue, one of
  /// “driver_license”, “identity_card”
  final String type;

  /// Base64-encoded hash of the file with the reverse side of the document
  final String fileHash;

  /// Error message
  final String message;

  @override
  String get source => 'reverse_side';

  @override
  Map<String, Object?> toJson() => {
    'source': 'reverse_side',
    'type': type,
    'file_hash': fileHash,
    'message': message,
  };
}

/// Represents an issue with the selfie with a document. The error is considered
/// resolved when the file with the selfie changes.
final class PassportElementErrorSelfie implements PassportElementError {
  /// A PassportElementErrorSelfie of its fields.
  const PassportElementErrorSelfie({
    required this.type,
    required this.fileHash,
    required this.message,
  });

  /// Reads a PassportElementErrorSelfie from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory PassportElementErrorSelfie.fromJson(Map<String, Object?> json) =>
      PassportElementErrorSelfie(
        type: json['type']! as String,
        fileHash: json['file_hash']! as String,
        message: json['message']! as String,
      );

  /// The section of the user's Telegram Passport which has the issue, one of
  /// “passport”, “driver_license”, “identity_card”, “internal_passport”
  final String type;

  /// Base64-encoded hash of the file with the selfie
  final String fileHash;

  /// Error message
  final String message;

  @override
  String get source => 'selfie';

  @override
  Map<String, Object?> toJson() => {
    'source': 'selfie',
    'type': type,
    'file_hash': fileHash,
    'message': message,
  };
}

/// Represents an issue with a document scan. The error is considered resolved
/// when the file with the document scan changes.
final class PassportElementErrorFile implements PassportElementError {
  /// A PassportElementErrorFile of its fields.
  const PassportElementErrorFile({
    required this.type,
    required this.fileHash,
    required this.message,
  });

  /// Reads a PassportElementErrorFile from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory PassportElementErrorFile.fromJson(Map<String, Object?> json) =>
      PassportElementErrorFile(
        type: json['type']! as String,
        fileHash: json['file_hash']! as String,
        message: json['message']! as String,
      );

  /// The section of the user's Telegram Passport which has the issue, one of
  /// “utility_bill”, “bank_statement”, “rental_agreement”,
  /// “passport_registration”, “temporary_registration”
  final String type;

  /// Base64-encoded file hash
  final String fileHash;

  /// Error message
  final String message;

  @override
  String get source => 'file';

  @override
  Map<String, Object?> toJson() => {
    'source': 'file',
    'type': type,
    'file_hash': fileHash,
    'message': message,
  };
}

/// Represents an issue with a list of scans. The error is considered resolved
/// when the list of files containing the scans changes.
final class PassportElementErrorFiles implements PassportElementError {
  /// A PassportElementErrorFiles of its fields.
  const PassportElementErrorFiles({
    required this.type,
    required this.fileHashes,
    required this.message,
  });

  /// Reads a PassportElementErrorFiles from the JSON of the Bot API; unknown
  /// fields are ignored.
  factory PassportElementErrorFiles.fromJson(Map<String, Object?> json) =>
      PassportElementErrorFiles(
        type: json['type']! as String,
        fileHashes: [
          for (final e in json['file_hashes']! as List<Object?>) e! as String,
        ],
        message: json['message']! as String,
      );

  /// The section of the user's Telegram Passport which has the issue, one of
  /// “utility_bill”, “bank_statement”, “rental_agreement”,
  /// “passport_registration”, “temporary_registration”
  final String type;

  /// List of base64-encoded file hashes
  final List<String> fileHashes;

  /// Error message
  final String message;

  @override
  String get source => 'files';

  @override
  Map<String, Object?> toJson() => {
    'source': 'files',
    'type': type,
    'file_hashes': fileHashes,
    'message': message,
  };
}

/// Represents an issue with one of the files that constitute the translation of
/// a document. The error is considered resolved when the file changes.
final class PassportElementErrorTranslationFile
    implements PassportElementError {
  /// A PassportElementErrorTranslationFile of its fields.
  const PassportElementErrorTranslationFile({
    required this.type,
    required this.fileHash,
    required this.message,
  });

  /// Reads a PassportElementErrorTranslationFile from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory PassportElementErrorTranslationFile.fromJson(
    Map<String, Object?> json,
  ) => PassportElementErrorTranslationFile(
    type: json['type']! as String,
    fileHash: json['file_hash']! as String,
    message: json['message']! as String,
  );

  /// Type of element of the user's Telegram Passport which has the issue, one
  /// of “passport”, “driver_license”, “identity_card”, “internal_passport”,
  /// “utility_bill”, “bank_statement”, “rental_agreement”,
  /// “passport_registration”, “temporary_registration”
  final String type;

  /// Base64-encoded file hash
  final String fileHash;

  /// Error message
  final String message;

  @override
  String get source => 'translation_file';

  @override
  Map<String, Object?> toJson() => {
    'source': 'translation_file',
    'type': type,
    'file_hash': fileHash,
    'message': message,
  };
}

/// Represents an issue with the translated version of a document. The error is
/// considered resolved when a file with the document translation changes.
final class PassportElementErrorTranslationFiles
    implements PassportElementError {
  /// A PassportElementErrorTranslationFiles of its fields.
  const PassportElementErrorTranslationFiles({
    required this.type,
    required this.fileHashes,
    required this.message,
  });

  /// Reads a PassportElementErrorTranslationFiles from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory PassportElementErrorTranslationFiles.fromJson(
    Map<String, Object?> json,
  ) => PassportElementErrorTranslationFiles(
    type: json['type']! as String,
    fileHashes: [
      for (final e in json['file_hashes']! as List<Object?>) e! as String,
    ],
    message: json['message']! as String,
  );

  /// Type of element of the user's Telegram Passport which has the issue, one
  /// of “passport”, “driver_license”, “identity_card”, “internal_passport”,
  /// “utility_bill”, “bank_statement”, “rental_agreement”,
  /// “passport_registration”, “temporary_registration”
  final String type;

  /// List of base64-encoded file hashes
  final List<String> fileHashes;

  /// Error message
  final String message;

  @override
  String get source => 'translation_files';

  @override
  Map<String, Object?> toJson() => {
    'source': 'translation_files',
    'type': type,
    'file_hashes': fileHashes,
    'message': message,
  };
}

/// Represents an issue in an unspecified place. The error is considered
/// resolved when new data is added.
final class PassportElementErrorUnspecified implements PassportElementError {
  /// A PassportElementErrorUnspecified of its fields.
  const PassportElementErrorUnspecified({
    required this.type,
    required this.elementHash,
    required this.message,
  });

  /// Reads a PassportElementErrorUnspecified from the JSON of the Bot API;
  /// unknown fields are ignored.
  factory PassportElementErrorUnspecified.fromJson(Map<String, Object?> json) =>
      PassportElementErrorUnspecified(
        type: json['type']! as String,
        elementHash: json['element_hash']! as String,
        message: json['message']! as String,
      );

  /// Type of element of the user's Telegram Passport which has the issue
  final String type;

  /// Base64-encoded element hash
  final String elementHash;

  /// Error message
  final String message;

  @override
  String get source => 'unspecified';

  @override
  Map<String, Object?> toJson() => {
    'source': 'unspecified',
    'type': type,
    'element_hash': elementHash,
    'message': message,
  };
}
