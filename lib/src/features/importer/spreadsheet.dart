import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// One sheet of a workbook, as plain text.
class SheetData {
  const SheetData(this.name, this.rows);
  final String name;
  final List<List<String>> rows;
}

/// Reads an .xlsx or .csv file.
///
/// Only the values are read, never the styles: files from other programs often
/// carry styles that full Excel readers refuse.
List<SheetData> readSpreadsheet(String fileName, Uint8List bytes) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith(".csv")) {
    return [SheetData(fileName, parseCsv(_decode(bytes)))];
  }
  if (bytes.length < 2 || bytes[0] != 0x50 || bytes[1] != 0x4B) {
    throw lower.endsWith(".xls")
        ? "This is the old Excel format. Open it in Excel and save it as .xlsx"
        : "This is not an Excel (.xlsx) or .csv file";
  }
  return _readXlsx(bytes);
}

String _decode(List<int> bytes) {
  final text = utf8.decode(bytes, allowMalformed: true);
  return text.startsWith("\uFEFF") ? text.substring(1) : text;
}

List<SheetData> _readXlsx(Uint8List bytes) {
  final zip = ZipDecoder().decodeBytes(bytes);
  XmlDocument? part(String path) {
    final file = zip.findFile(path);
    return file == null
        ? null
        : XmlDocument.parse(_decode(file.content as List<int>));
  }

  Iterable<XmlElement> all(XmlNode? node, String name) =>
      node?.descendants
          .whereType<XmlElement>()
          .where((e) => e.name.local == name) ??
      const [];

  // Phonetic hints (rPh) repeat the text, so they are left out.
  String textOf(XmlElement e) => all(e, "t")
      .where((t) => !t.ancestors
          .whereType<XmlElement>()
          .any((a) => a.name.local == "rPh"))
      .map((t) => t.innerText)
      .join();

  final shared = all(part("xl/sharedStrings.xml"), "si").map(textOf).toList();
  final targets = {
    for (final r in all(part("xl/_rels/workbook.xml.rels"), "Relationship"))
      r.getAttribute("Id"): r.getAttribute("Target") ?? "",
  };

  final sheets = <SheetData>[];
  for (final s in all(part("xl/workbook.xml"), "sheet")) {
    if ((s.getAttribute("state") ?? "visible") != "visible") continue;
    final id = s.attributes
        .where((a) => a.name.local == "id")
        .map((a) => a.value)
        .firstOrNull;
    final target = targets[id] ?? "";
    final doc = part(
        target.startsWith("/") ? target.substring(1) : "xl/$target");
    if (doc == null) continue;

    final rows = <List<String>>[];
    for (final row in all(doc, "row")) {
      final at = int.tryParse(row.getAttribute("r") ?? "") ?? rows.length + 1;
      if (at > 50000) break;
      while (rows.length < at - 1) {
        rows.add([]);
      }
      final cells = <String>[];
      for (final c in row.childElements.where((e) => e.name.local == "c")) {
        final col = _column(c.getAttribute("r")) ?? cells.length;
        if (col > 200) break;
        while (cells.length < col) {
          cells.add("");
        }
        final raw = c.childElements
                .where((e) => e.name.local == "v")
                .firstOrNull
                ?.innerText ??
            "";
        cells.add(switch (c.getAttribute("t")) {
          "s" => shared.elementAtOrNull(int.tryParse(raw) ?? -1) ?? "",
          "inlineStr" => textOf(c),
          "e" => "",
          "str" || "b" => raw,
          _ => _number(raw),
        }
            .trim());
      }
      rows.add(cells);
    }
    sheets.add(SheetData(s.getAttribute("name") ?? "Sheet", rows));
  }
  if (sheets.isEmpty) throw "This workbook has no sheets that can be read";
  return sheets;
}

/// "C12" is column 2.
int? _column(String? ref) {
  if (ref == null) return null;
  var n = 0;
  for (final u in ref.toUpperCase().codeUnits) {
    if (u < 65 || u > 90) break;
    n = n * 26 + u - 64;
  }
  return n == 0 ? null : n - 1;
}

/// Excel keeps a phone number as 8.030000001E9 or 8030000001.
String _number(String raw) {
  final n = num.tryParse(raw);
  if (n == null) return raw;
  if (n == n.roundToDouble() && n.abs() < 1e15) return n.toInt().toString();
  return n.toString();
}

List<List<String>> parseCsv(String text) {
  final firstLine = text.split("\n").first;
  final sep = [",", ";", "\t"]
      .reduce((a, b) => b.allMatches(firstLine).length > a.allMatches(firstLine).length ? b : a);
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  void endCell() {
    row.add(cell.toString().trim());
    cell.clear();
  }

  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (quoted) {
      if (ch != '"') {
        cell.write(ch);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (ch == '"') {
      quoted = true;
    } else if (ch == sep) {
      endCell();
    } else if (ch == "\n") {
      endCell();
      rows.add(row);
      row = [];
    } else if (ch != "\r") {
      cell.write(ch);
    }
  }
  endCell();
  if (row.any((c) => c.isNotEmpty)) rows.add(row);
  return rows;
}
