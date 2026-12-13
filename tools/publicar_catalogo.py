#!/usr/bin/env python3
"""Monta o site do GitHub Pages a partir de docs/catalogo/.

As paginas geradas apontam para arquivos do repositorio por caminho relativo (../../../modules/...), o que so funciona
num clone. Este script copia docs/catalogo/ para a pasta de saida e troca cada link que sai do catalogo:

  - href para arquivo ou pasta do repositorio -> pagina dele no GitHub (blob/ ou tree/)
  - src (imagem fora do catalogo)             -> copia do arquivo em _fora/ dentro do site

Nada em docs/catalogo/ e alterado. As fontes das fichas (dados/) nao vao para o site.

Uso:
  python tools/publicar_catalogo.py [pasta de saida, padrao _site]

O repositorio e o ramo vem de GITHUB_REPOSITORY e GITHUB_REF_NAME (GitHub Actions); fora dele, dos padroes abaixo.
"""
import os
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CAT = ROOT / "docs" / "catalogo"
REPO = os.environ.get("GITHUB_REPOSITORY", "lucasgiovannibr/kinetix-otc")
REF = os.environ.get("GITHUB_REF_NAME", "main")
FORA = "_fora"

ATTR = re.compile(r'\b(href|src)="([^"]+)"')


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "_site").resolve()
    if out == ROOT or ROOT in out.parents and (out / ".git").exists():
        sys.exit("pasta de saida invalida: " + str(out))
    if out.exists():
        shutil.rmtree(out)
    shutil.copytree(CAT, out, ignore=shutil.ignore_patterns("dados", "README.md"))
    # sem Jekyll: o Pages serve os arquivos como estao (inclusive a pasta _fora)
    (out / ".nojekyll").write_text("", encoding="utf-8")

    trocados = copiados = 0
    for page in sorted(out.rglob("*.html")):
        origem = CAT / page.relative_to(out)  # a pagina no repositorio: os links relativos partem dela
        text = page.read_text(encoding="utf-8")

        def troca(m):
            nonlocal trocados, copiados
            attr, url = m.group(1), m.group(2)
            if re.match(r"[a-zA-Z][a-zA-Z0-9+.-]*:|#|//", url):
                return m.group(0)
            caminho, sep, resto = re.match(r"([^?#]*)([?#]?)(.*)", url, re.S).groups()
            alvo = Path(os.path.normpath(origem.parent / caminho))
            if alvo == CAT or CAT in alvo.parents:
                return m.group(0)  # fica dentro do site
            if ROOT not in alvo.parents or not alvo.exists():
                return m.group(0)  # link que ja nao resolvia: fica como esta
            rel = alvo.relative_to(ROOT).as_posix()
            if attr == "src":
                destino = out / FORA / rel
                destino.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(alvo, destino)
                copiados += 1
                novo = os.path.relpath(destino, page.parent).replace(os.sep, "/")
            else:
                tipo = "tree" if alvo.is_dir() else "blob"
                novo = f"https://github.com/{REPO}/{tipo}/{REF}/{rel}"
                trocados += 1
            return f'{attr}="{novo}{sep}{resto}"'

        novo_texto = ATTR.sub(troca, text)
        if novo_texto != text:
            page.write_text(novo_texto, encoding="utf-8")

    paginas = sum(1 for _ in out.rglob("*.html"))
    print(f"ok: {paginas} pagina(s) em {out}; {trocados} link(s) para o GitHub, {copiados} imagem(ns) copiada(s)")


if __name__ == "__main__":
    main()
