import json

import docs
from model import PUBLIC_FIELDS_DESCRIPTION, flatten
from naming import snake, upper_snake

PY_TYPES = {"string": "str", "int": "int", "bool": "bool"}

HELPERS = '''
def _require(data, key):
    if key not in data or data[key] is None:
        raise ValueError(f"missing required field {key!r}")
    return data[key]


def _check(value, expected, key):
    if expected is int and isinstance(value, bool):
        raise ValueError(f"field {key!r} must be a whole number")
    if not isinstance(value, expected):
        raise ValueError(f"field {key!r} must be {expected.__name__}")
    return value


def _unknown(data, known):
    return {key: value for key, value in data.items() if key not in known}
'''


def py_value(value):
    if isinstance(value, bool):
        return "True" if value else "False"
    if isinstance(value, int):
        return str(value)
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=False)
    if isinstance(value, list):
        return "(" + ", ".join(py_value(item) for item in value) + ("," if len(value) == 1 else "") + ")"
    raise SystemExit(f"cannot write {value!r} as a Python constant")


def py_type(type_ref):
    if type_ref.kind in PY_TYPES:
        return PY_TYPES[type_ref.kind]
    if type_ref.kind in ("enum", "object"):
        return type_ref.ref
    if type_ref.kind == "map":
        return "dict[str, Any]"
    if type_ref.kind == "list":
        return f"list[{py_type(type_ref.item)}]"
    raise SystemExit(f"unsupported type {type_ref}")


def read_expression(field):
    key = json.dumps(field.name)
    attribute = snake(field.name)
    kind = field.type.kind
    if kind in PY_TYPES:
        expected = PY_TYPES[kind]
        if field.required:
            return f"_check(_require(data, {key}), {expected}, {key})"
        default = py_value(field.default) if field.has_default else "None"
        return f"(_check(data[{key}], {expected}, {key}) if data.get({key}) is not None else {default})"
    if kind == "enum":
        ref = field.type.ref
        if field.required:
            return f"{ref}.from_wire(_check(_require(data, {key}), str, {key}))"
        return f"({ref}.from_wire(_check(data[{key}], str, {key})) if data.get({key}) is not None else None)"
    if kind == "object":
        ref = field.type.ref
        if field.required:
            return f"{ref}.from_dict(_check(_require(data, {key}), dict, {key}))"
        return f"({ref}.from_dict(_check(data[{key}], dict, {key})) if data.get({key}) is not None else None)"
    if kind == "map":
        if field.required:
            return f"_check(_require(data, {key}), dict, {key})"
        return f"(_check(data[{key}], dict, {key}) if data.get({key}) is not None else None)"
    if kind == "list":
        ref = field.type.item.ref
        if field.required:
            return f"[{ref}.from_dict(_check(item, dict, {key})) for item in _check(_require(data, {key}), list, {key})]"
        listed = f"[{ref}.from_dict(_check(item, dict, {key})) for item in _check(data[{key}], list, {key})]"
        return f"({listed} if data.get({key}) is not None else None)"
    raise SystemExit(f"unsupported type {attribute} {field.type}")


def write_expression(field, variable):
    kind = field.type.kind
    if kind == "enum":
        return f"{variable}.value"
    if kind == "object":
        return f"{variable}.to_dict()"
    if kind == "list":
        return f"[item.to_dict() for item in {variable}]"
    return variable


def emit_enum(enum):
    lines = [f"class {enum.name}(str, Enum):"]
    lines.extend(docs.python_docstring(enum.description, []))
    lines.append("")
    for value in enum.values:
        lines.extend(docs.hash_doc(enum.value_descriptions[value], "    "))
        lines.append(f"    {upper_snake(value)} = {json.dumps(value)}")
    lines.append("")
    lines.append("    @classmethod")
    lines.append(f'    def from_wire(cls, value: str) -> "{enum.name}":')
    lines.append("        for member in cls:")
    lines.append("            if member.value == value:")
    lines.append("                return member")
    if enum.fallback:
        lines.append(f"        return cls.{upper_snake(enum.fallback)}")
    else:
        lines.append(f'        raise ValueError(f"unknown {enum.name} value {{value!r}}")')
    return "\n".join(lines)


