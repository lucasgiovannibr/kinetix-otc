"""Generate the Canary data of the Cyclopedia Map that depends on the shape of the subareas.

  grid_data.lua      the subarea of each tile, from the official subarea-*.bmp.lzma pictures (one pixel per tile)
  passages_data.lua  the caves and teleports of the server map that link one subarea to another

Usage (run by hand after the client assets or the server map change; needs numpy and scipy):
  python gerar_mapa_canary.py <assets folder> <canary folder> [map.otbm]
"""
import glob
import lzma
import os
import re
import struct
import sys

import numpy as np

ORIGIN, SIZE = 30976, 4096  # square of the world that is looked at
SURFACE = 7


def varint(d, i):
    v = s = 0
    while True:
        b = d[i]
        i += 1
        v |= (b & 127) << s
        s += 7
        if b < 128:
            return v, i


def fields(d, i, last):
    while i < last:
        k, i = varint(d, i)
        f, w = k >> 3, k & 7
        if w == 0:
            v, i = varint(d, i)
            yield f, v, None
        elif w == 2:
            n, i = varint(d, i)
            yield f, i, i + n
            i += n
        else:
            i += 4 if w == 5 else 8


# subarea pictures ---------------------------------------------------------------------------------------------------

def subarea_images(assets):
    d = open(glob.glob(os.path.join(assets, "map-*.dat"))[0], "rb").read()
    for f, a, b in fields(d, 0, len(d)):
        if f != 3:
            continue
        img = {"kind": 0}
        for g, x, y in fields(d, a, b):
            if g == 1:
                img["kind"] = x
            elif g == 2:
                p = {1: 0, 2: 0, 3: 0}
                for h, v, _ in fields(d, x, y):
                    p[h] = v
                img["pos"] = (p[1], p[2], p[3])
            elif g == 3:
                img["file"] = d[x:y].decode()
            elif g == 6:
                img["area"] = x
        if img["kind"] == 0 and "pos" in img and "area" in img:
            yield img


def read_mask(path):
    raw = open(path, "rb").read()[32:]  # 32 bytes of header before the LZMA stream
    # the size field of the stream is not the one of the picture: it is declared as unknown
    bmp = lzma.LZMADecompressor(lzma.FORMAT_ALONE).decompress(raw[:5] + b"\xff" * 8 + raw[13:])
    start, = struct.unpack_from("<I", bmp, 10)
    w, h = struct.unpack_from("<ii", bmp, 18)
    px = np.frombuffer(bmp, np.uint8, w * h * 4, start).reshape(h, w, 4)
    return px[::-1, :, 3] > 0


def build_grid(assets):
    grid = np.zeros((SIZE, SIZE), np.uint16)
    size = np.full((SIZE, SIZE), 1 << 30, np.int64)
    for img in subarea_images(assets):
        mask = read_mask(os.path.join(assets, img["file"]))
        x, y = img["pos"][0] - ORIGIN, img["pos"][1] - ORIGIN
        h, w = mask.shape
        # same rule as the client: the smallest picture wins when two contain the tile
        win = mask & (size[y:y + h, x:x + w] > w * h)
        grid[y:y + h, x:x + w][win] = img["area"]
        size[y:y + h, x:x + w][win] = w * h
    return grid


