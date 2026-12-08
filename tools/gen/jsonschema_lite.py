SUPPORTED = {
    "$schema",
    "$id",
    "$defs",
    "$ref",
    "title",
    "description",
    "default",
    "type",
    "enum",
    "const",
    "required",
    "properties",
    "additionalProperties",
    "items",
    "oneOf",
    "minItems",
    "minimum",
    "maximum",
    "minLength",
}

PYTHON_TYPES = {"object": dict, "array": list, "string": str, "boolean": bool}


def is_type(value, name):
    if name == "integer":
        return isinstance(value, int) and not isinstance(value, bool)
    if name not in PYTHON_TYPES:
        raise ValueError(f"unsupported type {name!r}")
    return isinstance(value, PYTHON_TYPES[name])


def resolve(root, reference):
    if not reference.startswith("#/"):
        raise ValueError(f"unsupported reference {reference!r}")
    node = root
    for part in reference[2:].split("/"):
        node = node[part]
    return node


def same(left, right):
    return type(left) is type(right) and left == right


def validate(value, schema, root=None, path="$"):
    root = schema if root is None else root
    unsupported = sorted(set(schema) - SUPPORTED)
    if unsupported:
        raise ValueError(f"{path}: the schema uses keywords this checker does not support: {unsupported}")
    if "$ref" in schema:
        return validate(value, resolve(root, schema["$ref"]), root, path)

    errors = []
    if "type" in schema and not is_type(value, schema["type"]):
        return [f"{path}: expected {schema['type']}"]
    if "const" in schema and not same(value, schema["const"]):
        errors.append(f"{path}: expected {schema['const']!r}")
    if "enum" in schema and not any(same(value, option) for option in schema["enum"]):
        errors.append(f"{path}: {value!r} is not one of {schema['enum']}")

    if isinstance(value, str) and "minLength" in schema and len(value) < schema["minLength"]:
        errors.append(f"{path}: shorter than {schema['minLength']}")
    if is_type(value, "integer") and "minimum" in schema and value < schema["minimum"]:
        errors.append(f"{path}: below {schema['minimum']}")
    if is_type(value, "integer") and "maximum" in schema and value > schema["maximum"]:
        errors.append(f"{path}: above {schema['maximum']}")

    if isinstance(value, dict):
        for name in schema.get("required", []):
            if name not in value:
                errors.append(f"{path}: missing {name!r}")
        properties = schema.get("properties", {})
        extra = schema.get("additionalProperties", True)
        for name, item in value.items():
            if name in properties:
                errors.extend(validate(item, properties[name], root, f"{path}.{name}"))
            elif extra is False:
                errors.append(f"{path}: unknown key {name!r}")
            elif isinstance(extra, dict):
                errors.extend(validate(item, extra, root, f"{path}.{name}"))

    if isinstance(value, list):
        if "minItems" in schema and len(value) < schema["minItems"]:
            errors.append(f"{path}: fewer than {schema['minItems']} items")
        if "items" in schema:
            for index, item in enumerate(value):
                errors.extend(validate(item, schema["items"], root, f"{path}[{index}]"))

    if "oneOf" in schema:
        results = [validate(value, option, root, path) for option in schema["oneOf"]]
        matching = [result for result in results if not result]
        if not matching:
            closest = min(results, key=len)
            errors.append(f"{path}: matches none of the alternatives; closest: {'; '.join(closest)}")
        elif len(matching) > 1:
            errors.append(f"{path}: matches more than one alternative")
    return errors
