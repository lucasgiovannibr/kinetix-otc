#!/usr/bin/env python3
"""Atualiza as capturas das fichas de tela (docs/catalogo/capturas/) com os prints do ultimo teste.

Cada captura de uma ficha diz de onde vem, no campo "origem":
  "origem": { "suite": "charlist", "arquivo": "wtest_char1.png", "recorte": [586, 288, 1334, 722] }

Sem "recorte", o retangulo vem de wtest_cat_rects.json, que a suite "catalogo" grava junto dos prints.

As suites offline (tools/run_lua_tests.ps1 -Suite <nome>) gravam os prints na pasta de configuracao do cliente.
Este script recorta cada print que mudou, grava em docs/catalogo/<arquivo da captura> e anota a data na ficha.

Uso:
  powershell -File tools\\run_lua_tests.ps1 -Suite charlist   # tira os prints
  python tools/capturas_catalogo.py                          # atualiza as capturas de todas as fichas
  python tools/capturas_catalogo.py --suite charlist         # so as de uma suite
  python tools/gen_catalogo.py                               # regrava as paginas

Precisa do pacote "Pillow" (python -m pip install Pillow).
"""
import json
import os
import sys
import time
from pathlib import Path

try:
    from PIL import Image
except ImportError:
    print("Falta o pacote 'Pillow': python -m pip install Pillow")
    sys.exit(1)

ROOT = Path(__file__).resolve().parent.parent
CAT = ROOT / "docs" / "catalogo"
PRINTS = Path(os.environ.get("APPDATA", "")) / "otcr" / "otclient" / "otclient"


def main():
    suite = sys.argv[sys.argv.index("--suite") + 1] if "--suite" in sys.argv else None
    arquivo_rects = PRINTS / "wtest_cat_rects.json"
    rects = json.loads(arquivo_rects.read_text(encoding="utf-8")) if arquivo_rects.exists() else {}
    novas = iguais = faltam = 0
    for ficha in sorted((CAT / "dados").glob("*/*.json")):
        if ficha.name == "_area.json":
            continue
        dados = json.loads(ficha.read_text(encoding="utf-8"))
        mudou = False
        for cap in dados.get("capturas", []):
            origem = cap.get("origem")
            nome = f"{ficha.parent.name}/{ficha.stem}: {cap['arquivo']}"
            if not origem:
                print(f"  sem origem   {nome}")
                faltam += 1
                continue
            if suite and origem.get("suite") != suite:
                continue
            fonte = PRINTS / origem["arquivo"]
            if not fonte.exists():
                print(f"  sem print    {nome} (rode a suite {origem.get('suite')}: falta {origem['arquivo']})")
                faltam += 1
                continue
            retangulo = origem.get("recorte") or rects.get(origem["arquivo"])
            if not retangulo:
                print(f"  sem recorte  {nome} (nem na ficha, nem em {arquivo_rects.name})")
                faltam += 1
                continue
            data = time.strftime("%Y-%m-%d", time.localtime(fonte.stat().st_mtime))
            destino = CAT / cap["arquivo"]
            recorte = Image.open(fonte).convert("RGB").crop(tuple(retangulo))
            if destino.exists() and cap.get("data") == data and Image.open(destino).convert("RGB").tobytes() == recorte.tobytes():
                iguais += 1
                continue
            destino.parent.mkdir(parents=True, exist_ok=True)
            recorte.save(destino, optimize=True)
            cap["data"] = data
            mudou = True
            novas += 1
            print(f"  atualizada   {nome} ({data})")
        if mudou:
            ficha.write_text(json.dumps(dados, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(f"capturas: {novas} atualizada(s), {iguais} sem mudanca, {faltam} sem print ou sem origem")
    if novas:
        print("rode: python tools/gen_catalogo.py")
    return 0


if __name__ == "__main__":
    sys.exit(main())
