"""Converts the recorded session of the 15.40 beginner tutorial to the bytes the server would send.

The official client carries the recording in its resources (tutorial/tutorial-sessiondump.dmp): protobuf messages whose
type is the opcode of the packet. The module game_tutorial plays the result (assets/tutorial-session.bin).

Usage: python tools/gen_tutorial_record.py <tutorial-sessiondump.dmp> <appearances-*.dat> [output]

Output: a sequence of { u32 time in ms, u16 size, bytes }, little endian, in the order of the recording.
"""
import collections
import struct
import sys

VIEW_W, VIEW_H, LEFT, TOP = 18, 14, 8, 6
# not needed to play it: creature data (merged below), item use and proficiency details, party, xp tracker, analysers
SKIPPED = {3, 92, 139, 146, 159, 175, 192, 245}


def varint(b, i):
    r = s = 0
    while True:
        c = b[i]
        i += 1
        r |= (c & 127) << s
        s += 7
        if c < 128:
            return r, i


def fields(b):
    out = collections.defaultdict(list)
    i = 0
    while i < len(b):
        k, i = varint(b, i)
        kind = k & 7
        if kind == 0:
            v, i = varint(b, i)
        elif kind == 1:
            v = struct.unpack_from('<d', b, i)[0]
            i += 8
        elif kind == 5:
            v = struct.unpack_from('<f', b, i)[0]
            i += 4
        elif kind == 2:
            n, i = varint(b, i)
            v = b[i:i + n]
            i += n
        else:
            raise ValueError('wire type %d' % kind)
        out[k >> 3].append(v)
    return out


def one(f, n, default=0):
    return f[n][0] if n in f else default


def sub(f, n):
    return fields(one(f, n, b''))


def u8(v):
    return struct.pack('<B', v & 0xff)


def u16(v):
    return struct.pack('<H', v)


def u32(v):
    return struct.pack('<I', v)


def u64(v):
    return struct.pack('<Q', v)


def text(v):
    return u16(len(v)) + v


def double(v, precision=4):
    return u8(precision) + u32(int(round(v * 10 ** precision)) + 0x7fffffff)


def read_position(f):
    return one(f, 1), one(f, 2), one(f, 3)


def position(p):
    return u16(p[0]) + u16(p[1]) + u8(p[2])


class Appearances:
    """flags of the items that change how many bytes follow the id"""

    def __init__(self, path):
        self.items = {}
        with open(path, 'rb') as file:
            data = fields(file.read())
        for raw in data[1]:
            item = fields(raw)
            self.items[one(item, 1)] = sub(item, 3)

    def item(self, raw):
        f = fields(raw)
        item_id = one(f, 1)
        flags = self.items[item_id]
        out = u16(item_id)
        known = {1}
        if one(flags, 6):  # cumulative
            out += u8(one(sub(f, 101), 2, 1))
            known.add(101)
        elif one(flags, 12) or one(flags, 19):  # liquid pool, liquid container
            out += u8(one(sub(f, 102), 2))
            known.add(102)
        if one(flags, 5):  # container
            c = sub(f, 106)
            mask = one(c, 1)
            out += u8(mask)
            for bit, field in ((1, 2), (2, 3), (8, 4)):
                if mask & bit:
                    out += u32(one(c, field))
            known.add(106)
        if one(sub(flags, 48), 1):  # upgrade classification
            out += u8(one(sub(f, 108), 1))
            known.add(108)
        for flag in (46, 53, 54, 55, 56, 57):
            if one(flags, flag) and item_id not in (2920, 2921, 2914):
                raise ValueError('item %d has flag %d' % (item_id, flag))
        if any(one(flags, flag) for flag in (54, 55, 56)):  # time left
            t = sub(f, 105)
            out += u32(one(t, 1)) + u8(one(t, 2))
            known.add(105)
        extra = [n for n in f if n not in known]
        if extra:
            raise ValueError('item %d: unknown fields %s' % (item_id, {n: f[n][0] for n in extra}))
        return out


