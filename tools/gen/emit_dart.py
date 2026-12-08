import re

import docs
from model import PLACEHOLDER, PUBLIC_FIELDS_DESCRIPTION, flatten
from naming import lower_camel, pascal

PLACEHOLDER_TYPES = {"string": "String", "int": "int"}
SCALAR_TYPES = {"string": "String", "int": "int", "bool": "bool", "number": "double"}

HELPERS = """
String _requiredString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is String) {
    return value;
  }
  throw FormatException('Expected "$key" to be a string.', value);
}

String? _optionalString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value;
  }
  throw FormatException('Expected "$key" to be a string.', value);
}

int _requiredInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) {
    return value;
  }
  throw FormatException('Expected "$key" to be a whole number.', value);
}

int? _optionalInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  throw FormatException('Expected "$key" to be a whole number.', value);
}

int _intOr(Map<String, Object?> json, String key, int fallback) {
  return _optionalInt(json, key) ?? fallback;
}

bool _requiredBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is bool) {
    return value;
  }
  throw FormatException('Expected "$key" to be true or false.', value);
}

bool? _optionalBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is bool) {
    return value;
  }
  throw FormatException('Expected "$key" to be true or false.', value);
}

bool _boolOr(Map<String, Object?> json, String key, bool fallback) {
  return _optionalBool(json, key) ?? fallback;
}

Map<String, Object?> _asObject(Object? value, String key) {
  if (value is Map<String, Object?>) {
    return value;
  }
  throw FormatException('Expected "$key" to be an object.', value);
}

Map<String, Object?> _requiredObject(Map<String, Object?> json, String key) {
  return _asObject(json[key], key);
}

Map<String, Object?>? _optionalObject(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  return _asObject(value, key);
}

List<Object?> _asList(Object? value, String key) {
  if (value is List<Object?>) {
    return value;
  }
  throw FormatException('Expected "$key" to be a list.', value);
}

List<Object?> _requiredList(Map<String, Object?> json, String key) {
  return _asList(json[key], key);
}

List<Object?>? _optionalList(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  return _asList(value, key);
}

T? _mapOptional<S, T>(S? value, T Function(S) convert) {
  if (value == null) {
    return null;
  }
  return convert(value);
}

Map<String, Object?> _unknownFields(
  Map<String, Object?> json,
  Set<String> known,
) {
  return {
    for (final entry in json.entries)
      if (!known.contains(entry.key)) entry.key: entry.value,
  };
}
"""


def dart_text(text):
    out = []
    for char in text:
        if char == "\\":
            out.append("\\\\")
        elif char == "'":
            out.append("\\'")
        elif char == "$":
            out.append("\\$")
        elif char == "\n":
            out.append("\\n")
        elif char == "\r":
            out.append("\\r")
        elif char == "\t":
            out.append("\\t")
        elif ord(char) < 0x20:
            out.append("\\u{%x}" % ord(char))
        else:
            out.append(char)
    return "".join(out)


def dart_string(text):
    return "'" + dart_text(text) + "'"


def dart_template(template):
    out = []
    position = 0
    for match in PLACEHOLDER.finditer(template):
        out.append(dart_text(template[position : match.start()]))
        out.append("${" + match.group(1) + "}")
        position = match.end()
    out.append(dart_text(template[position:]))
    return "'" + "".join(out) + "'"


def dart_value(value):
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, int):
        return str(value)
    if isinstance(value, str):
        return dart_string(value)
    if isinstance(value, list):
        return "[" + ", ".join(dart_value(item) for item in value) + "]"
    raise SystemExit(f"cannot write {value!r} as a Dart constant")


def dart_type(type_ref):
    if type_ref.kind in SCALAR_TYPES:
        return SCALAR_TYPES[type_ref.kind]
    if type_ref.kind in ("enum", "object"):
        return type_ref.ref
    if type_ref.kind == "map":
        return "Map<String, Object?>"
    if type_ref.kind == "list":
        return f"List<{dart_type(type_ref.item)}>"
    raise SystemExit(f"unsupported type {type_ref}")


def parse_expression(field):
    kind = field.type.kind
    name = dart_string(field.name)
    if kind == "string":
        if field.required:
            return f"_requiredString(json, {name})"
        return f"_optionalString(json, {name})"
    if kind == "int":
        if field.required:
            return f"_requiredInt(json, {name})"
        if field.has_default:
            return f"_intOr(json, {name}, {dart_value(field.default)})"
        return f"_optionalInt(json, {name})"
    if kind == "bool":
        if field.required:
            return f"_requiredBool(json, {name})"
        if field.has_default:
            return f"_boolOr(json, {name}, {dart_value(field.default)})"
        return f"_optionalBool(json, {name})"
    if kind == "enum":
        ref = field.type.ref
        if field.required:
            return f"{ref}.fromWire(_requiredString(json, {name}))"
        return f"_mapOptional(_optionalString(json, {name}), {ref}.fromWire)"
    if kind == "object":
        ref = field.type.ref
        if field.required:
            return f"{ref}.fromJson(_requiredObject(json, {name}))"
        return f"_mapOptional(_optionalObject(json, {name}), {ref}.fromJson)"
    if kind == "map":
        if field.required:
            return f"_requiredObject(json, {name})"
        return f"_optionalObject(json, {name})"
    if kind == "list":
        item = field.type.item
        if item.kind != "object":
            raise SystemExit(f"{field.name}: only lists of objects are supported")
        body = f"[for (final item in items) {item.ref}.fromJson(_asObject(item, {name}))]"
        if field.required:
            return f"(() {{ final items = _requiredList(json, {name}); return {body}; }})()"
        return f"_mapOptional(_optionalList(json, {name}), (items) => {body})"
    raise SystemExit(f"unsupported type {field.type}")


