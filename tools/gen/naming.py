import re


def words(name):
    spaced = re.sub(r"(?<=[a-z0-9])(?=[A-Z])", " ", name)
    return [word for word in re.split(r"[\s_\-.]+", spaced) if word]


def all_words(parts):
    return [word for part in parts for word in words(part)]


def lower_camel(*parts):
    parts_ = all_words(parts)
    return parts_[0].lower() + "".join(word[:1].upper() + word[1:].lower() for word in parts_[1:])


def pascal(*parts):
    return "".join(word[:1].upper() + word[1:].lower() for word in all_words(parts))


def upper_snake(*parts):
    return "_".join(word.upper() for word in all_words(parts))


def snake(*parts):
    return "_".join(word.lower() for word in all_words(parts))