class Converter:
    def __init__(self, appearances):
        self.appearances = appearances
        self.creatures = {}
        self.known = set()

    def merge(self, raw):
        f = fields(raw)
        creature = self.creatures.setdefault(one(f, 2), {})
        creature.update((n, v[0]) for n, v in f.items())
        return one(f, 2), creature

    def outfit(self, raw):
        f = fields(raw)
        look = one(f, 1)
        if look:
            c = sub(f, 2)
            return u16(look) + b''.join(u8(one(c, n)) for n in (1, 2, 3, 4)) + u8(one(f, 3)) + u16(0)
        return u16(0) + u16(one(f, 4)) + u16(0)

    def thing(self, raw):
        f = fields(raw)
        kind = one(f, 1)
        if kind not in (97, 98, 99):
            return self.appearances.item(raw)
        cid, c = self.merge(one(f, 100))
        if kind == 99 and cid in self.known:
            return u16(99) + u32(cid) + u8(c.get(8, 0)) + u8(c.get(19, 0))
        new = cid not in self.known
        self.known.add(cid)
        kind_of = c.get(3, 0)
        out = u16(97) + u32(0) + u32(cid) + u8(kind_of) + text(c[6]) if new else u16(98) + u32(cid)
        out += u8(c.get(7, 100)) + u8(c.get(8, 0)) + self.outfit(c[9])
        out += u8(c.get(11, 0)) + u8(c.get(12, 0)) + u16(c.get(13, 0)) + u8(0) + u8(0)  # no icons, no marks
        out += u8(c.get(14, 0)) + u8(c.get(15, 0))
        if new:
            out += u8(c.get(16, 0))
        out += u8(kind_of) + (u8(c.get(5, 0)) if kind_of == 0 else b'')
        return out + u8(c.get(17, 0)) + u8(c.get(18, 255)) + u8(c.get(20, 0)) + u8(c.get(19, 0))

    def tiles(self, raw):
        """{ position: things } of a map part"""
        out = {}
        for group in fields(raw)[3]:
            for tile in sub(fields(group), 1)[3]:
                f = fields(tile)
                out[read_position(sub(sub(f, 100), 1))] = f[1]
        if not out:
            raise ValueError('map part without tiles')
        return out

    def area(self, tiles, x, y, z, width, height, floors=None):
        """the map part starting at x, y on the floor z, floor by floor, with the count of empty tiles after each"""
        if floors is None:
            floors = range(z - 2, min(z + 2, 15) + 1) if z > 7 else range(7, -1, -1)
        left = dict(tiles)
        out, empty, started = b'', 0, False
        for floor in floors:
            shift = z - floor
            for nx in range(width):
                for ny in range(height):
                    things = left.pop((x + nx + shift, y + ny + shift, floor), None)
                    if things is None:
                        if started and empty < 0xff:
                            empty += 1
                            continue
                        if started:
                            out += u8(empty) + b'\xff'
                        started, empty = True, 0
                        continue
                    if started:
                        out += u8(empty) + b'\xff'
                    started, empty = True, 0
                    out += b''.join(self.thing(raw) for raw in things)
        if started:
            out += u8(empty) + b'\xff'
        if left:
            raise ValueError('%d tiles outside of the area, as %s' % (len(left), next(iter(left))))
        return out

    def convert(self, opcode, raw):
        f = fields(raw)
        head = u8(opcode)
        item, thing = self.appearances.item, self.thing
        if opcode == 3:
            self.merge(one(f, 1))
            return None
        if opcode in SKIPPED:
            return None
        if opcode in (15, 124):
            return head
        if opcode == 23:
            return (head + u32(one(f, 1)) + u16(one(f, 2)) + double(one(f, 3), 3) + double(one(f, 4), 3)
                    + double(one(f, 5), 3) + u8(0) + u8(0) + text(b'') + u16(25) + u8(0))
        if opcode == 28:
            return head + u8(1) if one(f, 1) else head + u8(0) + u8(1) + u32(one(f, 2)) + u8(0)
        if opcode == 100:
            self.center = read_position(sub(f, 2))
            x, y, z = self.center
            return head + position(self.center) + self.area(self.tiles(one(f, 1)), x - LEFT, y - TOP, z, VIEW_W, VIEW_H)
        if opcode in (101, 102, 103, 104):
            x, y, z = self.center
            dx, dy = {101: (0, -1), 102: (1, 0), 103: (0, 1), 104: (-1, 0)}[opcode]
            x, y = x + dx, y + dy
            self.center = (x, y, z)
            left, top = x - LEFT, y - TOP
            start, size = {101: ((left, top), (VIEW_W, 1)), 102: ((left + VIEW_W - 1, top), (1, VIEW_H)),
                           103: ((left, top + VIEW_H - 1), (VIEW_W, 1)), 104: ((left, top), (1, VIEW_H))}[opcode]
            return head + self.area(self.tiles(one(f, 1)), *start, z, *size)
        if opcode == 191:  # one floor down and the view one tile up and left; the rows that follow bring it back
            x, y, z = self.center
            if z != 6:
                raise ValueError('0xBF at floor %d' % z)
            self.center = (x - 1, y - 1, z + 1)
            return head
        if opcode == 105:
            pos = read_position(sub(f, 2))
            things = [t for part in self.tiles(one(f, 1)).values() for t in part]
            return head + position(pos) + b''.join(map(thing, things)) + b'\x00\xff'
        if opcode in (106, 107):
            return head + position(read_position(sub(f, 1))) + u8(one(f, 2)) + thing(one(f, 3))
        if opcode == 108:
            where = sub(f, 1)
            return head + position(read_position(sub(where, 1))) + u8(one(where, 2))
        if opcode == 109:
            return head + position(read_position(sub(f, 1))) + u8(one(f, 2)) + position(read_position(sub(f, 4)))
        if opcode == 110:
            out = head + u8(one(f, 1)) + item(one(f, 2)) + text(one(f, 3)) + u8(one(f, 4))
            out += b''.join(u8(one(f, n)) for n in (5, 6, 7, 8)) + u16(one(f, 9)) + u16(one(f, 10))
            out += u8(len(f.get(11, []))) + b''.join(map(item, f.get(11, [])))
            return out + u8(one(f, 12)) + u8(0) + u8(one(f, 14)) + u8(one(f, 15))
        if opcode == 111:
            return head + u8(one(f, 1))
        if opcode == 112:
            return head + u8(one(f, 1)) + u16(one(f, 2)) + item(one(f, 3))
        if opcode == 114:
            return head + u8(one(f, 1)) + u16(one(f, 2)) + (item(one(f, 3)) if 3 in f else u16(0))
        if opcode == 117:
            return head + u8(4) + u16(one(sub(f, 4), 1))
        if opcode == 120:
            return head + u8(one(f, 1)) + item(one(f, 2))
        if opcode == 130:
            return head + u8(one(f, 1)) + u8(one(f, 2))
        if opcode == 131:
            return self.effects(f)
        if opcode == 133:
            kind = one(f, 1)
            return head + u8(kind) + u16(one(f, kind + 2))
        if opcode in (140, 141, 142, 143):
            cid, c = self.merge(one(f, 1))
            head += u32(cid)
            if opcode == 140:
                return head + u8(c[7])
            if opcode == 141:
                return head + u8(c[11]) + u8(c[12])
            if opcode == 142:
                return head + self.outfit(c[9])
            return head + u16(one(f, 2)) + u16(c[13])
        if opcode == 147:
            head += u32(one(f, 1))
            if 3 in f:
                return head + u8(3) + u8(one(sub(f, 3), 1))
            return head + u8(one(sub(f, 2), 1)) + u8(one(sub(f, 2), 2))
        if opcode == 160:
            return (head + u32(one(f, 1)) + u32(one(f, 2)) + u32(one(f, 3)) + u64(one(f, 4)) + u16(one(f, 5))
                    + u16(int(one(f, 6) * 100)) + b''.join(u16(one(f, n)) for n in (7, 9, 9, 10)) + u32(one(f, 11))
                    + u32(one(f, 12)) + u8(one(f, 13)) + b''.join(u16(one(f, n)) for n in (14, 15, 16, 17, 18))
                    + u8(one(f, 19)) + u32(one(f, 20)) + u32(one(f, 21)) + u16(0) * 3)
        if opcode == 161:
            out = head
            for n in range(1, 9):
                s = sub(f, n)
                out += u16(one(s, 1)) + u16(one(s, 2)) + u16(one(s, 3)) + u16(int(round(one(s, 4) * 100)))
            capacity = sub(f, 10)
            out += u8(0) + u32(one(capacity, 1)) + u32(one(capacity, 2)) + u16(one(f, 11)) + u16(one(f, 12))
            out += u8(one(f, 13)) + double(one(sub(f, 14), 1)) + u8(one(sub(f, 14), 2))
            out += b''.join(double(one(f, n)) for n in range(15, 20)) + u16(one(f, 20)) + u16(one(f, 21))
            out += u16(one(f, 22)) + double(one(f, 23)) + double(one(f, 24)) + u16(one(f, 25)) + u8(0)
            return out + b''.join(double(one(f, n)) for n in (27, 28, 29))
        if opcode == 163:
            return head + u32(0) + u32(one(f, 2))
        if opcode == 164:
            return head + u16(one(f, 1)) + u32(one(f, 2))
        if opcode == 165:
            return head + u8(one(f, 1)) + u32(one(f, 2))
        if opcode == 166:
            return head + u32(one(f, 1))
        if opcode == 167:
            return head + u8(one(f, 1)) + u8(one(f, 2)) + u8(one(f, 3))
        if opcode == 170:
            statement, mode = one(f, 1), one(f, 4)
            out = head + u32(statement) + text(one(f, 2, b'')) + (u8(one(f, 8)) if statement else b'')
            out += u16(one(f, 3)) + u8(mode)
            if mode in (1, 2, 3, 9, 10, 0x24, 0x25, 0x34, 0x35):
                out += position(read_position(sub(f, 5)))
            return out + text(one(f, 7))
        if opcode == 180:
            mode = one(f, 1)
            out = head + u8(mode)
            if mode in (23, 24):
                out += position(read_position(sub(f, 2))) + u32(one(f, 3)) + u8(one(f, 4)) + u32(one(f, 5)) + u8(one(f, 6))
            elif mode == 25:
                out += position(read_position(sub(f, 2))) + u32(one(f, 3)) + u8(one(f, 4))
            elif mode == 26:
                out += position(read_position(sub(f, 2))) + u64(one(f, 3)) + u8(one(f, 4))
            return out + text(one(f, 8))
        if opcode == 239:
            return head + u8(one(f, 1)) + u8(one(f, 2))
        raise ValueError('opcode %d' % opcode)

    def effects(self, f):
        out = b''
        for raw in f[1]:
            e = fields(raw)
            if 104 in e:
                w = sub(e, 104)
                body = position(read_position(sub(w, 1))) + u8(3) + u16(one(e, 1)) + u8(one(w, 2))
            elif 105 in e:
                w = sub(e, 105)
                a, b = read_position(sub(w, 1)), read_position(sub(w, 2))
                body = position(a) + u8(4) + u16(one(e, 1)) + u8(b[0] - a[0]) + u8(b[1] - a[1]) + u8(one(w, 3))
            else:
                w = sub(e, 111)
                body = position(read_position(sub(w, 1))) + u8(6) + u8(one(w, 4)) + u16(one(w, 2))
            out += u8(131) + body + u8(0)
        return out


