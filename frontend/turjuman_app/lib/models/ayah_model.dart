/// Ayah Model
/// ===========
/// Data model representing a Quran Ayah received from the backend.

import 'package:equatable/equatable.dart';

/// Represents a single Ayah (verse) from the Quran with all associated data.
class AyahModel extends Equatable {
  /// The Surah (chapter) number (1-114)
  final int surahNumber;

  /// The Surah name in Arabic
  final String surahName;

  /// The Surah name in English
  final String surahNameEn;

  /// The Ayah number within the Surah
  final int ayahNumber;

  /// The Arabic text of the Ayah
  final String arabicText;

  /// The translation of the Ayah (typically English)
  final String translation;

  /// The Tafsir (exegesis/interpretation) of the Ayah
  final String tafsir;

  /// Confidence score of the match (0-100)
  final double? confidence;

  /// The matched text from transcription (for debugging)
  final String? matchedText;

  const AyahModel({
    required this.surahNumber,
    required this.surahName,
    required this.surahNameEn,
    required this.ayahNumber,
    required this.arabicText,
    required this.translation,
    required this.tafsir,
    this.confidence,
    this.matchedText,
  });

  /// Create an AyahModel from JSON data received from the backend.
  factory AyahModel.fromJson(Map<String, dynamic> json) {
    return AyahModel(
      surahNumber: json['surah_number'] as int,
      surahName: json['surah_name'] as String,
      surahNameEn: json['surah_name_en'] as String,
      ayahNumber: json['ayah_number'] as int,
      arabicText: json['arabic_text'] as String,
      translation: json['translation'] as String,
      tafsir: json['tafsir'] as String,
      confidence: json['confidence'] != null
          ? (json['confidence'] as num).toDouble()
          : null,
      matchedText: json['matched_text'] as String?,
    );
  }

  /// Convert the model to JSON (for potential local caching)
  Map<String, dynamic> toJson() {
    return {
      'surah_number': surahNumber,
      'surah_name': surahName,
      'surah_name_en': surahNameEn,
      'ayah_number': ayahNumber,
      'arabic_text': arabicText,
      'translation': translation,
      'tafsir': tafsir,
      'confidence': confidence,
      'matched_text': matchedText,
    };
  }

  /// Get a display string for the Ayah reference
  String get reference => '$surahNameEn $surahNumber:$ayahNumber';

  /// Get a display string in Arabic format
  String get referenceArabic => '$surahName - آية $ayahNumber';

  @override
  List<Object?> get props => [
        surahNumber,
        surahName,
        surahNameEn,
        ayahNumber,
        arabicText,
        translation,
        tafsir,
        confidence,
        matchedText,
      ];

  @override
  String toString() {
    return 'AyahModel(surah: $surahNumber, ayah: $ayahNumber, confidence: $confidence)';
  }

  /// Create an empty placeholder Ayah
  static AyahModel get empty => const AyahModel(
        surahNumber: 0,
        surahName: '',
        surahNameEn: '',
        ayahNumber: 0,
        arabicText: '',
        translation: '',
        tafsir: '',
      );

  /// Check if this is an empty/placeholder Ayah
  bool get isEmpty => surahNumber == 0 && ayahNumber == 0;
}
