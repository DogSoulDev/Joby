"""Where each gathering profession finds what: spawn counts by zone, worked out once."""
from collections import Counter

MAX_ZONES = 5


def best_zones(counts, closed=()):
    """{zone: spawns} as a flat [zone, spawns, ...] list, the richest first."""
    ranked = sorted((entry for entry in counts.items() if entry[0] not in closed),
                    key=lambda entry: (-entry[1], entry[0]))
    return [value for entry in ranked[:MAX_ZONES] for value in entry]


def median_levels(spawns):
    """{zone: {level: spawns}} -> {zone: the level half of the creatures do not exceed}."""
    medians = {}
    for zone, levels in spawns.items():
        left = sum(levels.values()) / 2
        for level in sorted(levels):
            left -= levels[level]
            if left <= 0:
                medians[zone] = level
                break
    return medians


def skinning(creatures, closed=()):
    """`creatures` is [(level, leather item, {zone: spawns})]; returns ({level: entry}, medians)."""
    items, zones, spawns = {}, {}, {}
    for level, item, places in creatures:
        items.setdefault(level, Counter())[item] += sum(places.values())
        zones.setdefault(level, Counter()).update(places)
        for zone, count in places.items():
            spawns.setdefault(zone, Counter())[level] += count
    levels = {}
    for level, found in items.items():
        places = best_zones(zones[level], closed)
        if places:
            item = min(found, key=lambda key: (-found[key], key))
            levels[level] = {"i": item, "z": places}
    return levels, {zone: level for zone, level in median_levels(spawns).items() if zone not in closed}
