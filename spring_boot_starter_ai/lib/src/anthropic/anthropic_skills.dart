/// Whose an Agent Skill is: Anthropic's own, or one the workspace uploaded.
///
/// Spring AI (Java): `AnthropicSkillType`.
enum AnthropicSkillType {
  /// One of Anthropic's prebuilt skills.
  anthropic('anthropic'),

  /// A skill uploaded to the workspace.
  custom('custom');

  AnthropicSkillType(this.value);

  /// The `type` the API reads.
  final String value;
}

/// Anthropic's prebuilt Agent Skills, which make documents in the code
/// execution container.
///
/// Spring AI (Java): `AnthropicSkill`.
enum AnthropicSkill {
  /// Excel spreadsheets.
  xlsx('xlsx', 'Excel spreadsheet generation'),

  /// PowerPoint presentations.
  pptx('pptx', 'PowerPoint presentation creation'),

  /// Word documents.
  docx('docx', 'Word document generation'),

  /// PDF documents.
  pdf('pdf', 'PDF document creation');

  AnthropicSkill(this.skillId, this.description);

  /// The skill's id.
  final String skillId;

  /// What the skill does.
  final String description;

  /// The prebuilt skill of [skillId] (in any case), or `null` for none.
  ///
  /// Spring AI (Java): `AnthropicSkill.fromId`.
  static AnthropicSkill? fromId(String? skillId) {
    final id = skillId?.toLowerCase();
    for (final skill in values) {
      if (skill.skillId == id) {
        return skill;
      }
    }
    return null;
  }

  /// This skill at [version] (`latest` unless given).
  ///
  /// Spring AI (Java): `AnthropicSkill.toSkill`.
  AnthropicSkillRecord toSkill([String version = 'latest']) =>
      AnthropicSkillRecord(AnthropicSkillType.anthropic, skillId, version);
}

/// One skill of a container: its [type], its [skillId] and its [version].
///
/// Spring AI (Java): `AnthropicSkillRecord`.
final class AnthropicSkillRecord {
  /// The skill [skillId] of [type] at [version] (`latest` unless given).
  AnthropicSkillRecord(this.type, this.skillId, [this.version = 'latest']) {
    if (skillId.trim().isEmpty) {
      throw ArgumentError.value(skillId, 'skillId', 'cannot be empty');
    }
    if (version.trim().isEmpty) {
      throw ArgumentError.value(version, 'version', 'cannot be empty');
    }
  }

  /// The prebuilt skill of [idOrName] when there is one, else the custom
  /// skill of that id, at [version].
  ///
  /// Spring AI (Java): `AnthropicSkillContainer.Builder.skill(String,
  /// String)`.
  factory AnthropicSkillRecord.of(
    String idOrName, [
    String version = 'latest',
  ]) =>
      AnthropicSkill.fromId(idOrName)?.toSkill(version) ??
      AnthropicSkillRecord(AnthropicSkillType.custom, idOrName, version);

  /// Whose the skill is.
  final AnthropicSkillType type;

  /// The skill's id: a prebuilt skill's (`xlsx`), or an uploaded one's.
  final String skillId;

  /// The version, `latest` or a pinned one.
  final String version;

  /// The skill as the API reads it.
  ///
  /// Spring AI (Java): `AnthropicSkillRecord.toJsonMap`.
  Map<String, Object?> toJson() => {
    'type': type.value,
    'skill_id': skillId,
    'version': version,
  };

  @override
  bool operator ==(Object other) =>
      other is AnthropicSkillRecord &&
      other.type == type &&
      other.skillId == skillId &&
      other.version == version;

  @override
  int get hashCode => Object.hash(type, skillId, version);

  @override
  String toString() => 'AnthropicSkillRecord(${type.value}, $skillId@$version)';
}

/// The Agent Skills a request loads into its code execution container (8
/// at most): sent as the body's `container`, with the code execution tool
/// (unless one of the application's tools has `code_execution` in its
/// name). The Claude API needs
/// no `anthropic-beta` for them since Agent Skills, the Files API and the
/// code execution left the beta (August 2026); Spring AI 2.1 still sends
/// `skills-2025-10-02`, `code-execution-2025-08-25` and
/// `files-api-2025-04-14`. A host that still asks for them (a cloud
/// platform whose Skills are in beta) gets them from the options'
/// `httpHeaders` (`spring.ai.anthropic.chat.http-headers`).
///
/// ```dart
/// final options = AnthropicChatOptions(
///   skillContainer: AnthropicSkillContainer.of(['xlsx', 'my-report-skill']),
/// );
/// ```
///
/// Spring AI (Java): `AnthropicSkillContainer`.
final class AnthropicSkillContainer {
  /// The container of [skills], one to 8.
  AnthropicSkillContainer(List<AnthropicSkillRecord> skills)
    : skills = List.unmodifiable(skills) {
    if (skills.isEmpty) {
      throw ArgumentError.value(skills, 'skills', 'cannot be empty');
    }
    if (skills.length > maxSkills) {
      throw ArgumentError.value(
        skills,
        'skills',
        'Maximum of $maxSkills skills per request. '
            'Provided: ${skills.length}',
      );
    }
  }

  /// The container of the skills of [idsOrNames]: a prebuilt one's id
  /// names it, any other names a custom skill, each at `latest`.
  ///
  /// Spring AI (Java): `AnthropicSkillContainer.Builder.skills`.
  factory AnthropicSkillContainer.of(List<String> idsOrNames) =>
      AnthropicSkillContainer([
        for (final idOrName in idsOrNames) AnthropicSkillRecord.of(idOrName),
      ]);

  /// The most skills of one request.
  static const maxSkills = 8;

  /// The skills.
  final List<AnthropicSkillRecord> skills;

  /// The skills as the API reads them.
  ///
  /// Spring AI (Java): `AnthropicSkillContainer.toSkillsList`.
  List<Map<String, Object?>> toSkillsList() => [
    for (final skill in skills) skill.toJson(),
  ];

  @override
  String toString() => 'AnthropicSkillContainer($skills)';
}
