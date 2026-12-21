"""Generate points_data.lua: the pool of points of interest of each subarea of the Cyclopedia Map.

The game draws the points of a character from a fixed list of positions. That list is not published, so this one is
made from the server map: tiles that can be walked to, outside houses, on the ground floor and near it (sewers and
upper floors of buildings). Only the subareas that can be discovered are listed: the others do not count for the area.

A subarea of the list that the server map does not have (or has only a few loose tiles of) gets no points and does not
count either; without this its area could never be completed.

Usage (run by hand after the server map changes, after gerar_mapa_canary.py; needs numpy and scipy):
  python gerar_pontos_canary.py <assets folder> <canary folder> [map.otbm]
"""
import os
import random
import re
import sys

import numpy as np

from gerar_mapa_canary import ORIGIN, SIZE, SURFACE, build_grid, item_rules, read_map

POOL = 60  # positions kept for each subarea
MIN_POOL = 20  # with fewer positions than this the subarea is not in the server map
FLOORS = range(5, 9)  # two floors up and one down; the others only when these have too little room
ENOUGH = 200  # tiles
MAINLAND = 400  # tiles of a piece of ground floor that is taken as reachable by itself

# Discoverable subareas by main area: TibiaWiki BR (page of 2026-08-20) and Fandom, which agree on the numbers.
DISCOVERABLE = {
    1: "Ab'Dendriel City, Ab'Dendriel Surroundings, Draconia, Elvenbane",
    3: "Carlin City, Ghostlands, Carlin Surroundings, Fields of Glory, Folda, Vega, Senja, Isle of the Kings, "
       "Ice Islands",
    7: "Edron Castle, Edron Orc Lands, Edron Surroundings, Cormaya, Stonehome, Grimvale, Edron Goblin Den, "
       "Edron Troll Den, Cyclopolis, Edron Hero Fortress, Edron Dragon Lair, Azzilon Castle",
    9: "Fae Village, Feyrist Meadows, Candia",
    23: "Svargrond City, Svargrond Surroundings, Tyrsung, Helheim, Inukaya, Grimlund, Nibelor, Formorgar Glacier, "
        "Bittermor, Krimhorn, Ragnir, Okolnir",
    14: "Kazordoon City, Kazordoon Surroundings, Femor Hills, Rorc Plains, Orc Lands, Ulderek's Rock, "
        "Kazordoon Troll Den, Horned Fox Lair",
    355: "Issavi, Nykri Delta, Central Steppe, Southern Steppe, Green Belt, Kilmaresh Mountains, Rascacoon, "
         "The Wreckoning",
    16: "Ogre Village, Krailos Steppe, Krailos Mines, Krailos Ruins",
    434: "Silvertides, Moonfall, Murmuring Wilderness, Silent Waters, Fading Isles, Emerald Gardens, "
         "Sparkling Lagoon, Stardance Mountains, Salgadora, Thalassara Surroundings, Moonstone Crater",
    4: "Darashia City, Northern Darama Desert, Lion's Rock, Daramian Minotaur Pyramid, Drefia",
    20: "Rathleton City, Oramond Marshes, Rathleton Slum, Oramond Minotaur Camp, Rathleton Workshops, "
        "Oramond Mountain Hideout",
    22: "Lower Roshamuul, Upper Roshamuul, Roshamuul Mountains, Ingol, Isle of Ada - Bastion, "
        "Isle of Ada - Outskirts, Isle of Ada - Adaean Mines",
    11: "Gray Beach, Hive Pools, Hive Pyramids",
    2: "Ankrahmun City, Southern Darama Desert, Kha'zeel Dragon Lairs, Southern Terramite Tunnels, "
       "Ankrahmun Pharaoh Tombs, Cobra Bastion",
    24: "Thais City, Thais Surroundings, Mount Sternum, Thais Trolls' Cave, Fibula, Greenshore, Targuna, Aragonia",
    19: "Port Hope City, Port Hope Surroundings, Banuta, Forbidden Lands of Tiquanda, Asura Palace, Chor, "
        "Medusa Tower, Kha'zeel Mountains, Oskayaat",
    17: "Liberty Bay City, Liberty Bay Surroundings, Vandura Quara Caves, Vandura Cultist Hideout, Laguna Islands, "
        "Treasure Island, Nargor, Calassa, Talahu, Malada, Ramoa, Hellgorge, Kharos, Goroma, Meriana, Bounac",
    25: "Venore City, Venore Surroundings, Shadowthorn, Venore Southern Swamp, Green Claw Swamp, Jakundaf Desert, "
        "Plains of Havoc, Dark Cathedral, Outlaw Camp, Gloom Caverns, Amazon Camp, Black Knight Villa, "
        "Venore Dragon Lair",
    27: "Yalahar Centre, Yalahar Foreigner Quarter, Yalahar Arena Quarter, Yalahar Alchemist Quarter, "
        "Yalahar Cemetery Quarter, Yalahar Magician Quarter, Yalahar Sunken Quarter, Yalahar Factory Quarter, "
        "Yalahar Trade Quarter, Isle of Evil, Mistrock, Fenrock",
    8: "Zao Steppe, Vengoth, Zzaion, Falcon Bastion, Dragonblaze Peaks, Zao Orc Fortress, Muggy Plains, "
       "Spirittrails, Corrupted Gardens, Razachai, Emperor's Castle, Chazorai",
}
# in the map only behind quest teleports or boats of scripts, so the search by stairs does not reach them
BY_QUEST = {"Chazorai", "Calassa", "Medusa Tower"}