def serialise_expression(field, variable):
    kind = field.type.kind
    if kind == "enum":
        return f"{variable}.wire"
    if kind == "object":
        return f"{variable}.toJson()"
    if kind == "list":
        return f"[for (final entry in {variable}) entry.toJson()]"
    return variable


def emit_enum(enum):
    lines = docs.slash_doc(enum.description)
    lines.append(f"enum {enum.name} {{")
    members = []
    for value in enum.values:
        member = docs.slash_doc(enum.value_descriptions[value], "  ")
        member.append(f"  {value}({dart_string(value)})")
        members.append("\n".join(member))
    lines.append(",\n".join(members) + ";")
    lines.append("")
    lines.append(f"  const {enum.name}(this.wire);")
    lines.append("")
    lines.extend(docs.slash_doc("The value that is sent on the wire.", "  "))
    lines.append("  final String wire;")
    lines.append("")
    if enum.fallback:
        reading = f"Reads a wire value. An unrecognised value is read as `{enum.fallback}`."
    else:
        reading = "Reads a wire value. An unrecognised value throws a `FormatException`."
    lines.extend(docs.slash_doc(reading, "  "))
    lines.append(f"  static {enum.name} fromWire(String value) {{")
    lines.append("    for (final candidate in values) {")
    lines.append("      if (candidate.wire == value) {")
    lines.append("        return candidate;")
    lines.append("      }")
    lines.append("    }")
    if enum.fallback:
        lines.append(f"    return {enum.name}.{enum.fallback};")
    else:
        lines.append(f"    throw FormatException('Unknown {enum.name} value.', value);")
    lines.append("  }")
    lines.append("}")
    return "\n".join(lines)


def emit_class(cls):
    fields = cls.ordered_fields
    lines = docs.slash_doc(cls.description)
    lines.append(f"final class {cls.name} {{")
    lines.extend(docs.slash_doc(f"Creates a `{cls.name}`.", "  "))
    lines.append(f"  const {cls.name}({{")
    for field in fields:
        if field.required:
            lines.append(f"    required this.{field.name},")
        elif field.has_default:
            lines.append(f"    this.{field.name} = {dart_value(field.default)},")
        else:
            lines.append(f"    this.{field.name},")
    lines.append("    this.extra = const <String, Object?>{},")
    lines.append("  });")
    lines.append("")
    for field in fields:
        suffix = "?" if field.nullable else ""
        lines.extend(docs.slash_doc(field.description, "  "))
        lines.append(f"  final {dart_type(field.type)}{suffix} {field.name};")
    lines.extend(
        docs.slash_doc(
            "Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.", "  "
        )
    )
    lines.append("  final Map<String, Object?> extra;")
    lines.append("")
    known = ", ".join(dart_string(field.name) for field in fields)
    lines.append(f"  static const Set<String> _knownFields = {{{known}}};")
    lines.append("")
    reading = (
        f"Reads a `{cls.name}` from decoded JSON. Fields it does not know go to `extra`. "
        "Throws a `FormatException` when a known field has the wrong type."
    )
    lines.extend(docs.slash_doc(reading, "  "))
    lines.append(f"  factory {cls.name}.fromJson(Map<String, Object?> json) {{")
    lines.append(f"    return {cls.name}(")
    for field in fields:
        lines.append(f"      {field.name}: {parse_expression(field)},")
    lines.append("      extra: _unknownFields(json, _knownFields),")
    lines.append("    );")
    lines.append("  }")
    lines.append("")
    lines.extend(docs.slash_doc("The JSON form. Fields kept in `extra` are written back.", "  "))
    lines.append("  Map<String, Object?> toJson() {")
    lines.append("    return <String, Object?>{")
    lines.append("      ...extra,")
    for field in fields:
        key = dart_string(field.name)
        if field.nullable:
            lines.append(
                f"      if ({field.name} case final value?) {key}: {serialise_expression(field, 'value')},"
            )
        else:
            lines.append(f"      {key}: {serialise_expression(field, field.name)},")
    lines.append("    };")
    lines.append("  }")
    lines.append("}")
    return "\n".join(lines)


def constraint_name(constraint):
    return lower_camel(constraint.owner, constraint.field, constraint.keyword)


