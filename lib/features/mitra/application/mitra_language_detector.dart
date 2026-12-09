import '../domain/mitra_models.dart';

/// Offline, zero-cost multilingual language detector supporting Gujarati, Hindi,
/// English, Gujlish (Gujarati+English), Hinglish (Hindi+English), and Gujarati+Hindi.
class MitraLanguageDetector {
  MitraLanguageDetector._();

  static final RegExp _gujaratiScript = RegExp(r'[\u0A80-\u0AFF]');
  static final RegExp _devanagariScript = RegExp(r'[\u0900-\u097F]');
  static final RegExp _latinScript = RegExp(r'[A-Za-z]');

  static const Set<String> _gujlishMarkers = {
    'che',
    'chhe',
    'karvu',
    'karvanu',
    'karse',
    'karshe',
    'aaje',
    'kaale',
    'aapnu',
    'aapdu',
    'tame',
    'hu',
    'shu',
    'thai',
    'gayu',
    'haji',
    'banav',
    'banavsu',
    'mokl',
    'pachi',
    'nathi',
    'hoy',
    'pan',
    'ane',
    'mate',
  };

  static const Set<String> _hinglishMarkers = {
    'hai',
    'hain',
    'karna',
    'karenge',
    'karega',
    'karo',
    'kal',
    'tak',
    'aaj',
    'abhi',
    'dena',
    'lena',
    'dekhna',
    'bhejna',
    'chahiye',
    'hoga',
    'gaya',
    'kya',
    'kyu',
    'kaise',
    'kab',
    'nahi',
    'bhi',
    'aur',
    'mein',
    'hum',
    'aap',
    'bana',
    'theek',
  };

  static DetectedLanguage detect(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return DetectedLanguage.en;

    final hasGu = _gujaratiScript.hasMatch(trimmed);
    final hasHi = _devanagariScript.hasMatch(trimmed);
    final hasEn = _latinScript.hasMatch(trimmed);

    if (hasGu && hasHi) return DetectedLanguage.guHi;
    if (hasGu && hasEn) return DetectedLanguage.gujlish;
    if (hasHi && hasEn) return DetectedLanguage.hinglish;
    if (hasGu) return DetectedLanguage.gu;
    if (hasHi) return DetectedLanguage.hi;

    // Latin script only: check for Romanized Gujlish or Hinglish markers
    final tokens = trimmed
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toSet();

    final guHits = tokens.intersection(_gujlishMarkers).length;
    final hiHits = tokens.intersection(_hinglishMarkers).length;

    if (guHits > 0 && guHits >= hiHits) {
      return DetectedLanguage.gujlish;
    }
    if (hiHits > 0) {
      return DetectedLanguage.hinglish;
    }

    return DetectedLanguage.en;
  }
}
