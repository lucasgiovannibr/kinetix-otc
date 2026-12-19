# Phase 5 (audit 2026-12-17), group "traducoes": list the literal tr() keys of modules/ and mods/
# that have no entry in data/locales/pt.lua (read as cp1252, the file's charset).
# Usage: python tests/lua/fase5_traducoes/inventario.py [--json out.json]
import os, re, sys, json

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
SKIP = ('game_bot', 'dev_otui', 'soundDebug', 'debug_info', 'zz_')
EXTS = ('.lua', '.otui', '.html')

def lua_string(src, i):
    """Parse a Lua short string starting at src[i] (quote). Return (value, end_index) or None."""
    q = src[i]
    j = i + 1
    out = []
    while j < len(src):
        c = src[j]
        if c == q:
            return ''.join(out), j + 1
        if c == '\n':
            return None
        if c == '\\':
            n = src[j + 1]
            m = {'n': '\n', 't': '\t', 'r': '\r', 'a': '\a', 'b': '\b', 'f': '\f', 'v': '\v',
                 '\\': '\\', '"': '"', "'": "'", '\n': '\n'}
            if n in m:
                out.append(m[n]); j += 2; continue
            if n.isdigit():
                k = j + 1; d = ''
                while k < len(src) and len(d) < 3 and src[k].isdigit():
                    d += src[k]; k += 1
                out.append(chr(int(d))); j = k; continue
            if n == 'x':
                out.append(chr(int(src[j + 2:j + 4], 16))); j += 4; continue
            out.append(n); j += 2; continue
        out.append(c); j += 1
    return None

TR = re.compile(r'(?<![\w.:])tr\(\s*')

def keys_in(path):
    with open(path, encoding='utf-8', errors='replace') as f:
        src = f.read()
    for m in TR.finditer(src):
        i = m.end()
        if i >= len(src) or src[i] not in '\'"':
            continue
        r = lua_string(src, i)
        if not r:
            continue
        val, end = r
        rest = src[end:end + 8].lstrip()
        if rest[:1] not in (')', ','):
            continue  # concatenated or expression: not a literal key
        yield val, src.count('\n', 0, i) + 1

def pt_keys():
    with open(os.path.join(ROOT, 'data', 'locales', 'pt.lua'), encoding='cp1252') as f:
        src = f.read()
    keys = {}
    for m in re.finditer(r'\[\s*(?=["\'])', src):
        r = lua_string(src, m.end())
        if not r:
            continue
        k, end = r
        rest = src[end:]
        mm = re.match(r'\s*\]\s*=\s*', rest)
        if not mm:
            continue
        vi = end + mm.end()
        if src[vi] in '\'"':
            v = lua_string(src, vi)
            keys[k] = v[0] if v else None
        else:
            keys[k] = src[vi:vi + 5]
    return keys

def inventory():
    have = pt_keys()
    missing = {}
    for base in ('modules', 'mods'):
        for dp, dn, fn in os.walk(os.path.join(ROOT, base)):
            rel = os.path.relpath(dp, ROOT).replace('\\', '/')
            parts = rel.split('/')
            if len(parts) > 1 and (parts[1].startswith('zz_') or any(s in parts[1] for s in SKIP)):
                dn[:] = []
                continue
            for f in fn:
                if not f.endswith(EXTS):
                    continue
                p = os.path.join(dp, f)
                for k, line in keys_in(p):
                    # numbers never reach the table: _G.tr formats them (client_locales/locales.lua)
                    if re.fullmatch(r'\s*-?\d+(\.\d+)?\s*', k):
                        continue
                    if k not in have:
                        missing.setdefault(k, []).append('%s/%s:%d' % (rel, f, line))
    return have, missing

if __name__ == '__main__':
    have, missing = inventory()
    by_mod = {}
    for k, locs in missing.items():
        mod = locs[0].split('/')[1]
        by_mod[mod] = by_mod.get(mod, 0) + 1
    print('pt.lua keys:', len(have), 'missing:', len(missing))
    for mod, n in sorted(by_mod.items(), key=lambda x: -x[1]):
        print('  %-28s %d' % (mod, n))
    if '--json' in sys.argv:
        out = sys.argv[sys.argv.index('--json') + 1]
        with open(out, 'w', encoding='utf-8') as f:
            json.dump({k: v for k, v in sorted(missing.items(), key=lambda x: x[1][0])}, f, ensure_ascii=False, indent=1)
