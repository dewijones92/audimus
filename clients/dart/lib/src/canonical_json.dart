import 'text.dart';

String canonicalJson(Object? value) {
  final buffer = StringBuffer();
  _write(buffer, value);
  return buffer.toString();
}

void _write(StringBuffer out, Object? value) {
  switch (value) {
    case null:
      out.write('null');
    case final bool flag:
      out.write(flag ? 'true' : 'false');
    case final int number:
      out.write(number);
    case final String text:
      _writeString(out, text);
    case final List<Object?> items:
      out.write('[');
      for (var index = 0; index < items.length; index++) {
        if (index > 0) {
          out.write(',');
        }
        _write(out, items[index]);
      }
      out.write(']');
    case final Map<String, Object?> entries:
      final keys = entries.keys.toList()..sort(compareCodePoints);
      out.write('{');
      for (var index = 0; index < keys.length; index++) {
        if (index > 0) {
          out.write(',');
        }
        _writeString(out, keys[index]);
        out.write(':');
        _write(out, entries[keys[index]]);
      }
      out.write('}');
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
