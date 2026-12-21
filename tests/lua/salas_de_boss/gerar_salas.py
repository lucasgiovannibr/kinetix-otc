"""Generate the boss rooms of the Make Believe Quest as a separate Canary map (world/custom/make-believe.otbm).

The rooms are not in the maps that come with the client, so their size and outline are ours; the pieces (floors, walls,
lever slab, plates, pedestals, cannon pits) are the ones seen in pictures of the fights. ASSUMED(15.30): size and distances.
The area is empty in the server map and stays out of the place of Thalassara (x 33900 to 34245).

Usage (run by hand):
  python gerar_salas.py <output folder>
"""
import os
import random
import struct
import sys

NAME = "make-believe"

# items --------------------------------------------------------------------------------------------------------------
CLOUD, GLASS, MARBLE, BLACK = 53873, (53874, 53875, 53876, 53877, 53878), 409, 410
CLOUD_VOID, ROCK_VOID = 54558, 53854  # not walkable
CRATER, SLABS = (28318, 28319, 28320, 28321, 28322, 28323), (28284, 28285, 28286, 28287, 28288, 28289)
# horizontal, vertical, corner, pole
CLOUD_WALL = ((53911, 53912, 53913), (53923, 53924, 53925), 53935, 53941)
ROCK_WALL = ((54162, 54163, 54164), (54165, 54166, 54167), 54168, 54171)
GOLD_S, GOLD_N, GOLD_E, GOLD_W = 53897, 53898, 53899, 53900
LEVER_FLOOR, LEVER_BASE, LEVER = 429, 2342, 8911
TROUGH = {(-1, -1): 19954, (0, -1): 19946, (1, -1): 19955, (-1, 0): 19948, (1, 0): 19949, (-1, 1): 19957, (0, 1): 19947, (1, 1): 19956}
PLATE = (53823, 53824, 53825, 53826, 53827, 53828, 53829, 53830, 53831)
PEDESTAL = {"knight": 54390, "paladin": 54391, "sorcerer": 54392, "druid": 54393, "monk": 54394}
TANK, WAY_OUT, PORTAL, CRYSTALS = 53842, 37000, 34111, (53593, 53594, 53595, 53596)

# places, shared with the lever scripts of the server ------------------------------------------------------------------
LOBBY = (34328, 32326, 4)
LEVER_ROOM = {"mimar haffar": (34328, 32360, 10), "maior domus": (34328, 32390, 4), "phosphorus": (34328, 32420, 4)}
ARENA = {
    "mimar haffar": (34400, 32340, 10), "mimar upper": (34450, 32340, 9),
    "maior domus": (34400, 32390, 4),
    "phosphorus 1": (34400, 32440, 4), "phosphorus 2": (34440, 32440, 4), "phosphorus 3": (34480, 32440, 4),
}
FANATICS = (34328, 32452, 4)
ORNAMENT = 28290
PROTECTION_ZONE = 1


def beside_lever(boss):
    """where the way out of a fight leads"""
    x, y, z = LEVER_ROOM[boss]
    return (x, y + 3, z) if boss == "mimar haffar" else (x + 2, y + 3, z)


