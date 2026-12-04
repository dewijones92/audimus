import json

from model import PLACEHOLDER, flatten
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
        blocks.append(
            f"export const {constant} = [{values}] as const;\n"
            f"export type {enum.name} = (typeof {constant})[number];"
        )
    for cls in model.classes:
        lines = [f"export interface {cls.name} {{"]
        for field in cls.ordered_fields:
            optional = "" if field.required else "?"
            lines.append(f"  {field.name}{optional}: {ts_type(field.type)};")
        lines.append("  [extra: string]: unknown;")
        lines.append("}")
        blocks.append("\n".join(lines))
    limits = ["export const schemaLimits = {"]
    for constraint in model.constraints:
        name = lower_camel(constraint.owner, constraint.field, constraint.keyword)
        limits.append(f"  {name}: {ts_value(constraint.value)},")
    limits.append("} as const;")
    blocks.append("\n".join(limits))
    return "\n\n".join(blocks) + "\n"


def emit_constants(name, data):
    lines = [f"export const {name} = {{"]
    for path, value in flatten(data):
        lines.append(f"  {lower_camel(*path)}: {ts_value(value)},")
    lines.append("} as const;")
    return "\n".join(lines)


def emit_protocol(protocol, issue):
    return emit_constants("protocol", protocol) + "\n\n" + emit_constants("issueTemplate", issue) + "\n"


def emit_strings(wordings):
    base = wordings[0]
    types = base["placeholders"]
    ts_types = {"string": "string", "int": "number"}
    interface = ["export interface AudimusStrings {"]
    for entry in base["entries"]:
        name = lower_camel(*entry["parts"])
        if entry["placeholders"]:
            shape = "; ".join(f"{p}: {ts_types[types[p]]}" for p in entry["placeholders"])
            interface.append(f"  {name}(values: {{ {shape} }}): string;")
        else:
            interface.append(f"  readonly {name}: string;")
    interface.append("}")
    blocks = ["\n".join(interface)]
    for wording in wordings:
        constant = "audimusStrings" + pascal(wording["code"])
        implementation = [f"export const {constant}: AudimusStrings = {{"]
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
