import json

import docs
from model import PLACEHOLDER, PUBLIC_FIELDS_DESCRIPTION, flatten
from naming import lower_camel, pascal

TS_TYPES = {"string": "string", "int": "number", "bool": "boolean"}


def ts_type(type_ref):
    if type_ref.kind in TS_TYPES:
        return TS_TYPES[type_ref.kind]
    if type_ref.kind in ("enum", "object"):
        return type_ref.ref
    if type_ref.kind == "map":
        return "Record<string, unknown>"
    if type_ref.kind == "list":
        return f"{ts_type(type_ref.item)}[]"
    raise SystemExit(f"unsupported type {type_ref}")


def ts_string(text):
    return json.dumps(text, ensure_ascii=False)


def ts_value(value):
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, int):
        return str(value)
    if isinstance(value, str):
        return ts_string(value)
    if isinstance(value, list):
        return "[" + ", ".join(ts_value(item) for item in value) + "]"
    raise SystemExit(f"cannot write {value!r} as a TypeScript constant")


def ts_template(template):
    out = []
    position = 0

    def plain(text):
        return text.replace("\\", "\\\\").replace("`", "\\`").replace("$", "\\$")

    for match in PLACEHOLDER.finditer(template):
        out.append(plain(template[position : match.start()]))
        out.append("${" + match.group(1) + "}")
        position = match.end()
    out.append(plain(template[position:]))
    return "`" + "".join(out).replace("\n", "\\n") + "`"


def emit_models(model):
    blocks = []
    for enum in model.enums:
        constant = lower_camel(enum.name, "values")
        values = ", ".join(ts_string(value) for value in enum.values)
        listing = "\n".join(f"- `{value}`: {enum.value_descriptions[value]}" for value in enum.values)
        blocks.append(
            "\n".join(docs.star_doc(f"Every value of `{enum.name}`."))
            + f"\nexport const {constant} = [{values}] as const;\n"
            + "\n".join(docs.star_doc(f"{enum.description}\n\n{listing}"))
            + f"\nexport type {enum.name} = (typeof {constant})[number];"
        )
    for cls in model.classes:
        lines = docs.star_doc(cls.description)
        lines.append(f"export interface {cls.name} {{")
        for field in cls.ordered_fields:
            optional = "" if field.required else "?"
            lines.extend(docs.star_doc(field.description, "  "))
            lines.append(f"  {field.name}{optional}: {ts_type(field.type)};")
        lines.extend(docs.star_doc("Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.", "  "))
        lines.append("  [extra: string]: unknown;")
        lines.append("}")
        blocks.append("\n".join(lines))
    limits = docs.star_doc("The limits and patterns the report schema sets.")
    limits.append("export const schemaLimits = {")
    for constraint in model.constraints:
        name = lower_camel(constraint.owner, constraint.field, constraint.keyword)
        limits.extend(docs.star_doc(docs.constraint_description(constraint), "  "))
        limits.append(f"  {name}: {ts_value(constraint.value)},")
    limits.append("} as const;")
    blocks.append("\n".join(limits))
    public = docs.star_doc(PUBLIC_FIELDS_DESCRIPTION)
    names = ", ".join(ts_string(name) for name in model.public_report_fields())
    public.append(f"export const reportPublicFields = [{names}] as const;")
    blocks.append("\n".join(public))
    return "\n\n".join(blocks) + "\n"


def emit_constants(name, class_description, data, contract_docs, source):
    lines = docs.star_doc(class_description)
    lines.append(f"export const {name} = {{")
    for path, value in flatten(data):
        lines.extend(docs.star_doc(docs.constant_description(contract_docs, source, path), "  "))
        lines.append(f"  {lower_camel(*path)}: {ts_value(value)},")
    lines.append("} as const;")
    return "\n".join(lines)


def emit_protocol(protocol, issue, contract_docs):
    return (
        emit_constants(
            "protocol",
            "The constants of the protocol: headers, paths, key format, retry and timeout numbers, storage keys and limits.",
            protocol,
            contract_docs,
            "protocol",
        )
        + "\n\n"
        + emit_constants(
            "issueTemplate",
            "The constants of the public issue template: the title rules and the text around the note.",
            issue,
            contract_docs,
            "issue",
        )
        + "\n"
    )


def emit_strings(wordings):
    base = wordings[0]
    types = base["placeholders"]
    ts_types = {"string": "string", "int": "number"}
    interface = docs.star_doc(
        "The wording a feedback sheet shows. Every member is one string of the contract, "
        "and a placeholder in a string is a named value."
    )
    interface.append("export interface AudimusStrings {")
    for entry in base["entries"]:
        name = lower_camel(*entry["parts"])
        interface.extend(docs.star_doc(docs.wording_description(entry), "  "))
        if entry["placeholders"]:
            shape = "; ".join(f"{p}: {ts_types[types[p]]}" for p in entry["placeholders"])
            interface.append(f"  {name}(values: {{ {shape} }}): string;")
        else:
            interface.append(f"  readonly {name}: string;")
    interface.append("}")
    blocks = ["\n".join(interface)]
    for wording in wordings:
        constant = "audimusStrings" + pascal(wording["code"])
        implementation = docs.star_doc(f"The wording for the {wording['locale']} locale.")
        implementation.append(f"export const {constant}: AudimusStrings = {{")
        for entry, base_entry in zip(wording["entries"], base["entries"]):
            name = lower_camel(*entry["parts"])
            if base_entry["placeholders"]:
                names = ", ".join(base_entry["placeholders"])
                implementation.append(f"  {name}: ({{ {names} }}) => {ts_template(entry['template'])},")
            else:
                implementation.append(f"  {name}: {ts_string(entry['template'])},")
        implementation.append("};")
        blocks.append("\n".join(implementation))
    return "\n\n".join(blocks) + "\n"