class Map:
    def __init__(self):
        self.tiles = {}  # position -> [ground, items, flags]
        self.rng = random.Random(1530)

    def pick(self, ids):
        return ids if isinstance(ids, int) else self.rng.choice(ids)

    def ground(self, x, y, z, ids, flags=0):
        self.tiles[(x, y, z)] = [self.pick(ids), [], flags]

    def add(self, x, y, z, ids, dest=None):
        self.tiles[(x, y, z)][1].append((self.pick(ids), dest))

    def clear(self, x, y, z):
        self.tiles[(x, y, z)][1] = []

    def room(self, center, inside, half, floor, wall, void, margin=4):
        """floor where inside(dx, dy) holds, wall around it and tiles that are not walkable outside"""
        cx, cy, z = center
        w, h = half[0] + margin, half[1] + margin
        cells = {(dx, dy) for dx in range(-w, w + 1) for dy in range(-h, h + 1) if inside(dx, dy)}
        around = {(x + a, y + b) for x, y in cells for a in (-1, 0, 1) for b in (-1, 0, 1)} - cells
        for dx in range(-w, w + 1):
            for dy in range(-h, h + 1):
                # the rock is drawn one tile up and left: it goes under the north and west walls, or a black gap shows
                back = void == ROCK_VOID and (dx, dy) in around and (dx - 1, dy - 1) not in cells
                inner = ((dx, dy) in cells or (dx, dy) in around) and not back
                self.ground(cx + dx, cy + dy, z, floor if inner else void)
        for dx, dy in around:
            west, north = (dx - 1, dy) in around, (dx, dy - 1) in around
            piece = wall[2] if west and north else wall[0] if west else wall[1] if north else wall[3]
            self.add(cx + dx, cy + dy, z, piece)

    def glass(self, x, y, z, base=CLOUD):
        self.tiles[(x, y, z)][0] = base
        self.add(x, y, z, GLASS)

    def frame(self, cells, z):
        """gold line around a group of tiles"""
        for x, y in cells:
            for a, b, item in ((0, 1, GOLD_S), (0, -1, GOLD_N), (1, 0, GOLD_E), (-1, 0, GOLD_W)):
                if (x + a, y + b) not in cells:
                    self.add(x, y, z, item)

    def slab(self, tiles, z, lever):
        """the five places and the lever, inside the stone border of the other lever rooms"""
        cells = set(tiles) | {lever}
        for x, y in cells:
            self.clear(x, y, z)
            self.tiles[(x, y, z)][0] = LEVER_FLOOR
        for x, y in {(x + a, y + b) for x, y in cells for a, b in TROUGH} - cells:
            near = [(a, b) for a, b in TROUGH if (x - a, y - b) in cells]
            side = [n for n in near if 0 in n]
            self.add(x, y, z, TROUGH[(side or near)[0]])
        self.add(*lever, z, LEVER_BASE)
        self.add(*lever, z, LEVER)

    def write(self, path):
        def esc(b):
            return b"".join(b"\xfd" + bytes((c,)) if c >= 0xFD else bytes((c,)) for c in b)

        def node(kind, props, children=b""):
            return b"\xfe" + bytes((kind,)) + esc(props) + children + b"\xff"

        def text(kind, s):
            return bytes((kind,)) + struct.pack("<H", len(s)) + s.encode()

        areas = {}
        for (x, y, z), tile in sorted(self.tiles.items(), key=lambda t: (t[0][2], t[0][0], t[0][1])):
            areas.setdefault((x & 0xFF00, y & 0xFF00, z), []).append((x & 255, y & 255, tile))
        body = b""
        for base, tiles in areas.items():
            inner = b""
            for x, y, (ground, items, flags) in tiles:
                props = bytes((x, y)) + (b"\x03" + struct.pack("<I", flags) if flags else b"") + b"\x09" + struct.pack("<H", ground)
                sub = b"".join(node(6, struct.pack("<H", i) + (b"\x08" + struct.pack("<HHB", *d) if d else b"")) for i, d in items)
                inner += node(5, props, sub)
            body += node(4, struct.pack("<HHB", *base), inner)
        head = text(1, "Boss rooms of the Make Believe Quest")
        head += text(11, NAME + "-monster.xml") + text(23, NAME + "-npc.xml")
        head += text(13, NAME + "-house.xml") + text(24, NAME + "-zones.xml")
        root = node(0, struct.pack("<IHHII", 4, 35143, 34812, 4, 4), node(2, head, body + node(12, b"") + node(15, b"")))
        with open(path + ".otbm", "wb") as f:
            f.write(b"\0\0\0\0" + root)
        for suffix, tag in (("house", "houses"), ("monster", "monsters"), ("npc", "npcs"), ("zones", "zones")):
            with open("%s-%s.xml" % (path, suffix), "w", newline="\n") as f:
                f.write('<?xml version="1.0"?>\n<%s />\n' % tag)


def octagon(w, h, cut):
    return lambda x, y: abs(x) <= w and abs(y) <= h and abs(x) + abs(y) <= w + h - cut


def cells(cx, cy, w, h):
    return {(x, y) for x in range(cx - w, cx + w + 1) for y in range(cy - h, cy + h + 1)}


def lobby(m):
    cx, cy, z = LOBBY
    m.room(LOBBY, octagon(8, 5, 2), (8, 5), CLOUD, CLOUD_WALL, CLOUD_VOID)
    for x, y in cells(cx, cy, 8, 5):
        if octagon(8, 5, 2)(x - cx, y - cy):
            m.glass(x, y, z)
    for x, y, flags in [(p[0], p[1], 0) for p in m.tiles if p[2] == z]:
        m.tiles[(x, y, z)][2] = PROTECTION_ZONE
    # the script of the server checks who may enter the second and the third
    for dx in (-5, 0, 5):
        m.add(cx + dx, cy - 3, z, PORTAL)
    m.add(cx, cy + 5, z, PORTAL)
    for dx in (-7, 7):
        m.add(cx + dx, cy - 3, z, TANK)