def read_subareas(canary):
    text = open(os.path.join(canary, "data/modules/scripts/cyclopedia_map/areas_data.lua"), encoding="utf-8").read()
    found = {}
    for ident, name, parent in re.findall(r'\[(\d+)\] = \{ name = "([^"]+)", parent = (\d+), rects', text):
        found[(int(parent), name)] = int(ident)
    return found


def reachable_tiles(walk, changes, teleports):
    """tiles reached from the ground floor by stairs, and the same with the teleports of the map"""
    from scipy import ndimage

    labels, sizes, offset = [], [np.zeros(1, int)], 0
    for z in range(16):
        marks, count = ndimage.label(walk[z], np.ones((3, 3), int))
        sizes.append(np.bincount(marks.ravel(), minlength=count + 1)[1:])
        labels.append(np.where(marks > 0, marks + offset, 0).astype(np.int32))
        offset += count
    size = np.concatenate(sizes)

    def piece(x, y, z):
        x, y = x - ORIGIN, y - ORIGIN
        if not (0 <= z < 16 and 1 <= x < SIZE - 1 and 1 <= y < SIZE - 1):
            return 0
        if labels[z][y, x]:
            return int(labels[z][y, x])
        near = labels[z][y - 1:y + 2, x - 1:x + 2]
        near = near[near > 0]
        return int(near[0]) if near.size else 0

    def spread(links):
        seen = np.zeros(offset + 1, bool)
        todo = [int(c) for c in np.unique(labels[SURFACE]) if c and size[c] >= MAINLAND]
        seen[todo] = True
        while todo:
            for other in links.get(todo.pop(), ()):
                if not seen[other]:
                    seen[other] = True
                    todo.append(other)
        return np.stack([seen[labels[z]] & walk[z] for z in range(16)])

    links = {}
    for x, y, z, step in changes:
        a, b = piece(x, y, z), piece(x, y, z + step)
        if a and b:
            links.setdefault(a, set()).add(b)
            links.setdefault(b, set()).add(a)
    by_stairs = spread(links)
    for x, y, z, target in teleports:
        a, b = piece(x, y, z), piece(*target)
        if a and b:
            links.setdefault(a, set()).add(b)
    return by_stairs, spread(links)


def pick(shape, tiles, rng):
    """up to POOL positions of the subarea, spread over it"""
    near = [(int(x) + ORIGIN, int(y) + ORIGIN, z) for z in FLOORS for y, x in np.argwhere(shape & tiles[z])]
    if len(near) < ENOUGH:
        near = [(int(x) + ORIGIN, int(y) + ORIGIN, z) for z in range(16) for y, x in np.argwhere(shape & tiles[z])]
    rng.shuffle(near)
    distance = max(1, int((len(near) / POOL) ** 0.5))
    while True:
        chosen = []
        for x, y, z in near:
            if all(z != c or max(abs(x - a), abs(y - b)) >= distance for a, b, c in chosen):
                chosen.append((x, y, z))
                if len(chosen) == POOL:
                    break
        if len(chosen) >= min(POOL, len(near)) or distance == 1:
            return chosen
        distance -= 1


def main():
    assets, canary = sys.argv[1], sys.argv[2]
    otbm = sys.argv[3] if len(sys.argv) > 3 else os.path.join(canary, "data-otservbr-global/world/otservbr.otbm")
    grid = build_grid(assets)
    walk, changes, teleports, houses = read_map(otbm, *item_rules(assets, canary))
    ids = read_subareas(canary)
    by_stairs, by_teleport = reachable_tiles(walk, changes, teleports)
    # neither the stairs themselves nor the teleports take a point
    for x, y, z in [c[:3] for c in changes] + [t[:3] for t in teleports]:
        if 0 <= x - ORIGIN < SIZE and 0 <= y - ORIGIN < SIZE:
            houses[z, y - ORIGIN, x - ORIGIN] = True
    layers = [by_stairs & ~houses, by_teleport & ~houses, walk & ~houses]

    lines = [
        "-- GENERATED from the server map (otclient tests/lua/fase3b_mapa/gerar_pontos_canary.py). Do not edit by hand.",
        "-- Subareas that can be discovered and the positions where their points of interest may appear: \"x,y,z;...\".",
        "CyclopediaMapPoints = {",
    ]
    rng = random.Random(1540)
    missing, total = [], 0
    for area, names in DISCOVERABLE.items():
        for name in names.split(", "):
            ident = ids[(area, name)]  # a wrong name stops the script
            shape = grid == ident
            for layer in layers[:3 if name in BY_QUEST else 2]:
                points = pick(shape, layer, rng)
                if len(points) >= MIN_POOL:
                    break
            if len(points) < MIN_POOL:
                missing.append("%s (%d)" % (name, len(points)))
                continue
            total += 1
            text = ";".join("%d,%d,%d" % p for p in points)
            lines.append('\t[%d] = "%s", -- %s' % (ident, text, name))
    lines.append("}")
    if missing:
        lines.insert(2, "-- Not in the server map, so they do not count for their areas: %s." % ", ".join(missing))
    out = os.path.join(canary, "data/modules/scripts/cyclopedia_map/points_data.lua")
    open(out, "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
    print("subareas:", total, "missing:", missing, os.path.getsize(out) // 1024, "KB")


if __name__ == "__main__":
    main()
