import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_error.dart';
import '../../auth/auth_controller.dart';
import '../../auth/data/auth_repository.dart';

enum ReviewState { toReview, confirmed, removed }

/// A product/quantity/unit found in a note. Never a price; anything not said stays null.
class DetectedItem {
  const DetectedItem({
    required this.source,
    this.productId,
    this.nameFr,
    this.nameAr,
    this.quantity,
    this.unit,
    this.needsReview = true,
    this.state = ReviewState.toReview,
  });

  /// Exact words of the note this item comes from.
  final String source;
  final String? productId;
  final String? nameFr;
  final String? nameAr;

  /// Exact decimal as text ("2", "0.5"); not a double.
  final String? quantity;
  final String? unit;
  final bool needsReview;
  final ReviewState state;

  factory DetectedItem.fromJson(Map<String, dynamic> j) => DetectedItem(
    source: j['source'] as String,
    productId: j['productId'] as String?,
    nameFr: j['nameFr'] as String?,
    nameAr: j['nameAr'] as String?,
    quantity: j['quantity']?.toString(),
    unit: j['unit'] as String?,
    needsReview: j['needsReview'] as bool? ?? true,
  );

  Map<String, dynamic> toJson() => {
    'source': source,
    'productId': productId,
    'quantity': quantity,
    'unit': unit,
    'state': switch (state) {
      ReviewState.toReview => 'TO_REVIEW',
      ReviewState.confirmed => 'CONFIRMED',
      ReviewState.removed => 'REMOVED',
    },
  };

  DetectedItem copyWith({
    String? quantity,
    String? unit,
    bool clearUnit = false,
    ReviewState? state,
  }) => DetectedItem(
    source: source,
    productId: productId,
    nameFr: nameFr,
    nameAr: nameAr,
    quantity: quantity ?? this.quantity,
    unit: clearUnit ? null : unit ?? this.unit,
    needsReview: needsReview,
    state: state ?? this.state,
  );
}

/// "1,5" or "2" → "1.5" / "2"; null when not a positive decimal with at most 3 places.
String? parseQuantity(String input) {
  final s = input.trim().replaceAll(',', '.');
  final m = RegExp(r'^(\d{1,6})(?:\.(\d{1,3}))?$').firstMatch(s);
  if (m == null) return null;
  final whole = int.parse(m.group(1)!);
  final frac = (m.group(2) ?? '').replaceFirst(RegExp(r'0+$'), '');
  if (whole == 0 && frac.isEmpty) return null;
  return frac.isEmpty ? '$whole' : '$whole.$frac';
}

abstract class ExtractionRepository {
  Future<List<DetectedItem>> extract(String text);
}

class HttpExtractionRepository implements ExtractionRepository {
  HttpExtractionRepository(this.dio);
  final Dio dio;

  @override
  Future<List<DetectedItem>> extract(String text) async {
    try {
      final r = await dio.post('/lexicon/extract', data: {'text': text});
      return [
        for (final i in (r.data as Map<String, dynamic>)['items'] as List)
          DetectedItem.fromJson(i as Map<String, dynamic>),
      ];
    } catch (e) {
      throw ApiError.from(e);
    }
  }
}

final extractionRepositoryProvider = Provider<ExtractionRepository>(
  (ref) => HttpExtractionRepository(
    (ref.read(authRepositoryProvider) as HttpAuthRepository).dio,
  ),
);