def cloud_lever_room(m, center):
    """nine tiles wide, lever at the north end of the slab, the way out two tiles north of it"""
    cx, cy, z = center
    m.room(center, octagon(4, 6, 0), (4, 6), CLOUD, CLOUD_WALL, CLOUD_VOID)
    for x, y in cells(cx, cy, 4, 6):
        m.glass(x, y, z)
    m.slab([(cx, cy - 2 + i) for i in range(5)], z, (cx, cy - 3))
    m.add(cx, cy - 6, z, WAY_OUT, LOBBY)
    for dx in (-4, 4):
        m.add(cx + dx, cy - 6, z, TANK)


def mimar(m):
    # lever room: the slab lies on marble, lever at the east end
    cx, cy, z = LEVER_ROOM["mimar haffar"]
    m.room((cx, cy, z), octagon(8, 5, 3), (8, 5), SLABS, ROCK_WALL, ROCK_VOID)
    border = cells(cx, cy, 4, 1) - {(cx - 4, y) for y in range(cy - 1, cy + 2)}
    for x, y in border:
        m.tiles[(x, y, z)][0] = MARBLE
    m.frame(border, z)
    m.slab([(cx + 2 - i, cy) for i in range(5)], z, (cx + 3, cy))
    m.add(cx, cy - 4, z, WAY_OUT, LOBBY)
    for dx, dy in ((7, -2), (-6, 3)):
        m.add(cx + dx, cy + dy, z, TANK)

    # lower floor: boss on a glass platform in the middle, a cannon southwest and one southeast, essence tanks north
    cx, cy, z = ARENA["mimar haffar"]
    ux, uy, uz = ARENA["mimar upper"]
    m.room((cx, cy, z), octagon(15, 13, 8), (15, 13), CRATER, ROCK_WALL, ROCK_VOID)
    platform = {(x, y) for x, y in cells(cx, cy - 2, 4, 3) if octagon(4, 3, 2)(x - cx, y - cy + 2)}
    for x, y in platform:
        if octagon(1, 1, 0)(x - cx, y - cy + 2):
            m.tiles[(x, y, z)][0] = MARBLE
        else:
            m.glass(x, y, z, BLACK)
    m.frame(platform, z)
    for dx in (-7, 7):
        pit = cells(cx + dx, cy + 6, 2, 2)
        for x, y in pit:
            m.tiles[(x, y, z)][0] = MARBLE
        for x, y in cells(cx + dx, cy + 6, 1, 1):
            m.tiles[(x, y, z)][0] = BLACK
    for dx in (-6, 0, 6):
        m.add(cx + dx, cy - 12, z, TANK)
    for dx, dy in ((-14, -4), (14, -4), (-13, 7), (13, 7)):
        m.add(cx + dx, cy + dy, z, CRYSTALS)
    m.add(cx, cy + 12, z, PORTAL)  # up; the script keeps the 30 s between two uses
    m.add(cx + 3, cy + 12, z, WAY_OUT, beside_lever("mimar haffar"))

    # upper floor: miners in the middle, three closed rooms on each side, teleports west and east back down
    # and four cells (north and south) where the custodians wait: the script closes them with a barrier at dy = 12
    big = octagon(15, 11, 6)
    m.room((ux, uy, uz), lambda x, y: big(x, y) or (4 <= abs(x) <= 6 and 12 <= abs(y) <= 14), (15, 14), CRATER, ROCK_WALL, ROCK_VOID)
    for x, y in cells(ux, uy, 3, 2):
        m.tiles[(x, y, uz)][0] = MARBLE
    m.add(ux, uy + 11, uz, PORTAL)
    m.add(ux - 15, uy, uz, PORTAL, (cx - 7, cy + 2, z))
    m.add(ux + 15, uy, uz, PORTAL, (cx + 7, cy + 2, z))
    for dx, dy in ((-9, -8), (9, -8), (-9, 8), (9, 8)):
        m.add(ux + dx, uy + dy, uz, CRYSTALS)


