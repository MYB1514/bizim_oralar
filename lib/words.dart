import 'package:excel/excel.dart';
import 'package:flutter/services.dart' show rootBundle;

class WordItem {
  final String word;
  final String description;
  final int? _excelLength;

  const WordItem({
    required this.word,
    required this.description,
    int? letterCount,
  }) : _excelLength = letterCount;

  /// Boşluksuz harf sayısı (mevcut `wordPlan` ve `w.length` çağrılarıyla uyumlu)
  int get length => _excelLength ?? word.length;

  @override
  String toString() => "WordItem(word: '$word', description: '$description')";
}

/// Uygulama açılışında doldurulur.
List<WordItem> allWords = [];

class WordLoader {
  static bool _loaded = false;

  static Future<void> loadFromAsset(
    String assetPath, {
    String sheetName = 'Kelimeler',
  }) async {
    if (_loaded && allWords.isNotEmpty) return;

    final byteData = await rootBundle.load(assetPath);
    final bytes = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );

    final excel = Excel.decodeBytes(bytes);
    final sheet = excel.tables[sheetName] ??
        (excel.tables.isNotEmpty ? excel.tables.values.first : null);

    if (sheet == null || sheet.rows.isEmpty) {
      allWords = [];
      return;
    }

    final List<WordItem> parsed = [];

    // 0. satır başlık: Kelime | Anlam | Harf Sayısı
    for (int i = 1; i < sheet.rows.length; i++) {
      final row = sheet.rows[i];
      if (row.isEmpty) continue;

      final rawWord = _readText(row[0]?.value);
      if (rawWord.isEmpty) continue;

      // Ayrı yazılan (boşluk içeren) kelimeleri oyuna dahil etme
      if (rawWord.contains(' ')) continue;

      final description =
          row.length > 1 ? _readText(row[1]?.value) : '';

      final excelLength =
          row.length > 2 ? _readInt(row[2]?.value) : null;

      parsed.add(
        WordItem(
          word: rawWord,
          description: description,
          letterCount: excelLength,
        ),
      );
    }

    allWords = parsed;
    _loaded = true;
  }

  static String _readText(CellValue? cell) {
    return switch (cell) {
      TextCellValue(:final value) => (value.text ?? '').trim(),
      null => '',
      _ => cell.toString().trim(),
    };
  }

  static int? _readInt(CellValue? cell) {
    return switch (cell) {
      IntCellValue(:final value) => value,
      DoubleCellValue(:final value) => value.toInt(),
      null => null,
      _ => int.tryParse(cell.toString().trim()),
    };
  }
}