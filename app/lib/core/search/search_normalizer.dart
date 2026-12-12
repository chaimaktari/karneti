/// Port of backend SearchNormalizer (same test vectors): accent-free, unified
/// Arabic letters, and a consonant skeleton shared by Latin, Arabizi and Arabic.
library;

const _arToLatin = {
  'ا': 'a',
  'ب': 'b',
  'ت': 't',
  'ث': 'th',
  'ج': 'j',
  'ح': 'h',
  'خ': 'kh',
  'د': 'd',
  'ذ': 'dh',
  'ر': 'r',
  'ز': 'z',
  'س': 's',
  'ش': 'ch',
  'ص': 's',
  'ض': 'd',
  'ط': 't',
  'ظ': 'dh',
  'ع': 'a',
  'غ': 'gh',
  'ف': 'f',
  'ق': 'k',
  'ك': 'k',
  'ل': 'l',
  'م': 'm',
  'ن': 'n',
  'ه': 'h',
  'و': 'w',
  'ي': 'y',
  'ء': '',
  'ڨ': 'g',
  'پ': 'p',
  'ڤ': 'v',
};

const _accents = {
  'à': 'a',
  'á': 'a',
  'â': 'a',
  'ä': 'a',
  'ã': 'a',
  'ç': 'c',
  'è': 'e',
  'é': 'e',
  'ê': 'e',
  'ë': 'e',
  'ì': 'i',
  'í': 'i',
  'î': 'i',
  'ï': 'i',
  'ñ': 'n',
  'ò': 'o',
  'ó': 'o',
  'ô': 'o',
  'ö': 'o',
  'ù': 'u',
  'ú': 'u',
  'û': 'u',
  'ü': 'u',
  'ÿ': 'y',
};

const _arabicUnify = {
  'أ': 'ا',
  'إ': 'ا',
  'آ': 'ا',
  'ٱ': 'ا',
  'ة': 'ه',
  'ى': 'ي',
  'ؤ': 'و',
  'ئ': 'ي',
};

final _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);
final _mark = RegExp(r'[ً-ٰٟـ̀-ͯ]');

String fold(String? s) {
  if (s == null) return '';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().replaceAll(_mark, '').split('')) {
    final c = _accents[ch] ?? _arabicUnify[ch] ?? ch;
    final code = c.codeUnitAt(0);
    if (code >= 0x0660 && code <= 0x0669) {
      b.write(code - 0x0660);
    } else if (code >= 0x06F0 && code <= 0x06F9) {
      b.write(code - 0x06F0);
    } else {
      b.write(_letterOrDigit.hasMatch(c) ? c : ' ');
    }
  }
  return b.toString().trim().replaceAll(RegExp(r'\s+'), ' ');
}

String skeleton(String folded) {
  final latin = StringBuffer();
  for (final c in folded.split('')) {
    latin.write(
      _arToLatin[c] ??
          switch (c) {
            '7' => 'h',
            '3' || '2' => 'a',
            '9' => 'k',
            '5' => 'kh',
            '8' => 'gh',
            'q' => 'k',
            _ => c,
          },
    );
  }
  return latin
      .toString()
      .replaceAll('kh', 'h')
      .replaceAll('ch', 's')
      .replaceAll('sh', 's')
      .replaceAll('dh', 'd')
      .replaceAll('th', 't')
      .replaceAll('gh', 'g')
      .replaceAll(RegExp('[aeiouyw]'), '')
      .replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!)
      .replaceAllMapped(RegExp(r'(\S{2,})h\b'), (m) => m[1]!)
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String phoneDigits(String? phone) => fold(phone).replaceAll(RegExp(r'\D'), '');

/// True if [query] matches the customer name or phone (empty query matches all).
bool customerMatches(String query, String name, String? phone) {
  final q = fold(query);
  if (q.isEmpty) return true;
  final n = fold(name);
  if (n.contains(q)) return true;
  final sq = skeleton(q);
  if (sq.length >= 2 && skeleton(n).contains(sq)) return true;
  final dq = phoneDigits(query);
  return dq.length >= 3 && phoneDigits(phone).contains(dq);
}
