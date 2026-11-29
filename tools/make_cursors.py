#!/usr/bin/env python3
"""Gera os cursores de data/cursors a partir das imagens originais.

Imagens mais largas que altas são tiras de animação (quadros quadrados lado a
lado) e viram APNG, que o cliente anima. As demais são copiadas sem mudança.

Uso: python tools/make_cursors.py <pasta_origem> [--delay MS]
Requer Pillow.
"""
import argparse
import shutil
import struct
import zlib
from pathlib import Path

from PIL import Image

DEST = Path(__file__).resolve().parent.parent / "data" / "cursors"
# highlight-baseplate não é um cursor (é um destaque de tile)
SKIP = {"highlight-baseplate.png"}


def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))


def write_apng(path, frames, delay_ms):
    """Quadros RGBA completos (sem recorte), o caso mais simples para o decodificador."""
    width, height = frames[0].size
    out = [b"\x89PNG\r\n\x1a\n",
           chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)),
           chunk(b"acTL", struct.pack(">II", len(frames), 0))]  # 0 = repete sempre
    sequence = 0
    for index, frame in enumerate(frames):
        raw = frame.tobytes()
        stride = width * 4
        data = zlib.compress(b"".join(b"\0" + raw[y * stride:(y + 1) * stride] for y in range(height)), 9)
        out.append(chunk(b"fcTL", struct.pack(">IIIIIHHBB", sequence, width, height, 0, 0, delay_ms, 1000, 0, 0)))
        sequence += 1
        if index == 0:
            out.append(chunk(b"IDAT", data))
        else:
            out.append(chunk(b"fdAT", struct.pack(">I", sequence) + data))
            sequence += 1
    out.append(chunk(b"IEND", b""))
    path.write_bytes(b"".join(out))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("--delay", type=int, default=100, help="duração de cada quadro em ms (padrão: 100)")
    args = parser.parse_args()

    for source in sorted(args.source.glob("cursor-*.png")):
        if source.name in SKIP:
            continue
        target = DEST / source.name
        with Image.open(source) as image:
            width, height = image.size
            if width > height:
                if width % height:
                    raise SystemExit(f"{source.name}: largura {width} não é múltipla da altura {height}")
                rgba = image.convert("RGBA")
                frames = [rgba.crop((x, 0, x + height, height)) for x in range(0, width, height)]
                write_apng(target, frames, args.delay)
                print(f"{source.name}: animado, {len(frames)} quadros")
                continue
        shutil.copyfile(source, target)
        print(f"{source.name}: estático")


if __name__ == "__main__":
    main()
