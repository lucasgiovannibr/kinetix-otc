#!/usr/bin/env python3
"""Sincroniza docs/skills/<nome>.md com .claude/skills/<nome>/SKILL.md.

A fonte da verdade e o texto em docs/skills/. O SKILL.md recebe o cabecalho
(name/description, que ficam no SKILL.md) e o aviso de copia, seguido do mesmo texto.

Uso:
  python tools/sync_skills.py --check   # so confere; sai com 1 se alguma copia divergir
  python tools/sync_skills.py           # regrava os SKILL.md a partir de docs/skills/
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs" / "skills"
SKILLS = ROOT / ".claude" / "skills"


def read(p):
    return p.read_text(encoding="utf-8").replace("\r\n", "\n")


def header_of(skill_md):
    """Devolve o bloco de frontmatter (do primeiro --- ao segundo ---, inclusive)."""
    m = re.match(r"(---\n.*?\n---\n)", skill_md, re.S)
    return m.group(1) if m else None


def build(name, body, old):
    head = header_of(old) if old else None
    if head is None:
        print(f"ERRO: {name}: SKILL.md sem cabecalho name/description; crie o cabecalho a mao.")
        return None
    note = f"\n> Cópia de `docs/skills/{name}.md`. Ao alterar uma, altere a outra"
    note += " (ou rode `python tools/sync_skills.py`).\n\n"
    return head + note + body


def main():
    check = "--check" in sys.argv
    bad = 0
    for doc in sorted(DOCS.glob("otclient-*.md")):
        name = doc.stem
        target = SKILLS / name / "SKILL.md"
        old = read(target) if target.exists() else None
        new = build(name, read(doc), old)
        if new is None:
            bad += 1
            continue
        if old == new:
            continue
        if check:
            print(f"DIVERGE: {name}")
            bad += 1
        else:
            target.write_text(new, encoding="utf-8", newline="\n")
            print(f"atualizado: {name}")
    for d in sorted(SKILLS.glob("otclient-*")):
        if not (DOCS / f"{d.name}.md").exists():
            print(f"SEM FONTE em docs/skills: {d.name}")
            bad += 1
    if check:
        print("skills em sincronia" if not bad else f"{bad} problema(s)")
    return 1 if (check and bad) else 0


if __name__ == "__main__":
    sys.exit(main())
