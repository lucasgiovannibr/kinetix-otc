#!/usr/bin/env python3
"""Verifica a documentacao em docs/ (links, cabecalho, orfaos, idade).

Uso:
  python tools/check_docs.py          # erros: links quebrados, cabecalho invalido, documento fora do indice
  python tools/check_docs.py --idade  # tambem lista documentos 'vivo' sem alteracao ha mais de 30 dias

Sai com codigo 1 se achar erro. Ver docs/COMO-MANTER.md.
"""
import re
import subprocess
import sys
import time
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs"
OURS = ("referencia", "praticas", "funcionalidades", "projeto")
TIPOS = {"referencia", "pratica", "funcionalidade", "analise", "roteiro-teste", "projeto"}
STATUS = {"vivo", "em-andamento", "ponto-no-tempo"}
LIMITE_DIAS = 30

errors = []


def err(path, msg):
    errors.append(f"{path.relative_to(ROOT).as_posix()}: {msg}")


def read(p):
    with open(p, encoding="utf-8", newline="") as fh:
        return fh.read()


def front(text):
    m = re.match(r"---\r?\n(.*?)\r?\n---\r?\n", text, re.S)
    if not m:
        return None
    return dict(re.findall(r"^(\w+):\s*(.+?)\s*$", m.group(1), re.M))


def ours():
    for sub in OURS:
        yield from sorted((DOCS / sub).rglob("*.md"))


def git_date(p):
    r = subprocess.run(["git", "log", "-1", "--format=%ct", "--", str(p)], cwd=ROOT, capture_output=True, text=True)
    return int(r.stdout.strip()) if r.stdout.strip() else None


LINK = re.compile(r"\]\(([^)\s]+)\)")
PATH = re.compile(r"(?<![\w/.\-])(docs/[\w./\-]+?\.(?:md|py|html))(?![\w])")


def check_links(p, text):
    for tgt in LINK.findall(text):
        if re.match(r"^(https?:|mailto:|#)", tgt):
            continue
        base = tgt.split("#")[0].replace("%28", "(").replace("%29", ")")
        if not base:
            continue
        dest = (p.parent / base).resolve()
        if not dest.exists():
            err(p, f"link quebrado -> {tgt}")
    for ref in PATH.findall(text):
        if "*" in ref or "<" in ref or "{" in ref:
            continue
        if not (ROOT / ref).exists():
            err(p, f"caminho citado nao existe -> {ref}")


def main():
    idade = "--idade" in sys.argv
    index = read(DOCS / "README.md")

    for p in ours():
        text = read(p)
        fm = front(text)
        if fm is None:
            err(p, "sem cabecalho (tipo/status/area/versao)")
        else:
            if fm.get("tipo") not in TIPOS:
                err(p, f"tipo invalido: {fm.get('tipo')}")
            if fm.get("status") not in STATUS:
                err(p, f"status invalido: {fm.get('status')}")
            for k in ("area", "versao"):
                if k not in fm:
                    err(p, f"cabecalho sem '{k}'")
        rel = p.relative_to(DOCS).as_posix()
        if rel not in index:
            err(p, "fora do indice docs/README.md")
        check_links(p, text)

    for p in [DOCS / "README.md", DOCS / "COMO-MANTER.md", ROOT / "README.md", ROOT / "CLAUDE.md", ROOT / "AGENTS.md",
              *sorted((DOCS / "skills").glob("*.md")), *sorted((DOCS / "_modelos").glob("*.md"))]:
        if p.exists():
            check_links(p, read(p))

    # citacoes de docs/ em codigo
    for sub in ("src", "modules", "mods", "data", "tools", "tests"):
        base = ROOT / sub
        if not base.exists():
            continue
        for p in base.rglob("*"):
            if p.suffix.lower() in {".lua", ".otui", ".cpp", ".h", ".py", ".ps1", ".cmd", ".html", ".css"} and p.is_file():
                try:
                    t = read(p)
                except UnicodeDecodeError:
                    continue
                for ref in PATH.findall(t):
                    if not any(c in ref for c in "*<{") and not (ROOT / ref).exists():
                        err(p, f"cita arquivo que nao existe -> {ref}")

    if idade:
        now = time.time()
        print("Documentos 'vivo' parados ha mais de", LIMITE_DIAS, "dias (candidatos a revisao):")
        rows = []
        for p in ours():
            fm = front(read(p)) or {}
            if fm.get("status") != "vivo":
                continue
            d = git_date(p)
            if d and (now - d) / 86400 > LIMITE_DIAS:
                rows.append((int((now - d) / 86400), p.relative_to(DOCS).as_posix()))
        for dias, rel in sorted(rows, reverse=True):
            print(f"  {dias:4d} dias  {rel}")
        if not rows:
            print("  nenhum")

    if errors:
        print(f"{len(errors)} problema(s):")
        for e in errors:
            print("  -", e)
        return 1
    print("docs ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
