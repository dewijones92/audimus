import 'generated/protocol.g.dart';
import 'text.dart';

const bool _everyNumberIsADouble = identical(0, 0.0);

String canonicalJson(Object? value) {
  final buffer = StringBuffer();
  _write(buffer, value, Set<Object>.identity());
  return buffer.toString();
}

String canonicalDouble(double value) {
  if (value.isNaN || value.isInfinite) {
    throw ArgumentError.value(
      value,
      'value',
      'Canonical JSON cannot hold NaN or infinity.',
    );
  }
  if (value == 0) {
    return '0';
  }
  final sign = value < 0 ? '-' : '';
  var mantissa = value.abs().toString();
  var exponent = 0;
  final marker = mantissa.indexOf('e');
  if (marker >= 0) {
    exponent = int.parse(mantissa.substring(marker + 1));
    mantissa = mantissa.substring(0, marker);
  }
  final dot = mantissa.indexOf('.');
  final whole = dot < 0 ? mantissa : mantissa.substring(0, dot);
  final fraction = dot < 0 ? '' : mantissa.substring(dot + 1);
  final joined = whole + fraction;
  var start = 0;
  while (start < joined.length - 1 && joined[start] == '0') {
    start++;
  }
  var end = joined.length;
  while (end > start + 1 && joined[end - 1] == '0') {
    end--;
  }
  final digits = joined.substring(start, end);
  final point = whole.length + exponent - start;
  final count = digits.length;
  const large = Protocol.canonicalJsonLargeExponent;
  const small = Protocol.canonicalJsonSmallExponent;
  final String text;
  if (count <= point && point <= large) {
    text = digits + '0' * (point - count);
  } else if (point > 0 && point <= large) {
    text = '${digits.substring(0, point)}.${digits.substring(point)}';
  } else if (point > small && point <= 0) {
    text = '0.${'0' * -point}$digits';
  } else {
    final shown = point - 1;
    final tail = 'e${shown >= 0 ? '+' : '-'}${shown.abs()}';
    text =
        count == 1
            ? '$digits$tail'
            : '${digits[0]}.${digits.substring(1)}$tail';
  }
  return '$sign$text';
}

void _enter(Set<Object> active, Object container) {
  if (!active.add(container)) {
    throw ArgumentError(
      'Canonical JSON cannot hold a value that contains itself.',
    );
  }
}

void _write(StringBuffer out, Object? value, Set<Object> active) {
  switch (value) {
    case null:
      out.write('null');
    case final bool flag:
      out.write(flag ? 'true' : 'false');
    case final int number:
      const limit = Protocol.canonicalJsonMaxSafeInteger;
      if (number > limit || number < -limit) {
        if (!_everyNumberIsADouble) {
          throw ArgumentError.value(
            value,
            'value',
            'Canonical JSON cannot hold an integer beyond the safe range.',
          );
        }
        out.write(canonicalDouble(number.toDouble()));
      } else {
        out.write(number);
      }
    case final double number:
      out.write(canonicalDouble(number));
    case final String text:
      _writeString(out, text);
    case final List<Object?> items:
      _enter(active, items);
      out.write('[');
      for (var index = 0; index < items.length; index++) {
        if (index > 0) {
          out.write(',');
        }
        _write(out, items[index], active);
      }
      out.write(']');
      active.remove(items);
    case final Map<Object?, Object?> entries:
      _enter(active, entries);
      final keys = <String>[];
      for (final key in entries.keys) {
        if (key is! String) {
          throw ArgumentError.value(
            key,
            'value',
            'Canonical JSON keys must be strings.',
          );
        }
        keys.add(key);
      }
      keys.sort(compareCodePoints);
      out.write('{');
      for (var index = 0; index < keys.length; index++) {
        if (index > 0) {
          out.write(',');
        }
        _writeString(out, keys[index]);
        out.write(':');
        _write(out, entries[keys[index]], active);
      }
      out.write('}');
      active.remove(entries);
    default:
      throw ArgumentError.value(value, 'value', 'Not representable as JSON.');
  }
}

void _writeString(StringBuffer out, String text) {
  out.write('"');
  for (final unit in text.codeUnits) {
    switch (unit) {
      case 0x22:
        out.write(r'\"');
      case 0x5C:
        out.write(r'\\');
      case 0x08:
        out.write(r'\b');
      case 0x0C:
        out.write(r'\f');
      case 0x0A:
        out.write(r'\n');
      case 0x0D:
        out.write(r'\r');
      case 0x09:
        out.write(r'\t');
      default:
        if (unit < 0x20) {
          out.write('\\u${unit.toRadixString(16).padLeft(4, '0')}');
        } else {
          out.writeCharCode(unit);
        }
    }
  }
  out.write('"');
}
