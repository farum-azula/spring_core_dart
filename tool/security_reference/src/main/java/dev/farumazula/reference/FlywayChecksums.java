package dev.farumazula.reference;

import java.nio.file.Path;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.Map;

import org.flywaydb.core.internal.resolver.ChecksumCalculator;
import org.flywaydb.core.internal.resource.StringResource;
import tools.jackson.databind.ObjectMapper;

/**
 * The checksums Flyway (the version Spring Boot manages) gives migration
 * files, for framework/starters/data/spring_boot_starter_data/test/schema/flyway_checksums_test.dart:
 *
 * <pre>
 * write &lt;file&gt;           a JSON list of {"name", "content", "checksum"}
 * </pre>
 *
 * The contents cover line endings (LF, CRLF, CR, mixed, at the end or
 * not), empty lines, a byte order mark (at the start and elsewhere),
 * non-ASCII text, an empty file and checksums above 2^31 (Flyway stores
 * a signed number).
 */
public final class FlywayChecksums {

  public static void main(String[] args) throws Exception {
    if (args.length != 2 || !args[0].equals("write")) {
      throw new IllegalArgumentException("Usage: write <file>");
    }
    var contents = new LinkedHashMap<String, String>();
    contents.put("empty", "");
    contents.put("crc check value", "123456789");
    contents.put("one statement", "CREATE TABLE book (id INTEGER PRIMARY KEY, title TEXT NOT NULL);");
    contents.put("lf", "CREATE TABLE book (id INTEGER);\nCREATE INDEX book_id ON book (id);\n");
    contents.put("crlf", "CREATE TABLE book (id INTEGER);\r\nCREATE INDEX book_id ON book (id);\r\n");
    contents.put("cr", "CREATE TABLE book (id INTEGER);\rCREATE INDEX book_id ON book (id);\r");
    contents.put("no final line ending", "a\nb");
    contents.put("joined lines", "ab");
    contents.put("mixed line endings", "a\r\nb\nc\rd\n");
    contents.put("empty lines", "\n\na\n\n\nb\n\n");
    contents.put("trailing whitespace", "a  \n\tb\t\n  \n");
    contents.put("bom at the start", "﻿CREATE TABLE book (id INTEGER);\n");
    contents.put("bom elsewhere", "a\n﻿b\n");
    contents.put("non-ascii", "INSERT INTO book (title) VALUES ('Ünïcödé — 書 ✓');\n");
    contents.put("placeholders", "CREATE TABLE ${prefix}_item (kind TEXT DEFAULT '${kind}');\n");
    contents.put("a migration",
        "-- The books.\r\n"
            + "CREATE TABLE book (\r\n"
            + "  id BIGINT PRIMARY KEY,\r\n"
            + "  title VARCHAR(200) NOT NULL,\r\n"
            + "  year INTEGER\r\n"
            + ");\r\n"
            + "\r\n"
            + "INSERT INTO book (id, title, year) VALUES (1, 'Dune', 1965);\r\n");
    var out = new ArrayList<Map<String, Object>>();
    for (var entry : contents.entrySet()) {
      var vector = new LinkedHashMap<String, Object>();
      vector.put("name", entry.getKey());
      vector.put("content", entry.getValue());
      vector.put("checksum", ChecksumCalculator.calculate(new StringResource(entry.getValue())));
      out.add(vector);
    }
    new ObjectMapper().writerWithDefaultPrettyPrinter().writeValue(Path.of(args[1]).toFile(), out);
  }
}
