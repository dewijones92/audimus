import 'dart:convert';

import 'generated/models.g.dart';

const Set<int> _asciiWhitespace = {0x20, 0x09, 0x0A, 0x0B, 0x0C, 0x0D};

final RegExp _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String trimAsciiEnd(String text) {
  var end = text.length;
  while (end > 0 && _asciiWhitespace.contains(text.codeUnitAt(end - 1))) {
    end--;
  }
  return text.substring(0, end);
}

String trimAscii(String text) {
  var start = 0;
  while (start < text.length &&
      _asciiWhitespace.contains(text.codeUnitAt(start))) {
    start++;
  }
  return trimAsciiEnd(text.substring(start));
}

int codePointCount(String text) => text.runes.length;

String takeCodePoints(String text, int count) =>
    String.fromCharCodes(text.runes.take(count));

String truncateCodePoints(String text, int max) =>
    codePointCount(text) <= max ? text : takeCodePoints(text, max);

int compareCodePoints(String a, String b) {
  final left = a.runes.iterator;
  final right = b.runes.iterator;
  while (true) {
    final hasLeft = left.moveNext();
    final hasRight = right.moveNext();
    if (!hasLeft || !hasRight) {
      if (hasLeft == hasRight) {
        return 0;
      }
      return hasLeft ? 1 : -1;
    }
    if (left.current != right.current) {
      return left.current < right.current ? -1 : 1;
    }
  }
}

int utf8Length(String text) => utf8.encode(text).length;

int decodedBase64Length(String encoded) {
  var padding = 0;
  if (encoded.endsWith('==')) {
    padding = 2;
  } else if (encoded.endsWith('=')) {
    padding = 1;
  }
  return (encoded.length * 3) ~/ 4 - padding;
}

bool looksLikeEmail(String value) =>
    value.length <= SchemaLimits.reportEmailMaxLength &&
    _emailShape.hasMatch(value);

String? readString(Map<String, Object?> json, String key) =>
    switch (json[key]) {
      final String value => value,
      _ => null,
    };

int? readInt(Map<String, Object?> json, String key) => switch (json[key]) {
  final int value => value,
  _ => null,
};
