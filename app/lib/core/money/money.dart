/// Exact TND amount stored as an integer number of millimes (1 DT = 1000).
///
/// Never uses floating point. The upper bound keeps every value exact on the
/// Web too (JS integers are exact up to 2^53): 999 999 999,999 DT.
final class Money implements Comparable<Money> {
  const Money._(this.millimes);

  final int millimes;

  static const zero = Money._(0);
  static const maxMillimes = 999999999999;

  factory Money.ofMillimes(int millimes) {
    if (millimes < 0 || millimes > maxMillimes) {
      throw MoneyFormatException('out_of_range');
    }
    return Money._(millimes);
  }

  /// Parses user input: "20", "20,5", "20.500", "1 250,500", Arabic-Indic digits.
  /// Rejects negatives, more than 3 decimals, overflow and garbage.
  static Money parse(String input) {
    var s = input.trim();
    s = s.replaceAllMapped(
      RegExp('[٠-٩۰-۹]'),
      (m) => String.fromCharCode(48 + (m[0]!.codeUnitAt(0) & 0xF)),
    );
    s = s.replaceAll(RegExp(r'[\s  ]'), '');
    s = s.replaceAll('٫', ','); // Arabic decimal separator
    final m = RegExp(r'^(\d+)(?:[.,](\d{0,3}))?$').firstMatch(s);
    if (m == null) {
      final tooPrecise = RegExp(r'^\d+[.,]\d{4,}$').hasMatch(s);
      throw MoneyFormatException(tooPrecise ? 'too_many_decimals' : 'invalid');
    }
    final whole = m[1]!.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (whole.length > 9) throw MoneyFormatException('out_of_range');
    final frac = (m[2] ?? '').padRight(3, '0');
    return Money.ofMillimes(int.parse(whole) * 1000 + int.parse(frac));
  }

  static Money? tryParse(String input) {
    try {
      return parse(input);
    } on MoneyFormatException {
      return null;
    }
  }

  /// JSON wire form: "20.000" (always a string, 3 decimals).
  factory Money.fromJson(String json) {
    if (!RegExp(r'^\d{1,9}\.\d{3}$').hasMatch(json)) {
      throw MoneyFormatException('invalid');
    }
    return parse(json);
  }

  String toJson() =>
      '${millimes ~/ 1000}.${(millimes % 1000).toString().padLeft(3, '0')}';

  /// Display form "1 250,500" (narrow no-break space groups, comma decimal).
  String format() {
    final whole = (millimes ~/ 1000).toString();
    final buf = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) buf.write(' ');
      buf.write(whole[i]);
    }
    return '$buf,${(millimes % 1000).toString().padLeft(3, '0')}';
  }

  Money operator +(Money o) => Money.ofMillimes(millimes + o.millimes);
  Money operator -(Money o) => Money.ofMillimes(millimes - o.millimes);
  bool operator >(Money o) => millimes > o.millimes;
  bool operator >=(Money o) => millimes >= o.millimes;
  bool operator <(Money o) => millimes < o.millimes;
  bool operator <=(Money o) => millimes <= o.millimes;

  @override
  int compareTo(Money other) => millimes.compareTo(other.millimes);
  @override
  bool operator ==(Object other) =>
      other is Money && other.millimes == millimes;
  @override
  int get hashCode => millimes.hashCode;
  @override
  String toString() => toJson();
}

class MoneyFormatException implements Exception {
  MoneyFormatException(this.code);
  final String code;
  @override
  String toString() => 'MoneyFormatException($code)';
}
