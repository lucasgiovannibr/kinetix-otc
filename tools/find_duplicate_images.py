"""Lists identical images under data/, modules/ and mods/, and where each path is referenced.

Images are compared by their decoded pixels (RGBA) when Pillow is installed, so the same picture saved with
another encoder is found too; without Pillow only identical bytes are found.

Usage (from the repository root):
    python tools/find_duplicate_images.py            # every group
    python tools/find_duplicate_images.py ditherpattern   # only groups with a path containing the text

A reference is counted in .otui, .lua, .html, .css, .otml and .otmod files, in the forms the client accepts:
/images/x (data/ is mounted at the root), /game_x/images/y, /modules/game_x/images/y and, inside the same
module, a relative path. "0 refs" does not prove a file is unused: paths built in Lua ('/images/flags/' .. name)
and bare names in .otml files (cursors) are not counted. Such a file is marked "dynamic?" when its folder is
used with a concatenation or kept in a variable somewhere. Font textures are named by the .otfont files
(texture: <name>, relative to the font folder) and are not counted either. Check by hand before moving or deleting anything.
"""
import hashlib
import io
import os
import re
import subprocess
import sys

try:
    from PIL import Image
except ImportError:
    Image = None

IMAGE_EXT = ('.png', '.apng', '.gif', '.jpg', '.bmp')
SOURCE_EXT = ('.otui', '.lua', '.html', '.css', '.otml', '.otmod')


def tracked_files():
    out = subprocess.run(['git', 'ls-files', 'data', 'modules', 'mods'], capture_output=True, text=True, check=True)
    return [f for f in out.stdout.split('\n') if f]


def image_key(path):
    data = open(path, 'rb').read()
    if Image is not None:
        try:
            with Image.open(io.BytesIO(data)) as im:
                frames = getattr(im, 'n_frames', 1)
                if frames == 1:
                    im = im.convert('RGBA')
                    return 'px:%dx%d:%s' % (im.size[0], im.size[1], hashlib.md5(im.tobytes()).hexdigest())
        except Exception:
            pass
    return 'bytes:' + hashlib.md5(data).hexdigest()


def module_prefix(path):
    parts = path.split('/')
    return '/'.join(parts[:2]) + '/' if parts[0] in ('modules', 'mods') else None


def virtual_forms(path):
    stem = path[:path.rfind('.')]
    if stem.startswith('data/'):
        return {'/' + stem[len('data/'):]}
    rest = stem.split('/', 1)[1]
    return {'/' + rest, '/' + stem}


def count_refs(path, texts):
    forms = virtual_forms(path)
    prefix = module_prefix(path)
    relative = path[len(prefix):path.rfind('.')] if prefix else None
    hits = {}
    for name, text in texts.items():
        n = 0
        for form in forms:
            n += len(re.findall(re.escape(form) + r'(?:\.png)?(?![\w-])', text))
        if relative and name.startswith(prefix):
            n += len(re.findall(r'(?<![\w/])' + re.escape(relative) + r'(?:\.png)?(?![\w-])', text))
        if n:
            hits[name] = n
    return hits


def folder_is_dynamic(path, texts):
    """True when the folder of the image is used to build paths: '/folder/' .. name, '/folder/prefix-' .. name,
    or the folder kept in a variable (local ICONS = "/folder/")."""
    for form in virtual_forms(path):
        folder = form[:form.rfind('/') + 1]
        concat = re.escape(folder) + r"[\w-]*['\"]\s*\.\."
        literal = r"['\"]" + re.escape(folder) + r"['\"]"
        if any(re.search(concat, t) or re.search(literal, t) for t in texts.values()):
            return True
    return False


def main():
    wanted = sys.argv[1] if len(sys.argv) > 1 else None
    files = tracked_files()
    groups = {}
    for f in files:
        if f.lower().endswith(IMAGE_EXT):
            groups.setdefault(image_key(f), []).append(f)
    texts = {}
    for f in files:
        if f.endswith(SOURCE_EXT):
            with open(f, encoding='latin-1') as stream:
                texts[f] = stream.read()

    duplicated = [sorted(g) for g in groups.values() if len(g) > 1]
    if wanted:
        duplicated = [g for g in duplicated if any(wanted in p for p in g)]
    duplicated.sort(key=lambda g: (-len(g), g[0]))

    extra = 0
    for group in duplicated:
        size = os.path.getsize(group[0])
        extra += size * (len(group) - 1)
        print('--- %d copies, %d bytes each' % (len(group), size))
        for path in group:
            hits = count_refs(path, texts)
            total = sum(hits.values())
            note = ' dynamic?' if total == 0 and folder_is_dynamic(path, texts) else ''
            users = sorted({h.split('/')[1] if h.count('/') else h for h in hits})
            print('  %-80s %3d refs%s  %s' % (path, total, note, ', '.join(users)))
    print('%d groups, %d files, %d bytes in extra copies (compared by %s)' % (
        len(duplicated), sum(len(g) for g in duplicated), extra, 'pixels' if Image else 'bytes'))


if __name__ == '__main__':
    main()
