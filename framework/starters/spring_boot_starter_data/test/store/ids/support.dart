// The entities of the id tests, with their EntityIntrospections written by
// hand as the generator writes them: ids from a sequence (two entities
// sharing one, one with an odd name), a String id the database or the
// store gives, and an id no store generates.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

const _intN = ClassType<int>(nullable: true);
const _int = ClassType<int>();
const _string = ClassType<String>();
const _stringN = ClassType<String>(nullable: true);

/// The name of the sequence [Invoice] and [Receipt] share.
const invoiceSequence = 'invoice_seq';

/// The name of the sequence of [Voucher]: a double quote, a single quote, a
/// space and a question mark, all of which the SQL must escape or ignore.
const oddSequence = 'voucher "seq\'s ?';

/// An aggregate whose id comes from [invoiceSequence].
@Table('invoices')
class Invoice {
  Invoice({this.id, this.number = ''});

  @Id()
  @Sequence(invoiceSequence)
  int? id;

  String number;
}

EntityIntrospection<Invoice> invoiceIntrospection() =>
    EntityIntrospection<Invoice>(
      'Invoice',
      const [
        EntityProperty(
          'id',
          _intN,
          annotations: [Id(), Sequence(invoiceSequence)],
          parameter: true,
          writable: true,
        ),
        EntityProperty('number', _string, parameter: true, writable: true),
      ],
      annotations: const [Table('invoices')],
      get: (e, i) => i == 0 ? e.id : e.number,
      create: (v) => Invoice(id: v[0] as int?, number: v[1]! as String),
      write: (e, i, v) => i == 0 ? e.id = v as int? : e.number = v! as String,
    );

/// Another aggregate whose id comes from [invoiceSequence].
@Table('receipts')
class Receipt {
  Receipt({this.id, this.number = ''});

  @Id()
  @Sequence(invoiceSequence)
  int? id;

  String number;
}

EntityIntrospection<Receipt> receiptIntrospection() =>
    EntityIntrospection<Receipt>(
      'Receipt',
      const [
        EntityProperty(
          'id',
          _intN,
          annotations: [Id(), Sequence(invoiceSequence)],
          parameter: true,
          writable: true,
        ),
        EntityProperty('number', _string, parameter: true, writable: true),
      ],
      annotations: const [Table('receipts')],
      get: (e, i) => i == 0 ? e.id : e.number,
      create: (v) => Receipt(id: v[0] as int?, number: v[1]! as String),
      write: (e, i, v) => i == 0 ? e.id = v as int? : e.number = v! as String,
    );

/// An aggregate whose id comes from [oddSequence].
@Table('vouchers')
class Voucher {
  Voucher({this.id, this.code = ''});

  @Id()
  @Sequence(oddSequence)
  int? id;

  String code;
}

EntityIntrospection<Voucher> voucherIntrospection() =>
    EntityIntrospection<Voucher>(
      'Voucher',
      const [
        EntityProperty(
          'id',
          _intN,
          annotations: [Id(), Sequence(oddSequence)],
          parameter: true,
          writable: true,
        ),
        EntityProperty('code', _string, parameter: true, writable: true),
      ],
      annotations: const [Table('vouchers')],
      get: (e, i) => i == 0 ? e.id : e.code,
      create: (v) => Voucher(id: v[0] as int?, code: v[1]! as String),
      write: (e, i, v) => i == 0 ? e.id = v as int? : e.code = v! as String,
    );

/// An aggregate with a String id (a `uuid` column in PostgreSQL), a
/// version and children with String ids of their own.
@Table('documents')
class Document {
  Document({
    required this.title,
    this.id,
    this.version = 0,
    List<Sheet>? sheets,
  }) : sheets = sheets ?? [];

  @Id()
  String? id;

  String title;

  @Version()
  int version;

  @MappedCollection()
  List<Sheet> sheets;
}

/// A child of [Document].
@Table('sheets')
class Sheet {
  Sheet(this.text, {this.id});

  @Id()
  String? id;

  String text;
}

EntityIntrospection<Document> documentIntrospection() =>
    EntityIntrospection<Document>(
      'Document',
      const [
        EntityProperty(
          'id',
          _stringN,
          annotations: [Id()],
          parameter: true,
          writable: true,
        ),
        EntityProperty('title', _string, parameter: true, writable: true),
        EntityProperty(
          'version',
          _int,
          annotations: [Version()],
          parameter: true,
          writable: true,
          hasDefaultValue: true,
          defaultValue: 0,
        ),
        EntityProperty(
          'sheets',
          ListType<Sheet>(ClassType<Sheet>()),
          annotations: [MappedCollection()],
          parameter: true,
          writable: true,
        ),
      ],
      annotations: const [Table('documents')],
      get: (e, i) => switch (i) {
        0 => e.id,
        1 => e.title,
        2 => e.version,
        _ => e.sheets,
      },
      create: (v) => Document(
        id: v[0] as String?,
        title: v[1]! as String,
        version: v[2]! as int,
        sheets: v[3] as List<Sheet>?,
      ),
      write: (e, i, v) => switch (i) {
        0 => e.id = v as String?,
        1 => e.title = v! as String,
        2 => e.version = v! as int,
        3 => e.sheets = v! as List<Sheet>,
        _ => null,
      },
    );

EntityIntrospection<Sheet> sheetIntrospection() => EntityIntrospection<Sheet>(
  'Sheet',
  const [
    EntityProperty(
      'id',
      _stringN,
      annotations: [Id()],
      parameter: true,
      writable: true,
    ),
    EntityProperty('text', _string, parameter: true, writable: true),
  ],
  annotations: const [Table('sheets')],
  get: (e, i) => i == 0 ? e.id : e.text,
  create: (v) => Sheet(v[1]! as String, id: v[0] as String?),
  write: (e, i, v) => i == 0 ? e.id = v as String? : e.text = v! as String,
);

/// An aggregate whose id no store generates: a `DateTime`.
@Table('stamps')
class Stamp {
  Stamp({this.id, this.label = ''});

  @Id()
  DateTime? id;

  String label;
}

EntityIntrospection<Stamp> stampIntrospection() => EntityIntrospection<Stamp>(
  'Stamp',
  const [
    EntityProperty(
      'id',
      ClassType<DateTime>(nullable: true),
      annotations: [Id()],
      parameter: true,
      writable: true,
    ),
    EntityProperty('label', _string, parameter: true, writable: true),
  ],
  annotations: const [Table('stamps')],
  get: (e, i) => i == 0 ? e.id : e.label,
  create: (v) => Stamp(id: v[0] as DateTime?, label: v[1]! as String),
  write: (e, i, v) => i == 0 ? e.id = v as DateTime? : e.label = v! as String,
);

/// The mapping of the id entities.
RelationalMappingContext idsContext() => RelationalMappingContext(
  introspections: [
    invoiceIntrospection(),
    receiptIntrospection(),
    voucherIntrospection(),
    documentIntrospection(),
    sheetIntrospection(),
    stampIntrospection(),
  ],
);

/// Whether [value] is the text of a version 4 UUID, in lower case.
bool isUuid4(String? value) =>
    value != null &&
    RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    ).hasMatch(value);
