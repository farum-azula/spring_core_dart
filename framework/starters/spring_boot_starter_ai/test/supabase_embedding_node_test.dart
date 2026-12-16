// The session of the Supabase Edge Runtime, compiled to JavaScript and run
// on node: with a stand-in `Supabase.ai` on `globalThis` (the Edge
// Runtime's API: `new Supabase.ai.Session(model)`, `session.run(text,
// {mean_pool, normalize})`), and without one.
//
//   dart test -p node test/supabase_embedding_node_test.dart
@TestOn('node')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/src/supabase_embedding/supabase_embedding_configuration.dart';
import 'package:test/test.dart';

void _eval(String code) =>
    globalContext.callMethod<JSAny?>('eval'.toJS, code.toJS);

/// A `Supabase.ai` that records each session made and each run, and
/// answers a vector of 384 numbers that starts with the text's length.
String _standIn(String vector) =>
    '''
globalThis.sessions = [];
globalThis.runs = [];
globalThis.Supabase = {
  ai: {
    Session: class {
      constructor(model) {
        globalThis.sessions.push(model);
      }
      async run(text, options) {
        globalThis.runs.push([text, options.mean_pool, options.normalize]);
        const values = Array.from({length: 384}, (_, i) => i / 1000);
        values[0] = text.length;
        return $vector;
      }
    },
  },
};
''';

List<Object?> _recorded(String name) =>
    globalContext.getProperty<JSArray>(name.toJS).dartify()! as List<Object?>;

void main() {
  tearDown(
    () => _eval(
      'delete globalThis.Supabase; delete globalThis.sessions; '
      'delete globalThis.runs;',
    ),
  );

  test('with Supabase.ai: one session of gte-small for the model, a run per '
      'text with mean_pool and normalize, the vectors in order', () async {
    _eval(_standIn('values'));
    final model = SupabaseEmbeddingModel();
    final vectors = await model.embedAll(['Dune', 'Solaris']);
    final last = await model.embed('Ubik');

    expect(_recorded('sessions'), ['gte-small']);
    expect(_recorded('runs'), [
      ['Dune', true, true],
      ['Solaris', true, true],
      ['Ubik', true, true],
    ]);
    expect([for (final vector in vectors) vector.length], [384, 384]);
    expect(
      [
        for (final vector in [...vectors, last]) vector.first,
      ],
      [4, 7, 4],
    );
    expect(await model.dimensions(), 384);
    expect(_recorded('runs'), hasLength(3));
  });

  test('mean_pool and normalize of the options reach the session; a '
      'Float32Array answer is read too', () async {
    _eval(_standIn('Float32Array.from(values)'));
    final model = SupabaseEmbeddingModel(
      defaultOptions: const SupabaseEmbeddingOptions(
        model: 'gte-small',
        meanPool: false,
        normalize: false,
      ),
    );
    final vector = await model.embed('Dune');
    expect(_recorded('runs'), [
      ['Dune', false, false],
    ]);
    expect(vector, hasLength(384));
    expect(vector.first, 4);
  });

  test('without Supabase.ai the model cannot be made: the error names '
      'spring.ai.model.embedding, supabase functions serve and the other '
      'providers', () {
    final missing = throwsA(
      isA<StateError>().having(
        (e) => e.message,
        'message',
        allOf(
          contains('Supabase.ai'),
          contains('spring.ai.model.embedding'),
          contains('supabase functions serve'),
          contains('openai'),
          contains('ollama'),
          contains('mistral'),
          contains('google-genai'),
        ),
      ),
    );
    expect(SupabaseEmbeddingModel.new, missing);
    expect(
      () => SupabaseEmbeddingConfiguration().supabaseEmbeddingModel(
        SupabaseEmbeddingProperties(),
        null,
        null,
        null,
      ),
      missing,
    );

    _eval('globalThis.Supabase = {};');
    expect(SupabaseEmbeddingModel.new, missing);
  });
}
