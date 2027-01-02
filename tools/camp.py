"""Turns the client's description of a camp feature into plain text.

The client writes them as templates: `$s1` is a value of the spell, `$123d` the duration of
spell 123 and `$?$PL<24[a]?$PL<38[b][c]` a text that depends on the player's level.
"""
import re

CONDITIONAL = re.compile(r"\$\?\$PL[<>]\d+\[[^\]]*\](?:\?\$PL[<>]\d+\[[^\]]*\])*(?:\[[^\]]*\])?")
BRANCH = re.compile(r"(?:\$\?|\?)\$PL([<>])(\d+)\[([^\]]*)\]")
VALUE = re.compile(r"\$(\d*)s(\d)")
DURATION = re.compile(r"\$(\d*)d")
PLURAL = re.compile(r"(\d+)(\s*)\$l([^:;]*):([^;]*);")


def duration(milliseconds):
    seconds = milliseconds // 1000
    for size, unit in ((3600, "h"), (60, "min")):
        if seconds >= size and seconds % size == 0:
            return "%d %s" % (seconds // size, unit)
    return "%d s" % seconds


def _branch(match, level):
    block = match.group(0)
    for sign, limit, text in BRANCH.findall(block):
        if level < int(limit) if sign == "<" else level > int(limit):
            return text
    # What is left after the conditional branches is the "otherwise" text.
    rest = BRANCH.sub("", block)
    return rest[1:-1] if rest else ""


def render(template, spell, values, durations, shared=None):
    """A string, or [level, text, level, text...] when it changes with the player's level.

    `values` is {spell: {effect index: value}}, `durations` {spell: milliseconds} and `shared`
    the spell whose cooldown all features share: that sentence is said once, elsewhere.
    Returns None when something in the template is not understood.
    """
    # Blizzard's Spanish text for the fishing hut has a stray English word.
    text = " ".join(template.split()).replace("pesca Places que", "pesca que")
    if shared:
        text = re.sub(r"[^.]*\$%dd[^.]*\.?" % shared, "", text)
    levels = {1}
    for sign, limit, _ in BRANCH.findall(text):
        levels.add(int(limit) if sign == "<" else int(limit) + 1)
    result = []
    for level in sorted(levels):
        try:
            resolved = CONDITIONAL.sub(lambda match: _branch(match, level), text)
            resolved = VALUE.sub(lambda m: str(abs(int(values[int(m[1] or spell)][int(m[2]) - 1]))), resolved)
            resolved = DURATION.sub(lambda m: duration(durations[int(m[1] or spell)]), resolved)
        except KeyError:
            return None
        resolved = PLURAL.sub(lambda m: m[1] + m[2] + (m[3] if m[1] == "1" else m[4]), resolved)
        resolved = " ".join(resolved.split()).replace(" .", ".")
        if "$" in resolved:
            return None
        if not result or result[-1] != resolved:
            result += [level, resolved]
    return result[1] if len(result) == 2 else result
