// The tool that writes the Bot API model: it reads Telegram's page into
// a snapshot, and the model on disk is what it writes from the newest
// snapshot (a hand edit or a stale model fails here).
import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

import '../tool/src/telegram_bot_api_page.dart';
import '../tool/src/telegram_bot_api_writer.dart';
import '../tool/telegram_bot_api.dart' show newestSnapshot;

late final Directory _package;

void main() {
  setUpAll(() async {
    final library = await Isolate.resolvePackageUri(
      Uri.parse('package:spring_boot_starter_telegram/'),
    );
    _package = Directory.fromUri(library!.resolve('../'));
  });

  test('the model on disk is the one the newest snapshot writes', () {
    final schema = newestSnapshot(
      Directory('${_package.path}tool/telegram_bot_api'),
    );
    final written = writeBotApiModel(schema);
    final folder = Directory(
      '${_package.path}lib/spring_gen/telegram_bot_api',
    );
    final onDisk = {
      for (final file in folder.listSync().whereType<File>())
        file.uri.pathSegments.last: file.readAsStringSync(),
    };
    expect(onDisk.keys.toSet(), written.keys.toSet());
    for (final MapEntry(:key, :value) in written.entries) {
      expect(
        onDisk[key],
        value,
        reason: '$key: run dart run tool/telegram_bot_api.dart generate',
      );
    }
  });

  group('the page', () {
    final schema = parseBotApiPage(_page);

    test('its release', () {
      expect(schema.version, '10.5');
      expect(schema.date, 'November 22, 2026');
    });

    test('objects, with their fields; a union, with its members', () {
      final chat = schema.types.firstWhere((t) => t.name == 'Chat');
      expect(chat.section, 'available-types');
      expect([for (final f in chat.fields) f.name], ['id', 'title']);
      expect(chat.fields[0].type, 'Integer');
      expect(chat.fields[0].required, isTrue);
      expect(chat.fields[1].required, isFalse);
      final member = schema.types.firstWhere((t) => t.name == 'ChatMember');
      expect(member.oneOf, ['ChatMemberOwner', 'ChatMemberLeft']);
      expect(schema.types.any((t) => t.name == 'Formatting'), isFalse);
    });

    test('methods, with their parameters and what they return', () {
      final send = schema.methods.firstWhere((m) => m.name == 'sendMessage');
      expect(send.section, 'available-methods');
      expect(send.returns, 'Message');
      expect(send.parameters[0].type, 'Integer or String');
      expect(send.parameters[0].required, isTrue);
      expect(send.parameters[1].type, 'Array of Array of Chat');
      expect(
        schema.methods.firstWhere((m) => m.name == 'getUpdates').returns,
        'Array of Update',
      );
      expect(
        schema.methods.firstWhere((m) => m.name == 'editMessageText').returns,
        'Message or True',
      );
      expect(
        schema.methods.firstWhere((m) => m.name == 'close').returns,
        'True',
      );
    });

    test('a list of choices is written with or', () {
      final group = schema.methods.firstWhere(
        (m) => m.name == 'sendMediaGroup',
      );
      expect(group.returns, 'Array of Message');
      expect(
        group.parameters.single.type,
        'Array of ChatMemberOwner or ChatMemberLeft',
      );
    });
  });
}

// A page shaped as Telegram's, cut down to what the parser reads.
const _page = '''
<html><body><div id="dev_page_content">
<h3><a class="anchor" name="recent-changes"></a>Recent changes</h3>
<h4><a class="anchor" name="november-22-2026"></a>November 22, 2026</h4>
<p><strong>Bot API 10.5</strong></p>
<h3><a class="anchor" name="available-types"></a>Available types</h3>
<h4><a class="anchor" name="chat"></a>Chat</h4>
<p>This object represents a chat.</p>
<table class="table"><thead><tr><th>Field</th><th>Type</th><th>Description</th></tr></thead>
<tbody>
<tr><td>id</td><td>Integer</td><td>Unique identifier</td></tr>
<tr><td>title</td><td>String</td><td><em>Optional</em>. Title</td></tr>
</tbody></table>
<h4><a class="anchor" name="message"></a>Message</h4>
<p>A message.</p>
<table class="table"><thead><tr><th>Field</th><th>Type</th><th>Description</th></tr></thead>
<tbody><tr><td>message_id</td><td>Integer</td><td>Its id</td></tr></tbody></table>
<h4><a class="anchor" name="update"></a>Update</h4>
<p>An update.</p>
<table class="table"><thead><tr><th>Field</th><th>Type</th><th>Description</th></tr></thead>
<tbody><tr><td>update_id</td><td>Integer</td><td>Its id</td></tr></tbody></table>
<h4><a class="anchor" name="chatmember"></a>ChatMember</h4>
<p>One member of a chat, one of:</p>
<ul><li><a href="#chatmemberowner">ChatMemberOwner</a></li><li><a href="#chatmemberleft">ChatMemberLeft</a></li></ul>
<h4><a class="anchor" name="chatmemberowner"></a>ChatMemberOwner</h4>
<p>The owner.</p>
<table class="table"><thead><tr><th>Field</th><th>Type</th><th>Description</th></tr></thead>
<tbody><tr><td>status</td><td>String</td><td>The status, always “creator”</td></tr></tbody></table>
<h4><a class="anchor" name="chatmemberleft"></a>ChatMemberLeft</h4>
<p>Left.</p>
<table class="table"><thead><tr><th>Field</th><th>Type</th><th>Description</th></tr></thead>
<tbody><tr><td>status</td><td>String</td><td>The status, always “left”</td></tr></tbody></table>
<h4><a class="anchor" name="formatting-options"></a>Formatting options</h4>
<p>Prose, not an object.</p>
<h3><a class="anchor" name="available-methods"></a>Available methods</h3>
<h4><a class="anchor" name="getupdates"></a>getUpdates</h4>
<p>Receives updates. Returns an Array of <a href="#update">Update</a> objects.</p>
<h4><a class="anchor" name="sendmessage"></a>sendMessage</h4>
<p>Sends a message. On success, the sent <a href="#message">Message</a> is returned.</p>
<table class="table"><thead><tr><th>Parameter</th><th>Type</th><th>Required</th><th>Description</th></tr></thead>
<tbody>
<tr><td>chat_id</td><td>Integer or String</td><td>Yes</td><td>The chat</td></tr>
<tr><td>rows</td><td>Array of Array of <a href="#chat">Chat</a></td><td>Optional</td><td>Rows</td></tr>
</tbody></table>
<h4><a class="anchor" name="sendmediagroup"></a>sendMediaGroup</h4>
<p>Sends an album. On success, an array of <a href="#message">Message</a> objects is returned.</p>
<table class="table"><thead><tr><th>Parameter</th><th>Type</th><th>Required</th><th>Description</th></tr></thead>
<tbody><tr><td>media</td><td>Array of <a href="#chatmemberowner">ChatMemberOwner</a> and <a href="#chatmemberleft">ChatMemberLeft</a></td><td>Yes</td><td>Media</td></tr></tbody></table>
<h4><a class="anchor" name="close"></a>close</h4>
<p>Closes the bot. Returns <em>True</em> on success.</p>
<h3><a class="anchor" name="updating-messages"></a>Updating messages</h3>
<h4><a class="anchor" name="editmessagetext"></a>editMessageText</h4>
<p>Edits a text. On success, if the edited message is not an inline message, the edited <a href="#message">Message</a> is returned, otherwise <em>True</em> is returned.</p>
</div></body></html>
''';