def domus(m):
    cloud_lever_room(m, LEVER_ROOM["maior domus"])
    cx, cy, z = ARENA["maior domus"]
    m.room((cx, cy, z), octagon(15, 13, 8), (15, 13), CLOUD, CLOUD_WALL, CLOUD_VOID)
    middle = {(x, y) for x, y in cells(cx, cy, 3, 3) if octagon(3, 3, 2)(x - cx, y - cy)}
    for x, y in middle:
        m.tiles[(x, y, z)][0] = MARBLE
    m.frame(middle, z)
    for dx, dy in ((-10, 0), (10, 0), (0, 9)):  # west, east and south plates
        for i, item in enumerate(PLATE):
            m.tiles[(cx + dx + i % 3 - 1, cy + dy + i // 3 - 1, z)][0] = item
    for dx in (-9, 9):
        m.add(cx + dx, cy - 11, z, TANK)
    m.add(cx, cy - 13, z, WAY_OUT, beside_lever("maior domus"))


def fanatics(m):
    """between Maior Domus and Phosphorus: glass, six ornamented floors six by four tiles apart, the lever in the south"""
    cx, cy, z = FANATICS
    shape = octagon(10, 7, 4)
    m.room(FANATICS, shape, (10, 7), CLOUD, CLOUD_WALL, CLOUD_VOID)
    for x, y in cells(cx, cy, 10, 7):
        if shape(x - cx, y - cy):
            m.glass(x, y, z)
    for dx in (-6, 0, 6):
        for dy in (-2, 2):
            m.clear(cx + dx, cy + dy, z)
            m.tiles[(cx + dx, cy + dy, z)][0] = ORNAMENT
    m.add(cx, cy + 7, z, LEVER_BASE)
    m.add(cx, cy + 7, z, LEVER)
    m.add(cx + 3, cy + 7, z, PORTAL, LOBBY)


def phosphorus(m):
    cloud_lever_room(m, LEVER_ROOM["phosphorus"])
    # first room: five areas of 3x4 tiles with the four pedestals of a vocation
    cx, cy, z = ARENA["phosphorus 1"]
    m.room((cx, cy, z), octagon(13, 12, 4), (13, 12), CLOUD, CLOUD_WALL, CLOUD_VOID)
    for name, dx, dy in (("knight", 11, 5), ("paladin", 0, 10), ("sorcerer", 11, -6), ("druid", -12, -6), ("monk", -12, 5)):
        area = {(cx + dx + a, cy + dy + b) for a in range(-1, 3) for b in range(-1, 2)}
        for x, y in area:
            m.glass(x, y, z)
        for a in (0, 1):
            for b in (0, 1):
                x, y = cx + dx + a, cy + dy + b
                m.clear(x, y, z)
                m.tiles[(x, y, z)][0] = PEDESTAL[name]
    for dx, dy in ((-8, -11), (8, -11), (-5, 11), (6, 11)):
        m.add(cx + dx, cy + dy, z, TANK)
    m.add(cx, cy - 12, z, WAY_OUT, beside_lever("phosphorus"))

    # second room: a cross of glass between lines of black marble
    cx, cy, z = ARENA["phosphorus 2"]
    shape = octagon(12, 11, 6)
    m.room((cx, cy, z), shape, (12, 11), CLOUD, CLOUD_WALL, CLOUD_VOID)
    for x, y in cells(cx, cy, 12, 11):
        dx, dy = x - cx, y - cy
        if not shape(dx, dy):
            continue
        near = min(abs(dx), abs(dy))
        if near <= 1:
            m.glass(x, y, z)
        else:
            m.tiles[(x, y, z)][0] = BLACK if near == 2 else MARBLE
    # Mimar Haffar waits here, out of the arena, but arrows and spells reach him
    for x, y in cells(cx, cy - 10, 1, 1):
        m.clear(x, y, z)
        m.tiles[(x, y, z)][0] = MARBLE if (x, y) == (cx, cy - 10) else CLOUD_VOID

    # third room: glass and black marble opening from the middle, marble on the four sides
    cx, cy, z = ARENA["phosphorus 3"]
    shape = octagon(13, 12, 7)
    m.room((cx, cy, z), shape, (13, 12), CLOUD, CLOUD_WALL, CLOUD_VOID)
    for x, y in cells(cx, cy, 13, 12):
        dx, dy = abs(x - cx), abs(y - cy)
        if not shape(dx, dy):
            continue
        if abs(dx - dy) <= 1 or max(dx, dy) <= 2:
            m.tiles[(x, y, z)][0] = BLACK
        elif max(dx, dy) >= 7 and min(dx, dy) <= max(dx, dy) - 5:
            m.tiles[(x, y, z)][0] = MARBLE
        else:
            m.glass(x, y, z, BLACK)


def build():
    m = Map()
    lobby(m)
    mimar(m)
    domus(m)
    fanatics(m)
    phosphorus(m)
    return m


if __name__ == "__main__":
    rooms = build()
    rooms.write(os.path.join(sys.argv[1], NAME))
    print(len(rooms.tiles), "tiles")
