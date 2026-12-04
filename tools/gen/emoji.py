from model import PROTOCOL_PATH, load_json

EMOJI = load_json(PROTOCOL_PATH)["emoji"]
ASTRAL_START = EMOJI["astralStart"]
VARIATION_SELECTOR = EMOJI["variationSelector"]
ZERO_WIDTH_JOINER = EMOJI["zeroWidthJoiner"]
KEYCAP_MARK = EMOJI["keycapMark"]
SYMBOL_RANGES = list(zip(EMOJI["symbolRanges"][0::2], EMOJI["symbolRanges"][1::2]))
DEFAULT_RANGES = list(zip(EMOJI["defaultRanges"][0::2], EMOJI["defaultRanges"][1::2]))
KEYCAP_BASES = EMOJI["keycapBases"]


def in_ranges(code_point, ranges):
    return any(low <= code_point <= high for low, high in ranges)


def is_emoji_code_point(code_point, next_code_point):
    if code_point >= ASTRAL_START:
        return True
    if in_ranges(code_point, DEFAULT_RANGES):
        return True
    return in_ranges(code_point, SYMBOL_RANGES) and next_code_point == VARIATION_SELECTOR


def starts_with_emoji(text):
    code_points = [ord(char) for char in text]
    if not code_points:
        return False
    following = code_points[1] if len(code_points) > 1 else None
    return is_emoji_code_point(code_points[0], following)


def contains_emoji(text):
    code_points = [ord(char) for char in text]
    for index, code_point in enumerate(code_points):
        if code_point in (VARIATION_SELECTOR, ZERO_WIDTH_JOINER):
            return True
        following = code_points[index + 1] if index + 1 < len(code_points) else None
        if is_emoji_code_point(code_point, following):
            return True
    return False


def is_keycap(code_points):
    if not code_points or chr(code_points[0]) not in KEYCAP_BASES:
        return False
    rest = code_points[1:]
    if rest[:1] == [VARIATION_SELECTOR]:
        rest = rest[1:]
    return rest[:1] == [KEYCAP_MARK]


def is_emoji_part(code_point):
    return (
        code_point >= ASTRAL_START
        or in_ranges(code_point, DEFAULT_RANGES)
        or in_ranges(code_point, SYMBOL_RANGES)
        or code_point in (VARIATION_SELECTOR, ZERO_WIDTH_JOINER, KEYCAP_MARK)
    )


def is_emoji_token(token):
    code_points = [ord(char) for char in token]
    if not code_points:
        return False
    if is_keycap(code_points):
        return all(is_emoji_part(point) for point in code_points[1:])
    return starts_with_emoji(token) and all(is_emoji_part(point) for point in code_points)


def split_leading_emoji(text):
    space = text.find(" ")
    if space <= 0:
        return {"emoji": "", "text": text}
    token = text[:space]
    if not is_emoji_token(token):
        return {"emoji": "", "text": text}
    return {"emoji": token, "text": text[space + 1 :]}
