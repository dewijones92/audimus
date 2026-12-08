from model import ISSUE_DOCS_PATH, PROTOCOL_DOCS_PATH, flatten, load_json

KEYWORD_TEMPLATES = {
    "maxLength": "The most characters `{field}` may have in a `{owner}`.",
    "minLength": "The fewest characters `{field}` may have in a `{owner}`.",
    "maxItems": "The most items `{field}` may hold in a `{owner}`.",
    "pattern": "The pattern `{field}` must match in a `{owner}`.",
}


def load_docs():
    return {"protocol": load_json(PROTOCOL_DOCS_PATH), "issue": load_json(ISSUE_DOCS_PATH)}


def dotted(path):
    return ".".join(path)


def constant_description(docs, source, path):
    return docs[source]["constants"][dotted(path)]


def constraint_description(constraint):
    return KEYWORD_TEMPLATES[constraint.keyword].format(field=constraint.field, owner=constraint.owner)


def wording_description(entry):
    name = dotted((entry["group"],) + tuple(entry["path"]))
    return f'Wording for `{name}`. In the English text it reads: "{entry["template"]}"'


def escape_dart(text):
    out = []
    for char in text:
        out.append("\\" + char if char in "[]<>" else char)
    return "".join(out)


def escape_star(text):
    return text.replace("*/", "*\\/").replace("/*", "/ *")


def escape_python(text):
    return text.replace("\\", "\\\\").replace('"""', '\\"\\"\\"')


def slash_doc(text, indent=""):
    return [f"{indent}/// {line}" if line else f"{indent}///" for line in escape_dart(text).split("\n")]


def star_doc(text, indent=""):
    lines = [f"{indent}/**"]
    for line in escape_star(text).split("\n"):
        lines.append(f"{indent} * {line}" if line else f"{indent} *")
    lines.append(f"{indent} */")
    return lines


def hash_doc(text, indent=""):
    return [f"{indent}#: {line}" if line else f"{indent}#:" for line in text.split("\n")]


def python_docstring(summary, entries, indent="    "):
    lines = [f'{indent}"""{escape_python(summary)}']
    if entries:
        lines.append("")
        lines.append(f"{indent}Attributes:")
        for name, text in entries:
            lines.append(f"{indent}    {name}: {escape_python(text)}")
        lines.append(f'{indent}"""')
    else:
        lines[0] += '"""'
    return lines


def check_text(where, text, problems):
    if not isinstance(text, str) or not text.strip():
        problems.append(f"{where}: needs a description")
        return
    if text != text.strip() or "\n" in text or "  " in text:
        problems.append(f"{where}: description must be one line with no stray spaces")
    if not text.endswith("."):
        problems.append(f"{where}: description must end with a full stop")


def check_constant_docs(source, data, docs, problems):
    described = docs[source]["constants"]
    leaves = {dotted(path) for path, _ in flatten(data)}
    for name in sorted(leaves - set(described)):
        problems.append(f"{source} docs: {name} has no description")
    for name in sorted(set(described) - leaves):
        problems.append(f"{source} docs: {name} is described but is not in the contract")
    for name, text in described.items():
        check_text(f"{source} docs {name}", text, problems)
    check_text(f"{source} docs summary", docs[source].get("summary"), problems)


def check_schema_docs(model, problems):
    for enum in model.enums:
        check_text(f"schema {enum.name}", enum.description, problems)
        for value in enum.values:
            check_text(f"schema {enum.name}.{value}", enum.value_descriptions.get(value), problems)
    for cls in model.classes:
        check_text(f"schema {cls.name}", cls.description, problems)
        for field in cls.fields:
            check_text(f"schema {cls.name}.{field.name}", field.description, problems)


def check_protocol_docs_shape(model, protocol, docs, problems):
    protocol_docs = docs["protocol"]
    groups = protocol_docs.get("groups", {})
    nested = {key for key, value in protocol.items() if isinstance(value, dict)}
    for name in sorted(nested - set(groups)):
        problems.append(f"protocol docs: group {name} has no description")
    for name in sorted(set(groups) - nested):
        problems.append(f"protocol docs: group {name} is not in the contract")
    for name, text in groups.items():
        check_text(f"protocol docs group {name}", text, problems)

    type_names = {cls.name for cls in model.classes}
    for endpoint in protocol_docs.get("endpoints", []):
        label = f"protocol docs endpoint {endpoint.get('name')}"
        check_text(label, endpoint.get("description"), problems)
        if endpoint.get("method") not in ("GET", "POST"):
            problems.append(f"{label}: method must be GET or POST")
        if endpoint.get("path") not in protocol["paths"]:
            problems.append(f"{label}: path is not in protocol paths")
        request = endpoint.get("request")
        if request is not None and request not in type_names:
            problems.append(f"{label}: request type {request} is not in the schema")
        for header in endpoint.get("headers", []):
            if header not in protocol["headers"]:
                problems.append(f"{label}: header {header} is not in protocol headers")
        for reply in endpoint.get("replies", []):
            body = reply.get("body")
            if body is not None and body not in type_names:
                problems.append(f"{label}: reply type {body} is not in the schema")
            if not reply.get("when") or not reply.get("status"):
                problems.append(f"{label}: every reply needs when and status")
    for outcome in protocol_docs.get("outcomes", []):
        for key in ("reply", "outcome", "client"):
            if not outcome.get(key):
                problems.append(f"protocol docs outcomes: every row needs {key}")


def check_docs(model, protocol, issue, docs):
    problems = []
    check_schema_docs(model, problems)
    check_constant_docs("protocol", protocol, docs, problems)
    check_constant_docs("issue", issue, docs, problems)
    check_protocol_docs_shape(model, protocol, docs, problems)
    return problems