def messages(path):
    with open(path, 'rb') as file:
        d = file.read()
    if d[:4] != b'dmpd':
        raise ValueError('not a session recording')
    i = d.index(b'\x01\0\0\0\0m') - 5  # first packet: 'p', u32 size, u8 1, u32 time, messages
    while i < len(d):
        if d[i] != ord('p'):
            raise ValueError('packet at %d' % i)
        end = i + 5 + struct.unpack_from('<I', d, i + 1)[0]
        time = struct.unpack_from('<I', d, i + 6)[0]
        i += 10
        while i < end:
            if d[i] != ord('m'):
                raise ValueError('message at %d' % i)
            size = struct.unpack_from('<H', d, i + 1)[0]
            body = d[i + 3:i + 3 + size]
            f = fields(body)
            yield time, one(f, 1), one(f, one(f, 1), b'')
            i += 3 + size


def main():
    recording, appearances = sys.argv[1], sys.argv[2]
    output = sys.argv[3] if len(sys.argv) > 3 else 'modules/game_tutorial/assets/tutorial-session.bin'
    converter = Converter(Appearances(appearances))
    out, count = b'', 0
    for time, opcode, raw in messages(recording):
        data = converter.convert(opcode, raw)
        if data:
            out += u32(time) + u16(len(data)) + data
            count += 1
    with open(output, 'wb') as file:
        file.write(out)
    print('ok: %d packets, %d bytes, %d ms' % (count, len(out), time))


if __name__ == '__main__':
    main()
