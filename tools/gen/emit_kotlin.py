import docs
from model import PLACEHOLDER, PUBLIC_FIELDS_DESCRIPTION, flatten
from naming import lower_camel, pascal, upper_snake

PACKAGE = "audimus.generated"
KOTLIN_TYPES = {"string": "String", "int": "Int", "bool": "Boolean"}
PLACEHOLDER_TYPES = {"string": "String", "int": "Int"}


def kotlin_text(text):
    out = []
    for char in text:
        if char == "\\":
            out.append("\\\\")
        elif char == '"':
            out.append('\\"')
        elif char == "$":
            out.append("\\$")
        elif char == "\n":
            out.append("\\n")
        elif char == "\r":
            out.append("\\r")
        elif char == "\t":
            out.append("\\t")
        elif ord(char) < 0x20:
            out.append("\\u%04x" % ord(char))
        else:
            out.append(char)
    return "".join(out)


def kotlin_string(text):
    return '"' + kotlin_text(text) + '"'


def kotlin_template(template):
    out = []
    position = 0
    for match in PLACEHOLDER.finditer(template):
        out.append(kotlin_text(template[position : match.start()]))
        out.append("${" + match.group(1) + "}")
        position = match.end()
    out.append(kotlin_text(template[position:]))
    return '"' + "".join(out) + '"'


def kotlin_value(value):
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, int):
        return f"{value}L" if not -(2**31) <= value < 2**31 else str(value)
    if isinstance(value, str):
        return kotlin_string(value)
    if isinstance(value, list):
        return "listOf(" + ", ".join(kotlin_value(item) for item in value) + ")"
    raise SystemExit(f"cannot write {value!r} as a Kotlin constant")


def kotlin_type(type_ref):
    if type_ref.kind in KOTLIN_TYPES:
        return KOTLIN_TYPES[type_ref.kind]
    if type_ref.kind in ("enum", "object"):
        return type_ref.ref
    if type_ref.kind == "map":
        return "Map<String, Any?>"
    if type_ref.kind == "list":
        return f"List<{kotlin_type(type_ref.item)}>"
    raise SystemExit(f"unsupported type {type_ref}")


def emit_enum(enum):
    members = []
    for value in enum.values:
        member = docs.star_doc(enum.value_descriptions[value], "    ")
        member.append(f"    {upper_snake(value)}({kotlin_string(value)})")
        members.append("\n".join(member))
    lines = docs.star_doc(enum.description)
    lines.extend(
        [
            f"enum class {enum.name}(val wire: String) {{",
            ",\n".join(members) + ";",
            "",
            "    companion object {",
        ]
    )
    if enum.fallback:
        reading = f"Reads a wire value. An unrecognised value is read as `{upper_snake(enum.fallback)}`."
    else:
        reading = "Reads a wire value. An unrecognised value throws an `IllegalArgumentException`."
    lines.extend(docs.star_doc(reading, "        "))
    lines.append(f"        fun fromWire(value: String): {enum.name} {{")
    lines.append("            for (candidate in values()) {")
    lines.append("                if (candidate.wire == value) {")
    lines.append("                    return candidate")
    lines.append("                }")
    lines.append("            }")
    if enum.fallback:
        lines.append(f"            return {upper_snake(enum.fallback)}")
    else:
        lines.append(f'            throw IllegalArgumentException("Unknown {enum.name} value: " + value)')
    lines.append("        }")
    lines.append("    }")
    lines.append("}")
    return "\n".join(lines)


def emit_class(cls):
    properties = "\n".join(f"@property {field.name} {field.description}" for field in cls.ordered_fields)
    properties += "\n@property extra Fields the contract does not know yet. They are kept, so a newer sender's data is not lost."
    lines = docs.star_doc(f"{cls.description}\n\n{properties}")
    lines.append(f"data class {cls.name}(")
    for field in cls.ordered_fields:
        declared = kotlin_type(field.type)
        if field.required:
            lines.append(f"    val {field.name}: {declared},")
        elif field.has_default:
            lines.append(f"    val {field.name}: {declared} = {kotlin_value(field.default)},")
        else:
            lines.append(f"    val {field.name}: {declared}? = null,")
    lines.append("    val extra: Map<String, Any?> = emptyMap(),")
    lines.append(")")
    return "\n".join(lines)


def emit_models(model):
    blocks = [f"package {PACKAGE}"]
    blocks.extend(emit_enum(enum) for enum in model.enums)
    blocks.extend(emit_class(cls) for cls in model.classes)
    limits = docs.star_doc("The limits and patterns the report schema sets.")
    limits.append("object SchemaLimits {")
    for constraint in model.constraints:
        name = upper_snake(constraint.owner, constraint.field, constraint.keyword)
        limits.extend(docs.star_doc(docs.constraint_description(constraint), "    "))
        if constraint.keyword == "pattern":
            limits.append(f"    const val {name} = {kotlin_string(constraint.value)}")
        else:
            limits.append(f"    const val {name} = {constraint.value}")
    limits.append("}")
    blocks.append("\n".join(limits))
    public = docs.star_doc(PUBLIC_FIELDS_DESCRIPTION)
    names = ", ".join(kotlin_string(name) for name in model.public_report_fields())
    public.append(f"val REPORT_PUBLIC_FIELDS: List<String> = listOf({names})")
    blocks.append("\n".join(public))
    return "\n\n".join(blocks) + "\n"


def emit_constants(name, class_description, data, contract_docs, source):
    lines = docs.star_doc(class_description)
    lines.append(f"object {name} {{")
    for path, value in flatten(data):
        constant = upper_snake(*path)
        lines.extend(docs.star_doc(docs.constant_description(contract_docs, source, path), "    "))
        if isinstance(value, list):
            lines.append(f"    val {constant} = {kotlin_value(value)}")
        else:
            lines.append(f"    const val {constant} = {kotlin_value(value)}")
    lines.append("}")
    return "\n".join(lines)


def emit_protocol(protocol, issue, contract_docs):
    blocks = [
        f"package {PACKAGE}",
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


def emit_strings(wordings):
    base = wordings[0]
    types = base["placeholders"]
    interface = docs.star_doc(
        "The wording a feedback sheet shows. Every member is one string of the contract, "
        "and a placeholder in a string is a named parameter."
    )
    interface.append("interface AudimusStrings {")
    for entry in base["entries"]:
        name = lower_camel(*entry["parts"])
        interface.extend(docs.star_doc(docs.wording_description(entry), "    "))
        if entry["placeholders"]:
            params = ", ".join(f"{p}: {PLACEHOLDER_TYPES[types[p]]}" for p in entry["placeholders"])
            interface.append(f"    fun {name}({params}): String")
        else:
            interface.append(f"    val {name}: String")
    interface.append("}")
    blocks = [f"package {PACKAGE}", "\n".join(interface)]
    for wording in wordings:
        implementation = docs.star_doc(f"The wording for the {wording['locale']} locale.")
        implementation.append(f"object AudimusStrings{pascal(wording['code'])} : AudimusStrings {{")
        for entry, base_entry in zip(wording["entries"], base["entries"]):
            name = lower_camel(*entry["parts"])
            template = kotlin_template(entry["template"])
            if base_entry["placeholders"]:
                params = ", ".join(f"{p}: {PLACEHOLDER_TYPES[types[p]]}" for p in base_entry["placeholders"])
                implementation.append(f"    override fun {name}({params}): String = {template}")
            else:
                implementation.append(f"    override val {name}: String = {template}")
        implementation.append("}")
        blocks.append("\n".join(implementation))
    return "\n\n".join(blocks) + "\n"