def emit_limits(model):
    lines = docs.slash_doc("The limits and patterns the report schema sets.")
    lines.append("abstract final class SchemaLimits {")
    for constraint in model.constraints:
        name = constraint_name(constraint)
        lines.extend(docs.slash_doc(docs.constraint_description(constraint), "  "))
        if constraint.keyword == "pattern":
            if "'" in constraint.value:
                raise SystemExit("a pattern may not contain a single quote")
            lines.append(f"  static const String {name} = r'{constraint.value}';")
        else:
            lines.append(f"  static const int {name} = {constraint.value};")
    lines.append("}")
    return "\n".join(lines)


def emit_public_fields(model):
    lines = docs.slash_doc(PUBLIC_FIELDS_DESCRIPTION)
    names = ", ".join(dart_string(name) for name in model.public_report_fields())
    lines.append(f"const List<String> reportPublicFields = <String>[{names}];")
    return "\n".join(lines)


def used_helpers(body):
    named = {}
    for block in HELPERS.strip("\n").split("\n\n"):
        name = re.search(r"(_[A-Za-z]+)(?:<[^>]*>)?\(", block).group(1)
        named[name] = block
    included = set()
    changed = True
    while changed:
        changed = False
        haystack = body + "\n".join(named[name] for name in included)
        for name in named:
            if name not in included and re.search(rf"\b{name}\b", haystack):
                included.add(name)
                changed = True
    return [named[name] for name in named if name in included]


def emit_models(model):
    body = [emit_enum(enum) for enum in model.enums]
    body.extend(emit_class(cls) for cls in model.classes)
    body.append(emit_limits(model))
    body.append(emit_public_fields(model))
    blocks = ["// dart format off"] + used_helpers("\n\n".join(body)) + body
    return "\n\n".join(blocks) + "\n"


def emit_constants(class_name, class_description, data, contract_docs, source):
    lines = docs.slash_doc(class_description)
    lines.append(f"abstract final class {class_name} {{")
    for path, value in flatten(data):
        name = lower_camel(*path)
        lines.extend(docs.slash_doc(docs.constant_description(contract_docs, source, path), "  "))
        if isinstance(value, bool):
            declared = "bool"
        elif isinstance(value, int):
            declared = "int"
        elif isinstance(value, str):
            declared = "String"
        elif isinstance(value, list) and all(isinstance(v, int) for v in value):
            declared = "List<int>"
        else:
            raise SystemExit(f"cannot emit {path}")
        lines.append(f"  static const {declared} {name} = {dart_value(value)};")
    lines.append("}")
    return "\n".join(lines)


def emit_protocol(protocol, issue, contract_docs):
    blocks = [
        "// dart format off",
        emit_constants(
            "Protocol",
            "The constants of the protocol: headers, paths, key format, retry and timeout numbers, storage keys and limits.",
            protocol,
            contract_docs,
            "protocol",
        ),
        emit_constants(
            "IssueTemplate",
            "The constants of the public issue template: the title rules and the text around the note.",
            issue,
            contract_docs,
            "issue",
        ),
    ]
    return "\n\n".join(blocks) + "\n"


def emit_version(version):
    description = (
        "The name and version this client puts in `clientVersion` of every report. "
        "It is generated from the version in `pubspec.yaml`, so the two cannot differ."
    )
    lines = ["// dart format off"]
    lines.extend(docs.slash_doc(description))
    lines.append(f"const String audimusClientId = {dart_string('audimus-dart/' + version)};")
    return "\n".join(lines) + "\n"


def dart_parameters(placeholders, types):
    if not placeholders:
        return ""
    declared = ", ".join(f"required {PLACEHOLDER_TYPES[types[name]]} {name}" for name in placeholders)
    return "({" + declared + "})"


def emit_strings(wordings):
    base = wordings[0]
    types = base["placeholders"]
    interface = docs.slash_doc(
        "The wording a feedback sheet shows. Every member is one string of the contract, "
        "and a placeholder in a string is a named parameter."
    )
    interface.append("abstract interface class AudimusStrings {")
    for entry in base["entries"]:
        name = lower_camel(*entry["parts"])
        interface.extend(docs.slash_doc(docs.wording_description(entry), "  "))
        if entry["placeholders"]:
            interface.append(f"  String {name}{dart_parameters(entry['placeholders'], types)};")
        else:
            interface.append(f"  String get {name};")
    interface.append("}")
    blocks = ["// dart format off", "\n".join(interface)]
    for wording in wordings:
        class_name = "AudimusStrings" + pascal(wording["code"])
        implementation = docs.slash_doc(f"The wording for the {wording['locale']} locale.")
        implementation.append(f"final class {class_name} implements AudimusStrings {{")
        implementation.extend(docs.slash_doc(f"Creates the {wording['locale']} wording.", "  "))
        implementation.append(f"  const {class_name}();")
        for entry, base_entry in zip(wording["entries"], base["entries"]):
            name = lower_camel(*entry["parts"])
            template = dart_template(entry["template"])
            implementation.append("")
            implementation.append("  @override")
            if base_entry["placeholders"]:
                params = dart_parameters(base_entry["placeholders"], types)
                implementation.append(f"  String {name}{params} => {template};")
            else:
                implementation.append(f"  String get {name} => {template};")
        implementation.append("}")
        blocks.append("\n".join(implementation))
    return "\n\n".join(blocks) + "\n"
