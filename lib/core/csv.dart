/// Minimal CSV reader for the bulk-upload spreadsheet: commas or semicolons,
/// quoted fields with "" escapes and line breaks, and a header row.
List<List<String>> parseCsv(String input) {
  final text = input.startsWith('﻿') ? input.substring(1) : input;
  final firstLine = text.split('\n').first;
  final sep = ';'.allMatches(firstLine).length > ','.allMatches(firstLine).length ? ';' : ',';
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        field.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == sep) {
      row.add(field.toString());
      field.clear();
    } else if (c == '\n' || c == '\r') {
      if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(field.toString());
      field.clear();
      if (row.any((f) => f.trim().isNotEmpty)) rows.add(row);
      row = <String>[];
    } else {
      field.write(c);
    }
  }
  row.add(field.toString());
  if (row.any((f) => f.trim().isNotEmpty)) rows.add(row);
  return rows;
}

/// Rows as maps keyed by the lower-cased header ("title", "price"…).
List<Map<String, String>> csvRecords(String input) {
  final rows = parseCsv(input);
  if (rows.length < 2) return const [];
  final header = rows.first.map((h) => h.trim().toLowerCase()).toList();
  return [
    for (final r in rows.skip(1))
      {
        for (var i = 0; i < header.length; i++)
          if (header[i].isNotEmpty) header[i]: i < r.length ? r[i].trim() : '',
      },
  ];
}

/// Columns the bulk upload reads (see listingFromRow in functions/src/market.js).
const bulkUploadColumns = [
  'title',
  'category',
  'purpose',
  'price',
  'district',
  'location',
  'size',
  'unit',
  'description',
  'photos',
];