def write_grid(grid, out):
    lines = [
        "-- GENERATED from the official 15.40 subarea pictures (otclient tests/lua/fase3b_mapa/gerar_mapa_canary.py).",
        "-- Do not edit by hand. Subarea of each tile of the map, as runs: [y] = \"x,width,subarea;...\".",
        "-- The pictures have one floor only: the same shape is used for every floor.",
        "CyclopediaMapGrid = {",
    ]
    runs = 0
    for y in range(SIZE):
        row = grid[y]
        if not row.any():
            continue
        cuts = np.flatnonzero(np.diff(row)) + 1
        begin = np.concatenate(([0], cuts))
        end = np.concatenate((cuts, [SIZE]))
        parts = ["%d,%d,%d" % (b + ORIGIN, e - b, row[b]) for b, e in zip(begin, end) if row[b]]
        runs += len(parts)
        # chunks of at most 120 columns
        text, line = [], ""
        for p in parts:
            if len(line) + len(p) > 100:
                text.append(line)
                line = ""
            line += p + ";"
        text.append(line)
        if len(text) == 1:
            lines.append('\t[%d] = "%s",' % (y + ORIGIN, text[0]))
        else:
            lines.append('\t[%d] = "%s"' % (y + ORIGIN, text[0]))
            for i, t in enumerate(text[1:]):
                lines.append('\t\t.. "%s"%s' % (t, "," if i == len(text) - 2 else ""))
    lines.append("}")
    open(out, "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
    print("grid:", runs, "runs", os.path.getsize(out) // 1024, "KB")


# server map ---------------------------------------------------------------------------------------------------------

def item_rules(assets, canary):
    """unpassable ids, floor change by id (+1 goes down, -1 goes up)"""
    d = open(glob.glob(os.path.join(assets, "appearances-*.dat"))[0], "rb").read()
    blocked = set()
    for f, a, b in fields(d, 0, len(d)):
        if f != 1:
            continue
        ident, unpass, unmove = 0, False, False
        for g, x, y in fields(d, a, b):
            if g == 1:
                ident = x
            elif g == 3:
                for h, _, _ in fields(d, x, y):
                    unpass = unpass or h == 13
                    unmove = unmove or h == 14
        if unpass and unmove:
            blocked.add(ident)

    change = {}
    xml = open(os.path.join(canary, "data/items/items.xml"), encoding="utf-8", errors="replace").read()
    for attrs, _, body in re.findall(r"<item ([^>]*?)(/>|>(.*?)</item>)", xml, re.S):
        one = re.search(r'\bid="(\d+)"', attrs)
        first, last = re.search(r'fromid="(\d+)"', attrs), re.search(r'toid="(\d+)"', attrs)
        if one:
            ids = [int(one.group(1))]
        elif first and last:
            ids = range(int(first.group(1)), int(last.group(1)) + 1)
        else:
            continue
        name = (re.search(r'name="([^"]*)"', attrs) or [None, ""])[1].lower()
        floor = re.search(r'key="floorchange" value="(\w+)"', body or "")
        step = 0
        if floor:
            step = 1 if floor.group(1) == "down" else -1
        elif name in ("ladder", "rope spot") or "ladder" in name.split():
            step = -1
        elif name in ("sewer grate", "trapdoor", "open trapdoor", "hole", "well", "a hole"):
            step = 1
        for i in ids:
            if step:
                change[i] = step
            if "door" in name.split() or step:
                blocked.discard(i)  # doors open; ladders and grates are used from the side
    return blocked, change


def read_map(path, blocked, change):
    """walkable tiles by floor, floor changes [(x, y, z, step)], teleports [(x, y, z, destination)],
    house tiles by floor"""
    data = open(path, "rb").read()
    walk = np.zeros((16, SIZE, SIZE), bool)
    houses = np.zeros((16, SIZE, SIZE), bool)
    changes, teleports = [], []
    token = re.compile(rb"\xfd.|\xfe.|\xff", re.S)
    unescape = re.compile(rb"\xfd(.)", re.S)

    def props(begin, end):
        piece = data[begin:end]
        return unescape.sub(lambda m: m.group(1), piece) if b"\xfd" in piece else piece

    base = (0, 0, 0)
    tile = None  # [x, y, z, has ground, blocked]

    def use_item(ident):
        if ident in blocked:
            tile[4] = True
        step = change.get(ident)
        if step:
            changes.append((tile[0], tile[1], tile[2], step))

    def close_tile():
        x, y, z, ground, stop = tile
        if ground and not stop and 0 <= x - ORIGIN < SIZE and 0 <= y - ORIGIN < SIZE:
            walk[z, y - ORIGIN, x - ORIGIN] = True

    def node(kind, begin, end):
        nonlocal base, tile
        if kind == 4:
            if tile:
                close_tile()
                tile = None
            base = struct.unpack_from("<HHB", props(begin, end))
        elif kind in (5, 14):
            if tile:
                close_tile()
            p = props(begin, end)
            tile = [base[0] + p[0], base[1] + p[1], base[2], False, False]
            hx, hy = tile[0] - ORIGIN, tile[1] - ORIGIN
            if kind == 14 and 0 <= hx < SIZE and 0 <= hy < SIZE:
                houses[tile[2], hy, hx] = True
            i = 6 if kind == 14 else 2
            while i < len(p):
                if p[i] == 3:
                    i += 5
                elif p[i] == 9:
                    tile[3] = True
                    use_item(struct.unpack_from("<H", p, i + 1)[0])
                    i += 3
                else:
                    break
        elif kind == 6 and tile:
            p = props(begin, end)
            use_item(struct.unpack_from("<H", p)[0])
            tile[3] = True
            i = 2
            while i < len(p):
                a = p[i]
                i += 1
                if a == 8:
                    teleports.append((tile[0], tile[1], tile[2], struct.unpack_from("<HHB", p, i)))
                    break
                if a in (4, 5, 10, 22):
                    i += 2
                elif a in (12, 14, 15):
                    i += 1
                elif a in (6, 7):
                    i += 2 + struct.unpack_from("<H", p, i)[0]
                else:
                    break

    kind, begin = None, 0
    for m in token.finditer(data, 4):
        t = data[m.start()]
        if t == 0xFD:
            continue
        if kind is not None:
            node(kind, begin, m.start())
            kind = None
        if t == 0xFE:
            kind, begin = data[m.start() + 1], m.end()
    if tile:
        close_tile()
    return walk, changes, teleports, houses


def build_passages(grid, walk, changes, teleports):
    from scipy import ndimage

    labels, offset = {}, 0
    for z in range(SURFACE + 1, 16):
        marks, count = ndimage.label(walk[z], np.ones((3, 3), int))
        labels[z] = np.where(marks > 0, marks + offset, 0)
        offset += count
    parent = list(range(offset + 1))

    def root(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    def cave(x, y, z):
        """cave of the tile or of one next to it"""
        if z not in labels:
            return 0
        x, y = x - ORIGIN, y - ORIGIN
        if not (1 <= x < SIZE - 1 and 1 <= y < SIZE - 1):
            return 0
        centre = labels[z][y, x]
        if centre:
            return root(centre)
        near = labels[z][y - 1:y + 2, x - 1:x + 2]
        near = near[near > 0]
        return root(int(near[0])) if near.size else 0

    entrances = []  # (x, y, cave)
    for x, y, z, step in changes:
        if z > SURFACE:
            a, b = cave(x, y, z), cave(x, y, z + step)
            if a and b:
                parent[a] = b
            elif a and z + step == SURFACE:
                entrances.append((x, y, a))
        elif z == SURFACE and step > 0:
            b = cave(x, y, z + 1)
            if b:
                entrances.append((x, y, b))

    def subarea(x, y):
        x, y = x - ORIGIN, y - ORIGIN
        return int(grid[y, x]) if 0 <= x < SIZE and 0 <= y < SIZE else 0

    reached = {}
    for x, y, c in entrances:
        if subarea(x, y):
            reached.setdefault(root(c), set()).add(subarea(x, y))

    passages = {}
    def add(x, y, targets):
        own = subarea(x, y)
        targets = frozenset(t for t in targets if t and t != own)
        if not own or not targets:
            return
        # the two sides of a stair and the stairs side by side are one passage
        for dx in range(-4, 5):
            for dy in range(-4, 5):
                if passages.get((x + dx, y + dy)) == targets:
                    return
        passages[(x, y)] = targets

    for x, y, c in entrances:
        add(x, y, reached.get(root(c), ()))
    for x, y, z, (tx, ty, tz) in teleports:
        if z == SURFACE:
            c = cave(tx, ty, tz)
            add(x, y, reached.get(c, ()) if c else ({subarea(tx, ty)} if tz <= SURFACE else ()))
    return passages


def write_passages(passages, out):
    lines = [
        "-- GENERATED from the server map (otclient tests/lua/fase3b_mapa/gerar_mapa_canary.py). Do not edit by hand.",
        "-- Entrances on the surface that lead to another subarea: { x, y, z, subarea, ... }.",
        "CyclopediaMapPassages = {",
    ]
    for (x, y), targets in sorted(passages.items()):
        line = "\t{ %d, %d, %d" % (x, y, SURFACE)
        for t in sorted(targets):
            line += ", %d" % t
        lines.append(line + " },")
    lines.append("}")
    open(out, "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
    print("passages:", len(passages), "largest:", max(map(len, passages.values()), default=0))


def main():
    assets, canary = sys.argv[1], sys.argv[2]
    otbm = sys.argv[3] if len(sys.argv) > 3 else os.path.join(canary, "data-otservbr-global/world/otservbr.otbm")
    out = os.path.join(canary, "data/modules/scripts/cyclopedia_map")
    grid = build_grid(assets)
    write_grid(grid, os.path.join(out, "grid_data.lua"))
    walk, changes, teleports, _ = read_map(otbm, *item_rules(assets, canary))
    print("tiles:", int(walk.sum()), "floor changes:", len(changes), "teleports:", len(teleports))
    write_passages(build_passages(grid, walk, changes, teleports), os.path.join(out, "passages_data.lua"))


if __name__ == "__main__":
    main()