def emit_class(cls):
    fields = cls.ordered_fields
    lines = ["@dataclass(frozen=True)", f"class {cls.name}:"]
    entries = [(snake(field.name), field.description) for field in fields]
    entries.append(("extra", "Fields the contract does not know yet. They are kept, so a newer sender's data is not lost."))
    lines.extend(docs.python_docstring(cls.description, entries))
    lines.append("")
    for field in fields:
        attribute = snake(field.name)
        declared = py_type(field.type)
        if field.required:
            lines.append(f"    {attribute}: {declared}")
        elif field.has_default:
            lines.append(f"    {attribute}: {declared} = {py_value(field.default)}")
        else:
            lines.append(f"    {attribute}: Optional[{declared}] = None")
    lines.append("    extra: dict[str, Any] = field(default_factory=dict)")
    lines.append("")
    known = ", ".join(json.dumps(f.name) for f in fields)
    lines.append(f"    KNOWN_FIELDS = frozenset({{{known}}})")
    lines.append("")
    lines.append("    @classmethod")
    lines.append(f'    def from_dict(cls, data: dict[str, Any]) -> "{cls.name}":')
    lines.append("        return cls(")
    for field in fields:
        lines.append(f"            {snake(field.name)}={read_expression(field)},")
    lines.append("            extra=_unknown(data, cls.KNOWN_FIELDS),")
    lines.append("        )")
    lines.append("")
    lines.append("    def to_dict(self) -> dict[str, Any]:")
    lines.append("        result: dict[str, Any] = dict(self.extra)")
    for field in fields:
        attribute = snake(field.name)
        key = json.dumps(field.name)
        expression = write_expression(field, f"self.{attribute}")
        if field.nullable:
            lines.append(f"        if self.{attribute} is not None:")
            lines.append(f"            result[{key}] = {expression}")
        else:
            lines.append(f"        result[{key}] = {expression}")
    lines.append("        return result")
    return "\n".join(lines)


def emit_models(model):
    header = (
        "from __future__ import annotations\n\n"
        "from dataclasses import dataclass, field\n"
        "from enum import Enum\n"
        "from typing import Any, Optional\n"
    )
    blocks = [header + "\n" + HELPERS.strip("\n")]
    blocks.extend(emit_enum(enum) for enum in model.enums)
    blocks.extend(emit_class(cls) for cls in model.classes)
    limits = []
    for constraint in model.constraints:
        name = upper_snake(constraint.owner, constraint.field, constraint.keyword)
        limits.extend(docs.hash_doc(docs.constraint_description(constraint)))
        limits.append(f"{name} = {py_value(constraint.value)}")
    blocks.append("\n".join(limits))
    public = docs.hash_doc(PUBLIC_FIELDS_DESCRIPTION)
    names = ", ".join(json.dumps(name) for name in model.public_report_fields())
    public.append(f"REPORT_PUBLIC_FIELDS = ({names},)")
    blocks.append("\n".join(public))
    return "\n\n\n".join(blocks) + "\n"


def emit_protocol(protocol, issue, contract_docs):
    lines = []
    for prefix, source, data in (("PROTOCOL_", "protocol", protocol), ("ISSUE_", "issue", issue)):
        for path, value in flatten(data):
            lines.extend(docs.hash_doc(docs.constant_description(contract_docs, source, path)))
            lines.append(f"{prefix}{upper_snake(*path)} = {py_value(value)}")
        lines.append("")
    return "\n".join(lines).rstrip("\n") + "\n"


def emit_strings(wordings):
    lines = []
    for wording in wordings:
        suffix = upper_snake(wording["code"])
        for entry in wording["entries"]:
            name = f"{upper_snake(*entry['parts'])}_{suffix}"
            lines.append(f"{name} = {json.dumps(entry['template'], ensure_ascii=False)}")
        lines.append("")
    return "\n".join(lines).rstrip("\n") + "\n"
