import docs
from model import flatten

SCALAR_NAMES = {"string": "string", "int": "integer", "bool": "boolean"}
LIST_PREVIEW = 8


def cell(text):
    return str(text).replace("|", "\\|").replace("\n", " ")


def code(text):
    return "`" + str(text).replace("\n", "\\n").replace("|", "\\|") + "`"


def anchor(name):
    return name.lower()


def type_text(type_ref):
    if type_ref.kind in SCALAR_NAMES:
        return SCALAR_NAMES[type_ref.kind]
    if type_ref.kind in ("enum", "object"):
        return f"[{type_ref.ref}](#{anchor(type_ref.ref)})"
    if type_ref.kind == "map":
        return "object"
    if type_ref.kind == "list":
        return f"list of {type_text(type_ref.item)}"
    raise SystemExit(f"unsupported type {type_ref}")


def value_text(value):
    if isinstance(value, bool):
        return code("true" if value else "false")
    if isinstance(value, list):
        if len(value) <= LIST_PREVIEW:
            return code(", ".join(str(item) for item in value))
        return f"a list of {len(value)} numbers"
    return code(value)


def join_or(numbers):
    words = [str(number) for number in numbers]
    if len(words) < 2:
        return "".join(words)
    return ", ".join(words[:-1]) + " or " + words[-1]


def counted(number, noun):
    return f"{number} {noun}" if number == 1 else f"{number} {noun}s"


def table(header, rows):
    lines = ["| " + " | ".join(header) + " |", "| " + " | ".join("---" for _ in header) + " |"]
    for row in rows:
        lines.append("| " + " | ".join(row) + " |")
    return lines


def limits_text(model, cls, field):
    parts = []
    for constraint in model.constraints:
        if constraint.owner != cls.name or constraint.field != field.name:
            continue
        if constraint.keyword == "maxLength":
            parts.append(f"at most {counted(constraint.value, 'character')}")
        elif constraint.keyword == "minLength":
            parts.append(f"at least {counted(constraint.value, 'character')}")
        elif constraint.keyword == "maxItems":
            parts.append(f"at most {counted(constraint.value, 'item')}")
        elif constraint.keyword == "pattern":
            parts.append(f"matches {code(constraint.value)}")
    if field.has_default:
        default = field.default
        shown = ("true" if default else "false") if isinstance(default, bool) else str(default)
        parts.append(f"default {code(shown)}")
    return "; ".join(parts) if parts else "-"


def endpoint_section(endpoint, protocol, contract_docs):
    path = protocol["paths"][endpoint["path"]]
    lines = [f"### {endpoint['name']}", "", f"`{endpoint['method']} {path}`", "", endpoint["description"], ""]
    if endpoint["request"]:
        lines.append(f"Request body: [{endpoint['request']}](#{anchor(endpoint['request'])}).")
    else:
        lines.append("There is no request body.")
    lines.append("")
    if endpoint["headers"]:
        lines.append("Request headers:")
        lines.append("")
        for header in endpoint["headers"]:
            name = protocol["headers"][header]
            meaning = contract_docs["protocol"]["constants"][f"headers.{header}"]
            lines.append(f"- {code(name)}: {meaning}")
        lines.append("")
    rows = []
    for reply in endpoint["replies"]:
        body = reply["body"]
        shown = f"[{body}](#{anchor(body)})" if body else "none"
        rows.append([code(reply["status"]), cell(reply["when"]), shown])
    lines.extend(table(["Status", "When", "Body"], rows))
    lines.append("")
    return lines


def outcome_section(protocol, contract_docs):
    never_final = join_or(protocol["refusal"]["neverFinalStatuses"])
    rows = []
    for outcome in contract_docs["protocol"]["outcomes"]:
        rows.append(
            [
                cell(outcome["reply"].replace("{neverFinalStatuses}", never_final)),
                outcome["outcome"],
                cell(outcome["client"]),
            ]
        )
    return table(["Reply", "Outcome", "What the client does"], rows)


def class_section(model, cls, with_public):
    lines = [f"### {cls.name}", "", cls.description, ""]
    header = ["Field", "Type", "Required"]
    if with_public:
        header.append("In the public issue")
    header.extend(["Limits", "Meaning"])
    rows = []
    for field in cls.ordered_fields:
        row = [code(field.name), type_text(field.type), "yes" if field.required else "no"]
        if with_public:
            row.append("yes" if field.public else "no")
        row.extend([limits_text(model, cls, field), cell(field.description)])
        rows.append(row)
    lines.extend(table(header, rows))
    lines.append("")
    return lines


def enum_section(enum):
    lines = [f"### {enum.name}", "", enum.description, ""]
    rows = [[code(value), cell(enum.value_descriptions[value])] for value in enum.values]
    lines.extend(table(["Value", "Meaning"], rows))
    lines.append("")
    return lines


def constant_rows(source, data, contract_docs):
    return [
        [
            code(docs.dotted(path)),
            value_text(value),
            cell(docs.constant_description(contract_docs, source, path)),
        ]
        for path, value in flatten(data)
    ]


def constants_sections(protocol, contract_docs):
    lines = []
    general = {key: value for key, value in protocol.items() if not isinstance(value, dict)}
    lines.extend(["### General", ""])
    lines.extend(table(["Name", "Value", "Meaning"], constant_rows("protocol", general, contract_docs)))
    lines.append("")
    for group, description in contract_docs["protocol"]["groups"].items():
        lines.extend([f"### {group}", "", description, ""])
        rows = constant_rows("protocol", {group: protocol[group]}, contract_docs)
        lines.extend(table(["Name", "Value", "Meaning"], rows))
        lines.append("")
    return lines


def emit_protocol_page(model, protocol, issue, contract_docs):
    lines = [
        "# The Audimus protocol",
        "",
        "This page is generated from `contract/protocol/protocol.v1.json`, `contract/protocol/protocol.v1.docs.json`,",
        "`contract/schema/report.v1.schema.json` and `contract/issue/issue.v1.json` by `tools/gen/generate.py`.",
        "Do not edit it by hand: change the contract and run the generator.",
        "",
        contract_docs["protocol"]["summary"],
        "",
        "## Endpoints",
        "",
        "Paths are relative to the endpoint an app is configured with.",
        "",
    ]
    for endpoint in contract_docs["protocol"]["endpoints"]:
        lines.extend(endpoint_section(endpoint, protocol, contract_docs))

    lines.extend(["## How a client reads a reply", ""])
    lines.extend(outcome_section(protocol, contract_docs))
    lines.append("")

    lines.extend(["## Objects", ""])
    for cls in model.classes:
        lines.extend(class_section(model, cls, with_public=cls is model.classes[0]))

    lines.extend(["## Enumerations", ""])
    for enum in model.enums:
        lines.extend(enum_section(enum))

    lines.extend(["## Constants", ""])
    lines.extend(constants_sections(protocol, contract_docs))

    lines.extend(["## The public issue", "", contract_docs["issue"]["summary"], ""])
    lines.extend(table(["Name", "Value", "Meaning"], constant_rows("issue", issue, contract_docs)))
    lines.append("")
    return "\n".join(lines).rstrip("\n") + "\n"
