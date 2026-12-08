import json
import re
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCHEMA_PATH = ROOT / "contract" / "schema" / "report.v1.schema.json"
PROTOCOL_PATH = ROOT / "contract" / "protocol" / "protocol.v1.json"
ISSUE_PATH = ROOT / "contract" / "issue" / "issue.v1.json"
PROTOCOL_DOCS_PATH = ROOT / "contract" / "protocol" / "protocol.v1.docs.json"
ISSUE_DOCS_PATH = ROOT / "contract" / "issue" / "issue.v1.docs.json"
STRINGS_DIR = ROOT / "contract" / "strings"
DART_PUBSPEC_PATH = ROOT / "clients" / "dart" / "pubspec.yaml"


def dart_package_version():
    match = re.search(r"^version:\s*(\S+)\s*$", DART_PUBSPEC_PATH.read_text(encoding="utf-8"), re.MULTILINE)
    if not match:
        raise SystemExit("clients/dart/pubspec.yaml has no version line")
    return match.group(1)

CONSTRAINT_KEYWORDS = ("maxLength", "minLength", "maxItems", "pattern")
SCALAR_KINDS = {"string": "string", "integer": "int", "boolean": "bool"}


@dataclass
class TypeRef:
    kind: str
    ref: str = ""
    item: "TypeRef | None" = None


@dataclass
class Field:
    name: str
    type: TypeRef
    required: bool
    default: object = None
    has_default: bool = False
    description: str = ""
    public: bool = False

    @property
    def nullable(self):
        return not self.required and not self.has_default


@dataclass
class EnumDef:
    name: str
    values: list
    fallback: str = ""
    description: str = ""
    value_descriptions: dict = field(default_factory=dict)


@dataclass
class ClassDef:
    name: str
    fields: list
    description: str = ""

    @property
    def ordered_fields(self):
        return [f for f in self.fields if f.required] + [f for f in self.fields if not f.required]


PUBLIC_FIELDS_DESCRIPTION = (
    "The fields of a report that can reach the public issue, taken from the x-public marking in the report schema."
)


@dataclass
class Constraint:
    owner: str
    field: str
    keyword: str
    value: object


@dataclass
class Model:
    enums: list = field(default_factory=list)
    classes: list = field(default_factory=list)
    constraints: list = field(default_factory=list)

    def public_report_fields(self):
        report = next(cls for cls in self.classes if cls.name == "Report")
        return [item.name for item in report.fields if item.public]


def load_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def load_model():
    schema = load_json(SCHEMA_PATH)
    defs = schema.get("$defs", {})
    model = Model()

    def parse_type(node, where):
        if "$ref" in node:
            name = node["$ref"].split("/")[-1]
            target = defs[name]
            if "enum" in target:
                return TypeRef("enum", name)
            return TypeRef("object", name)
        kind = node.get("type")
        if kind in SCALAR_KINDS:
            return TypeRef(SCALAR_KINDS[kind])
        if kind == "array":
            return TypeRef("list", item=parse_type(node["items"], where))
        if kind == "object":
            return TypeRef("map")
        raise SystemExit(f"unsupported schema type at {where}: {node}")

    def build_class(name, node):
        required = set(node.get("required", []))
        fields = []
        for prop, prop_node in node.get("properties", {}).items():
            field_type = parse_type(prop_node, f"{name}.{prop}")
            fields.append(
                Field(
                    name=prop,
                    type=field_type,
                    required=prop in required,
                    default=prop_node.get("default"),
                    has_default="default" in prop_node,
                    description=prop_node.get("description", ""),
                    public=prop_node.get("x-public", False) is True,
                )
            )
            for keyword in CONSTRAINT_KEYWORDS:
                if keyword in prop_node:
                    model.constraints.append(Constraint(name, prop, keyword, prop_node[keyword]))
        model.classes.append(ClassDef(name, fields, node.get("description", "")))

    build_class(schema["title"], schema)
    for name, node in defs.items():
        if "enum" in node:
            fallback = node.get("x-fallback", "")
            if fallback and fallback not in node["enum"]:
                raise SystemExit(f"{name}: x-fallback {fallback!r} is not one of its values")
            for value in node["enum"]:
                if not re.fullmatch(r"[a-z][A-Za-z0-9]*", value):
                    raise SystemExit(f"{name}: {value!r} is not a plain lower-case identifier")
            value_descriptions = dict(node.get("x-valueDescriptions", {}))
            unknown = set(value_descriptions) - set(node["enum"])
            if unknown:
                raise SystemExit(f"{name}: x-valueDescriptions names {sorted(unknown)}, which are not values")
            model.enums.append(
                EnumDef(name, list(node["enum"]), fallback, node.get("description", ""), value_descriptions)
            )
        elif node.get("type") == "object" and "properties" in node:
            build_class(name, node)
        else:
            raise SystemExit(f"unsupported definition {name}")
    return model


def flatten(node, prefix=()):
    for key, value in node.items():
        path = prefix + (key,)
        if isinstance(value, dict):
            yield from flatten(value, path)
        else:
            yield path, value


def load_wording(path):
    raw = load_json(path)
    entries = []
    for group in ("strings", "tips"):
        for key_path, template in flatten(raw[group]):
            parts = key_path if group == "strings" else ("tip",) + key_path
            entries.append(
                {
                    "group": group,
                    "path": key_path,
                    "parts": parts,
                    "template": template,
                    "placeholders": placeholders_of(template),
                }
            )
    return {
        "code": Path(path).name.split(".")[1],
        "locale": raw["locale"],
        "placeholders": raw.get("placeholders", {}),
        "entries": entries,
    }


def load_wordings():
    paths = wording_files()
    ordered = sorted(paths, key=lambda path: (path.name.split(".")[1] != "en", path.name))
    wordings = [load_wording(path) for path in ordered]
    if not wordings or wordings[0]["code"] != "en":
        raise SystemExit("contract/strings/sheet.en.json is required")
    base = wordings[0]
    for wording in wordings[1:]:
        wording["placeholders"] = base["placeholders"]
        by_key = {tuple(entry["parts"]): entry for entry in wording["entries"]}
        if set(by_key) != {tuple(entry["parts"]) for entry in base["entries"]}:
            raise SystemExit(f"{wording['code']}: keys differ from en (run the wording lint)")
        wording["entries"] = [by_key[tuple(entry["parts"])] for entry in base["entries"]]
    return wordings


PLACEHOLDER = re.compile(r"\{([A-Za-z0-9_]+)\}")


def placeholders_of(template):
    seen = []
    for match in PLACEHOLDER.finditer(template):
        if match.group(1) not in seen:
            seen.append(match.group(1))
    return seen


def wording_files():
    return sorted(STRINGS_DIR.glob("sheet.*.json"))
