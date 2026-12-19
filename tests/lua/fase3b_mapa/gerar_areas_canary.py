"""Generate the Canary table of Cyclopedia Map areas from the official map-*.dat (15.40 client assets).

The client reads the same file in modules/game_cyclopedia/tab/map/mapdata.lua (protobuf: field 1 = area,
field 3 = subarea picture). The Canary needs the ids, the parent area and the rectangle of each subarea
picture to know where a player is (the exact shape is the mask inside the picture; the Canary uses the
rectangle, the smallest one wins when they overlap, as CyclopediaMapData.subareaAt does).

Usage (run by hand, nothing calls it):
  python tests/lua/fase3b_mapa/gerar_areas_canary.py [map-*.dat] [output.lua]
"""
import glob
import sys

ROOT = "D:/OT SERVER/CLIENTES/otclient/data/things/1540/"
OUT = "D:/OT SERVER/meu-server/canary/canary-main/data/modules/scripts/cyclopedia_map/areas_data.lua"


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else glob.glob(ROOT + "map-*.dat")[0]
    out = sys.argv[2] if len(sys.argv) > 2 else OUT
    d = open(src, "rb").read()

    def varint(i):
        v, s = 0, 0
        while True:
            b = d[i]
            i += 1
            v |= (b & 127) << s
            s += 7
            if b < 128:
                return v, i

    def fields(i, last):
        while i < last:
            k, i = varint(i)
            f, w = k >> 3, k & 7
            if w == 0:
                v, i = varint(i)
                yield f, v, None
            elif w == 2:
                n, i = varint(i)
                yield f, i, i + n
                i += n
            elif w == 5:
                i += 4
            elif w == 1:
                i += 8
            else:
                raise ValueError("wire type %d" % w)

    def position(a, b):
        p = {1: 0, 2: 0, 3: 0}
        for f, v, _ in fields(a, b):
            p[f] = v
        return p[1], p[2], p[3]

    areas, images = {}, []
    for f, a, b in fields(0, len(d)):
        if f == 1:
            area = {"children": [], "flag": 0}
            for g, x, y in fields(a, b):
                if g == 1:
                    area["id"] = x
                elif g == 2:
                    area["name"] = d[x:y].decode("utf-8")
                elif g == 3:
                    area["type"] = x
                elif g == 4:
                    area["children"].append(x)
                elif g == 6:
                    area["flag"] = x
            areas[area["id"]] = area
        elif f == 3:
            img = {}
            for g, x, y in fields(a, b):
                if g == 1:
                    img["kind"] = x
                elif g == 2:
                    img["pos"] = position(x, y)
                elif g == 4:
                    img["w"] = x
                elif g == 5:
                    img["h"] = x
                elif g == 6:
                    img["area"] = x
            if img.get("kind") == 0 and "pos" in img and "area" in img:
                images.append(img)

    parent = {}
    for area in areas.values():
        if area.get("type") == 1:
            for c in area["children"]:
                parent[c] = area["id"]

    def q(s):
        return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

    lines = [
        "-- GENERATED from the official 15.40 map-*.dat by tests/lua/fase3b_mapa/gerar_areas_canary.py (otclient).",
        "-- Do not edit by hand: run the script again when the client assets change.",
        "-- areas: type 1 of the file (main areas); flag is field 6 of the area (1 on Dawnport and Gnome Deep Hub).",
        "-- subareas: type 2 with the rectangle of their picture (x, y, z, w, h) and the main area that lists them.",
        "CyclopediaMapAreas = {",
        "\tareas = {",
    ]
    for aid in sorted(areas):
        area = areas[aid]
        if area.get("type") == 1:
            lines.append("\t\t[%d] = { name = %s, flag = %d }," % (aid, q(area.get("name", "")), area["flag"]))
    lines.append("\t},")
    lines.append("\tsubareas = {")
    rects = {}
    for img in images:
        rects.setdefault(img["area"], []).append(img)
    for aid in sorted(areas):
        area = areas[aid]
        if area.get("type") != 2:
            continue
        parts = ["name = %s" % q(area.get("name", "")), "parent = %d" % parent.get(aid, 0)]
        rl = rects.get(aid, [])
        if rl:
            parts.append("rects = { %s }" % ", ".join(
                "{ %d, %d, %d, %d, %d }" % (r["pos"][0], r["pos"][1], r["pos"][2], r["w"], r["h"]) for r in rl))
        lines.append("\t\t[%d] = { %s }," % (aid, ", ".join(parts)))
    lines.append("\t},")
    lines.append("}")
    open(out, "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
    print("areas:", sum(1 for a in areas.values() if a.get("type") == 1),
          "subareas:", sum(1 for a in areas.values() if a.get("type") == 2),
          "with picture:", len(rects))


if __name__ == "__main__":
    main()
