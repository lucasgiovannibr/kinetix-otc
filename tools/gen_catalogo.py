#!/usr/bin/env python3
"""Gera as paginas HTML da documentacao em docs/catalogo/.

Duas fontes:
  - fichas de tela em docs/catalogo/dados/<area>/*.json  -> index.html e <area>.html
  - documentos de texto (.md) de docs/                   -> doc/<mesmo caminho>.html

Uso:
  python tools/gen_catalogo.py          # confere e grava as paginas
  python tools/gen_catalogo.py --check  # nao grava: sai com 1 se algo estiver errado ou desatualizado

Precisa do pacote "markdown" (python -m pip install markdown). Formato e regras: docs/catalogo/README.md.
"""
import html
import json
import os
import re
import sys
from pathlib import Path

try:
    import markdown
    from markdown.extensions.toc import slugify_unicode
except ImportError:
    print("Falta o pacote 'markdown': python -m pip install markdown")
    sys.exit(1)

ROOT = Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs"
CAT = DOCS / "catalogo"
DADOS = CAT / "dados"
SAIDA_DOCS = CAT / "doc"
SAIDA_TELAS = CAT / "telas"
ASSETS = CAT / "assets"

ESTADOS = {
    "igual": "Igual ao oficial",
    "diferenca": "Com diferença conhecida",
    "pendente": "Não conferida",
}
TESTES = {
    "em-jogo": "Testada em jogo",
    "offline": "Testada offline",
    "sintaxe": "Só sintaxe",
    "nao": "Não testada",
}
TIPOS = {"janela", "dialogo", "componente", "painel"}
# pasta dos pacotes tirados do cliente oficial (fora do repositorio); a fonte de cada pacote e conferida se ela existir
OFICIAL = Path(r"D:\OT SERVER\PARSE-CLIENT\dados-protocolo")
SENTIDOS = {
    "servidor-cliente": "Servidor → cliente",
    "cliente-servidor": "Cliente → servidor",
    "cliente-web": "Cliente → serviço web",
    "web-cliente": "Serviço web → cliente",
}
BYTES = {"u8": "1", "bool": "1", "u16": "2", "u32": "4", "u64": "8", "string": "2 + n", "double": "1 + 4", "bytes": "n"}
ORIGENS = {"codigo", "provavel", "assumido"}
OBRIGATORIOS = ("id", "nome", "tipo", "ordem", "estado", "testado", "resumo", "modulo", "arquivos")

# pastas de documentos publicadas, na ordem do indice
GRUPOS = [
    ("funcionalidades", "Funcionalidades", "Uma pasta por sistema do jogo."),
    ("referencia", "Referência", "Como o cliente é."),
    ("praticas", "Práticas", "Como trabalhar: build, receitas, padrões de tela."),
    ("projeto", "Projeto", "Estado do projeto: pendências, ambiente, auditorias."),
    ("skills", "Skills", "Regras e checklists para agentes."),
    ("geral", "Sobre a documentação", "Índice, regras de manutenção e este catálogo."),
]
AVULSOS = ["README.md", "COMO-MANTER.md", "catalogo/README.md"]

errors = []


def err(where, msg):
    errors.append(f"{where}: {msg}")


def esc(text):
    return html.escape(str(text), quote=True)


def fmt(text):
    """Texto de ficha: escapa e troca `x` por <code>x</code> e **x** por <strong>x</strong>."""
    text = re.sub(r"`([^`]+)`", r"<code>\1</code>", esc(text))
    return re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", text)


def relpath(target, start):
    return os.path.relpath(target, start).replace("\\", "/")


# --------------------------------------------------------------------------------------------------------------------
# documentos (.md)

def doc_out(md_path):
    """Pagina gerada de um .md de docs/."""
    return SAIDA_DOCS / md_path.relative_to(DOCS).with_suffix(".html")


def front(text):
    m = re.match(r"---\r?\n(.*?)\r?\n---\r?\n", text, re.S)
    if not m:
        return {}, text
    meta = dict(re.findall(r"^(\w+):\s*(.+?)\s*$", m.group(1), re.M))
    return {k: v.strip('"') for k, v in meta.items()}, text[m.end():]


def widen_lists(text):
    """A biblioteca so aninha lista com 4 espacos; os documentos usam 2. Dobra o recuo dos itens fora de codigo."""
    out, fence = [], False
    for line in text.split("\n"):
        if line.lstrip().startswith("```"):
            fence = not fence
        elif not fence:
            m = re.match(r"^( +)((?:[-*+]|\d+\.) )", line)
            if m and len(m.group(1)) % 2 == 0 and len(m.group(1)) < 12:
                line = m.group(1) * 2 + line[len(m.group(1)):]
        out.append(line)
    return "\n".join(out)


def load_docs():
    docs = []
    files = []
    for sub, _, _ in GRUPOS:
        if (DOCS / sub).is_dir():
            files += [(sub, p) for p in sorted((DOCS / sub).rglob("*.md"))]
    files += [("geral", DOCS / a) for a in AVULSOS if (DOCS / a).exists()]
    for grupo, p in files:
        meta, body = front(p.read_text(encoding="utf-8"))
        m = re.search(r"^#\s+(.+?)\s*$", body, re.M)
        partes = p.relative_to(DOCS).parts
        docs.append({
            "path": p,
            "out": doc_out(p),
            "grupo": grupo,
            "sistema": partes[1] if grupo == "funcionalidades" and len(partes) > 2 else "",
            "meta": meta,
            "body": body,
            "titulo": re.sub(r"[`*]", "", m.group(1)) if m else p.stem,
            "rel": p.relative_to(DOCS).as_posix(),
        })
    return docs


def rewrite_links(page_html, doc, published):
    """Aponta os links do documento para as paginas geradas (ou para o arquivo real, visto da pagina)."""
    out_dir = doc["out"].parent

    def swap(m):
        attr, url = m.group(1), html.unescape(m.group(2))
        if re.match(r"^(https?:|mailto:|#|data:)", url):
            return m.group(0)
        base, _, frag = url.partition("#")
        target = (doc["path"].parent / base.replace("%28", "(").replace("%29", ")")).resolve()
        if target in published:
            new = relpath(published[target], out_dir)
        else:
            new = relpath(target, out_dir)
        return f'{attr}="{esc(new + ("#" + frag if frag else ""))}"'

    return re.sub(r'\b(href|src)="([^"]*)"', swap, page_html)


def render_doc(doc, docs, published):
    md = markdown.Markdown(extensions=["tables", "fenced_code", "toc", "sane_lists"],
                           extension_configs={"toc": {"slugify": slugify_unicode}})
    body = md.convert(widen_lists(doc["body"]))
    body = re.sub(r"<li>(\s*(?:<p>)?)\[ \] ", r'<li class="tarefa">\1<span class="caixa"></span>', body)
    body = re.sub(r"<li>(\s*(?:<p>)?)\[[xX]\] ", r'<li class="tarefa feita">\1<span class="caixa">✓</span>', body)
    body = body.replace("<table>", '<div class="rolagem"><table>').replace("</table>", "</table></div>")
    body = rewrite_links(body, doc, published)

    meta = doc["meta"]
    selos = "".join(f'<span class="selo selo-{k}-{esc(meta[k])}">{esc(meta[k])}</span>'
                    for k in ("tipo", "status") if k in meta)
    if "area" in meta:
        selos += f'<span class="selo selo-tipo">área: {esc(meta["area"])}</span>'
    if "versao" in meta:
        selos += f'<span class="selo selo-tipo">{esc(meta["versao"])}</span>'

    # lateral: irmaos (mesmo sistema ou mesma pasta) e sumario da pagina
    if doc["sistema"]:
        irmaos = [d for d in docs if d["sistema"] == doc["sistema"]]
        titulo_lateral = doc["sistema"]
    else:
        irmaos = [d for d in docs if d["grupo"] == doc["grupo"] and not d["sistema"]]
        titulo_lateral = dict((g[0], g[1]) for g in GRUPOS)[doc["grupo"]]
    nav = "".join(
        f'<li><a href="{esc(relpath(d["out"], doc["out"].parent))}"'
        + (' aria-current="page"' if d is doc else "") + f'>{esc(d["titulo"])}</a></li>' for d in irmaos)
    secoes = [t for top in md.toc_tokens for t in ([top] if top["level"] == 2 else top.get("children", []))
              if t["level"] == 2]
    sumario = "".join(f'<li><a href="#{esc(t["id"])}">{esc(html.unescape(t["name"]))}</a></li>' for t in secoes)
    lateral = f'<nav class="lateral" aria-label="Navegação"><h2>{esc(titulo_lateral)}</h2><ul>{nav}</ul>'
    if sumario:
        lateral += f'<h2>Nesta página</h2><ul class="sumario">{sumario}</ul>'
    lateral += "</nav>"

    origem = f'<p class="origem">Fonte: <code>docs/{esc(doc["rel"])}</code></p>'
    corpo = (f'<div class="duas">{lateral}<main class="pagina"><div class="selos">{selos}</div>'
             f'<article class="texto">{body}</article>{origem}</main></div>')
    grupo_nome = dict((g[0], g[1]) for g in GRUPOS)[doc["grupo"]]
    crumbs = (f'<div class="migalha">{esc(grupo_nome)}' + (f' › {esc(doc["sistema"])}' if doc["sistema"] else "")
              + f' › {esc(doc["titulo"])}</div>')
    return page(doc["titulo"], corpo, crumbs, doc["out"], grupo_nome)


# --------------------------------------------------------------------------------------------------------------------
# fichas de tela (.json)

def load():
    areas = []
    for folder in sorted(p for p in DADOS.iterdir() if p.is_dir()):
        meta_file = folder / "_area.json"
        if not meta_file.exists():
            err(folder.name, "sem _area.json")
            continue
        area = json.loads(meta_file.read_text(encoding="utf-8"))
        area["id"] = folder.name
        area["telas"] = []
        for f in sorted(folder.glob("*.json")):
            if f.name == "_area.json":
                continue
            try:
                tela = json.loads(f.read_text(encoding="utf-8"))
            except json.JSONDecodeError as e:
                err(f"{folder.name}/{f.name}", f"JSON invalido: {e}")
                continue
            check(tela, f"{folder.name}/{f.name}", f.stem)
            area["telas"].append(tela)
        area["telas"].sort(key=lambda t: (t.get("ordem", 0), t.get("nome", "")))
        areas.append(area)
    areas.sort(key=lambda a: (a.get("ordem", 0), a.get("nome", "")))
    return areas


def check(t, where, stem):
    for k in OBRIGATORIOS:
        if k not in t:
            err(where, f"falta '{k}'")
    if t.get("id") != stem:
        err(where, f"id '{t.get('id')}' diferente do nome do arquivo")
    if t.get("estado") not in ESTADOS:
        err(where, f"estado invalido: {t.get('estado')} (use {', '.join(ESTADOS)})")
    if t.get("testado") not in TESTES:
        err(where, f"testado invalido: {t.get('testado')} (use {', '.join(TESTES)})")
    if t.get("tipo") not in TIPOS:
        err(where, f"tipo invalido: {t.get('tipo')} (use {', '.join(sorted(TIPOS))})")
    if t.get("estado") == "diferenca" and not t.get("diferencas"):
        err(where, "estado 'diferenca' sem a lista 'diferencas'")
    for a in t.get("arquivos", []):
        if not (ROOT / a["caminho"]).exists():
            err(where, f"arquivo nao existe -> {a['caminho']}")
    for c in t.get("capturas", []):
        if not (CAT / c["arquivo"]).exists():
            err(where, f"captura nao existe -> {c['arquivo']}")
    for d in t.get("docs", []):
        if not (ROOT / d["caminho"].split("#")[0]).exists():
            err(where, f"documento nao existe -> {d['caminho']}")
    for pk in t.get("pacotes", []):
        nome = pk.get("nome", "?")
        if pk.get("sentido") not in SENTIDOS:
            err(where, f"pacote {nome}: sentido invalido (use {', '.join(SENTIDOS)})")
        if not pk.get("fonte"):
            err(where, f"pacote {nome}: sem 'fonte' (de onde o layout foi tirado)")
        elif OFICIAL.is_dir() and not pk.get("fonte_externa") and not (OFICIAL / pk["fonte"]).exists():
            err(where, f"pacote {nome}: fonte nao existe em {OFICIAL} -> {pk['fonte']}")
        if not pk.get("campos") and not pk.get("corpo"):
            err(where, f"pacote {nome}: sem 'campos' nem 'corpo'")
        for c in pk.get("campos", []):
            if c.get("origem", "codigo") not in ORIGENS:
                err(where, f"pacote {nome}: origem invalida no campo {c.get('nome')} (use {', '.join(sorted(ORIGENS))})")
        if pk.get("nosso") and not (ROOT / pk["nosso"]["arquivo"]).exists():
            err(where, f"pacote {nome}: arquivo nao existe -> {pk['nosso']['arquivo']}")
    if t.get("modulo") and not (ROOT / t["modulo"]).is_dir():
        err(where, f"modulo nao existe -> {t['modulo']}")


def modules_without_card(areas):
    done = {t["modulo"] for a in areas for t in a["telas"] if t.get("modulo")}
    todos = []
    for base in ("modules", "mods"):
        for p in sorted((ROOT / base).iterdir()):
            if p.is_dir() and any(p.glob("*.otmod")):
                todos.append(f"{base}/{p.name}")
    return [m for m in todos if m not in done], len(todos)


MENU = [("Início", ""), ("Telas", "#telas"), ("Funcionalidades", "#funcionalidades"), ("Referência", "#referencia"),
        ("Práticas", "#praticas"), ("Projeto", "#projeto"), ("Skills", "#skills")]


def page(title, body, crumbs, out_path, ativo=""):
    # estilo por link; o script vai dentro da pagina, que assim funciona tambem aberta como copia unica
    js = (ASSETS / "catalogo.js").read_text(encoding="utf-8")
    raiz = relpath(CAT, out_path.parent)
    raiz = "" if raiz == "." else raiz + "/"
    menu = "".join(f'<a href="{raiz}index.html{frag}"' + (' aria-current="true"' if nome == ativo else "") + f">{esc(nome)}</a>"
                   for nome, frag in MENU)
    return f"""<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{esc(title)}</title>
<link rel="stylesheet" href="{raiz}assets/catalogo.css">
</head>
<body>
<!-- Gerado por tools/gen_catalogo.py. Nao editar a mao: mude a fonte e rode o gerador. -->
<header class="topo">
  <a class="marca" href="{raiz}index.html">OTClient Redemption <span>15.40</span></a>
  <nav class="menu" aria-label="Seções">{menu}</nav>
</header>
{crumbs}
{body}
<script>
{js}</script>
</body>
</html>
"""


def badge(estado):
    return f'<span class="selo selo-{estado}">{esc(ESTADOS[estado])}</span>'


def badge_teste(testado):
    return f'<span class="selo selo-teste-{testado}">{esc(TESTES[testado])}</span>'


def count(telas):
    c = {k: 0 for k in ESTADOS}
    for t in telas:
        c[t["estado"]] += 1
    return c


def render_index(areas, docs):
    telas = [(a, t) for a in areas for t in a["telas"]]
    faltam, total_mod = modules_without_card(areas)
    c = count([t for _, t in telas])
    out = ['<main class="pagina">']
    out.append("<h1>Documentação do OTClient Redemption</h1>")
    out.append('<p class="lede">Tudo num lugar só: as <strong>fichas de tela</strong> (o que cada janela faz, seus controles, '
               "regras e como está em relação ao cliente oficial 15.40) e os <strong>documentos</strong> de cada sistema, "
               "da referência do cliente, das práticas e do projeto.</p>")
    out.append('<div class="filtros"><input id="busca" type="search" placeholder="Buscar tela, documento, módulo ou arquivo" '
               'aria-label="Buscar"></div>')
    out.append('<div class="numeros">')
    out.append(f'<div class="numero"><b>{len(telas)}</b><span>fichas de tela</span></div>')
    for k, label in ESTADOS.items():
        out.append(f'<div class="numero numero-{k}"><b>{c[k]}</b><span>{esc(label.lower())}</span></div>')
    out.append(f'<div class="numero"><b>{total_mod - len(faltam)} de {total_mod}</b><span>módulos com ficha</span></div>')
    out.append(f'<div class="numero"><b>{len(docs)}</b><span>documentos</span></div>')
    out.append("</div>")

    out.append('<h2 id="telas">Telas</h2>')
    out.append('<div class="areas">')
    for a in areas:
        ca = count(a["telas"])
        partes = " · ".join(f"{ca[k]} {ESTADOS[k].lower()}" for k in ESTADOS if ca[k])
        out.append(f'<a class="area" href="telas/{esc(a["id"])}.html"><h3>{esc(a["nome"])}</h3>'
                   f'<p>{fmt(a.get("resumo", ""))}</p><p class="meta">{len(a["telas"])} fichas · {esc(partes)}</p></a>')
    out.append("</div>")

    out.append('<div class="filtros"><select id="filtro-estado" aria-label="Filtrar fichas por estado">'
               '<option value="">Todos os estados</option>'
               + "".join(f'<option value="{k}">{esc(v)}</option>' for k, v in ESTADOS.items())
               + "</select></div>")
    out.append('<div class="rolagem"><table class="lista" id="lista"><thead><tr><th>Tela</th><th>Área</th><th>Tipo</th>'
               "<th>Estado</th><th>Teste</th><th>Módulo</th></tr></thead><tbody>")
    for a, t in telas:
        busca = " ".join([t["nome"], a["nome"], t["modulo"], t["resumo"]] + [x["caminho"] for x in t["arquivos"]]).lower()
        out.append(f'<tr data-estado="{t["estado"]}" data-busca="{esc(busca)}">'
                   f'<td><a href="telas/{esc(a["id"])}.html#{esc(t["id"])}">{esc(t["nome"])}</a></td>'
                   f'<td>{esc(a["nome"])}</td><td>{esc(t["tipo"])}</td><td>{badge(t["estado"])}</td>'
                   f'<td>{badge_teste(t["testado"])}</td><td><code>{esc(t["modulo"])}</code></td></tr>')
    out.append("</tbody></table></div>")

    def status_selo(d):
        st = d["meta"].get("status")
        return f'<span class="selo selo-status-{esc(st)}">{esc(st)}</span>' if st else ""

    for grupo, nome, resumo in GRUPOS:
        itens = [d for d in docs if d["grupo"] == grupo]
        if not itens:
            continue
        out.append(f'<h2 id="{esc(grupo)}">{esc(nome)}</h2><p class="nota">{esc(resumo)}</p>')
        if grupo == "funcionalidades":
            # um cartao por sistema: seus documentos e, se houver, a area de telas
            out.append('<div class="sistemas">')
            for sistema in sorted({d["sistema"] for d in itens}):
                seus = [d for d in itens if d["sistema"] == sistema]
                titulo = sistema.replace("-", " ").capitalize()
                busca = " ".join([sistema, titulo] + [d["titulo"] + " " + d["rel"] for d in seus]).lower()
                out.append(f'<section class="sistema" data-busca="{esc(busca)}"><h3>{esc(titulo)}</h3><ul>')
                for a in areas:
                    if a.get("sistema") == sistema:
                        out.append(f'<li class="telas"><a href="telas/{esc(a["id"])}.html">Telas: {esc(a["nome"])}</a>'
                                   f'<span class="selo selo-tipo">{len(a["telas"])} fichas</span></li>')
                for d in seus:
                    papel = d["path"].stem
                    out.append(f'<li><a href="{esc(relpath(d["out"], CAT))}">{esc(papel)}</a>{status_selo(d)}</li>')
                out.append("</ul></section>")
            out.append("</div>")
            continue
        out.append('<div class="rolagem"><table class="lista docs"><tbody>')
        for d in itens:
            meta = d["meta"]
            busca = " ".join([d["titulo"], d["rel"], meta.get("area", ""), nome]).lower()
            out.append(f'<tr data-busca="{esc(busca)}"><td><a href="{esc(relpath(d["out"], CAT))}">{esc(d["titulo"])}</a></td>'
                       f'<td>{esc(meta.get("area", ""))}</td><td>{status_selo(d)}</td></tr>')
        out.append("</tbody></table></div>")
    out.append('<p id="vazio" class="vazio" hidden>Nada encontrado com esse filtro.</p>')

    out.append(f'<h2 id="sem-ficha">Módulos ainda sem ficha ({len(faltam)})</h2>')
    out.append('<p class="nota">Lista tirada das pastas <code>modules/</code> e <code>mods/</code> que têm um '
               "<code>.otmod</code>. Nem todo módulo tem tela.</p>")
    out.append('<ul class="colunas">' + "".join(f"<li><code>{esc(m)}</code></li>" for m in faltam) + "</ul>")
    out.append("</main>")
    return page("Documentação · OTClient Redemption", "\n".join(out), "", CAT / "index.html", "Início")


def table(headers, rows):
    head = "".join(f"<th>{esc(h)}</th>" for h in headers)
    body = "".join("<tr>" + "".join(f"<td>{c}</td>" for c in r) + "</tr>" for r in rows)
    return f'<div class="rolagem"><table><thead><tr>{head}</tr></thead><tbody>{body}</tbody></table></div>'


def bullets(items):
    return "<ul>" + "".join(f"<li>{fmt(i)}</li>" for i in items) + "</ul>"


def section(title, content):
    return f"<section><h3>{esc(title)}</h3>{content}</section>"


def repo_href(caminho, published):
    """Link de uma pagina de docs/catalogo/ para um arquivo do repositorio (ou para a pagina dele, se publicado)."""
    base, _, frag = caminho.partition("#")
    target = (ROOT / base).resolve()
    dest = published.get(target, target)
    return relpath(dest, SAIDA_TELAS) + ("#" + frag if frag else "")


def captura_origem(c):
    """De onde veio a captura e de quando e (preenchido por tools/capturas_catalogo.py)."""
    partes = []
    if c.get("data"):
        partes.append(f'captura de {esc(c["data"])}')
    if c.get("origem"):
        partes.append(f'suíte <code>{esc(c["origem"]["suite"])}</code>')
    return f'<span class="origem-captura">{" · ".join(partes)}</span>' if partes else ""


def render_packet(pk, published):
    """Um pacote: sentido, opcode, tabela de bytes na ordem do fio, fonte oficial e onde o nosso cliente o trata."""
    o = [f'<div class="pacote pacote-{esc(pk["sentido"])}"><div class="pacote-topo">'
         f'<span class="sentido">{esc(SENTIDOS[pk["sentido"]])}</span>']
    if pk.get("opcode"):
        o.append(f'<code class="opcode">{esc(pk["opcode"])}</code>')
    o.append(f'<strong>{esc(pk["nome"])}</strong></div>')
    if pk.get("uso"):
        o.append(f'<p>{fmt(pk["uso"])}</p>')
    if pk.get("campos"):
        rows = []
        for i, c in enumerate(pk["campos"]):
            origem = c.get("origem", "codigo")
            selo = {"codigo": '<span class="selo selo-igual">código</span>',
                    "provavel": '<span class="selo selo-diferenca">provável</span>',
                    "assumido": '<span class="selo selo-diferenca">ASSUMED(15.40)</span>'}[origem]
            rows.append((str(i), f'<code>{esc(c["tipo"])}</code>', esc(c.get("bytes", BYTES.get(c["tipo"], ""))),
                         fmt(c["nome"]), selo))
        o.append(table(["#", "Tipo", "Bytes", "Campo", "Origem do significado"], rows))
    if pk.get("corpo"):
        o.append(f'<pre><code>{esc(pk["corpo"])}</code></pre>')
    if pk.get("nota"):
        o.append(f'<p class="nota-pacote">{fmt(pk["nota"])}</p>')
    rodape = [f'Fonte: <code>{esc(pk["fonte"])}</code>']
    if pk.get("funcao"):
        rodape.append(f'função <code>{esc(pk["funcao"])}</code> do <code>client.exe</code>')
    if pk.get("nosso"):
        n = pk["nosso"]
        rodape.append(f'no nosso cliente: <a href="{esc(repo_href(n["arquivo"], published))}"><code>{esc(n["arquivo"])}</code></a>'
                      + (f' (<code>{esc(n["funcao"])}</code>)' if n.get("funcao") else ""))
    o.append(f'<p class="pacote-fonte">{" · ".join(rodape)}</p></div>')
    return "".join(o)


def render_card(t, published):
    o = [f'<article class="ficha" id="{esc(t["id"])}">']
    o.append(f'<header><h2>{esc(t["nome"])}</h2><div class="selos"><span class="selo selo-tipo">{esc(t["tipo"])}</span>'
             f'{badge(t["estado"])}{badge_teste(t["testado"])}</div></header>')
    o.append(f'<p class="resumo">{fmt(t["resumo"])}</p>')

    if t.get("capturas"):
        o.append('<div class="capturas">')
        for c in t["capturas"]:
            o.append(f'<figure><img src="{esc(relpath(CAT / c["arquivo"], SAIDA_TELAS))}" alt="{esc(c["legenda"])}">'
                     f'<figcaption>{fmt(c["legenda"])}{captura_origem(c)}</figcaption></figure>')
        o.append("</div>")

    fatos = []
    if t.get("abre"):
        fatos.append(("Como abre", fmt(t["abre"])))
    if t.get("medidas"):
        fatos.append(("Medidas", fmt(t["medidas"])))
    if t.get("oficial"):
        of = t["oficial"]
        txt = ", ".join(f"<code>{esc(q)}</code>" for q in of.get("qml", []))
        if of.get("nota"):
            txt += (" · " if txt else "") + fmt(of["nota"])
        fatos.append(("No oficial", txt))
    fatos.append(("Módulo", f'<code>{esc(t["modulo"])}</code>'))
    o.append('<dl class="fatos">' + "".join(f"<dt>{esc(k)}</dt><dd>{v}</dd>" for k, v in fatos) + "</dl>")

    o.append(section("Arquivos", table(["Arquivo", "Papel"], [
        (f'<a href="{esc(repo_href(a["caminho"], published))}"><code>{esc(a["caminho"])}</code></a>', fmt(a.get("papel", "")))
        for a in t["arquivos"]])))

    if t.get("controles"):
        o.append(section("Controles", table(["Controle", "Componente", "Texto", "Regra"], [
            (f'<code>{esc(c["id"])}</code>' + (' <span class="selo selo-nosso">nosso</span>' if c.get("nosso") else ""),
             f'<code>{esc(c.get("componente", ""))}</code>', esc(c.get("texto", "")), fmt(c.get("regra", "")))
            for c in t["controles"]])))
    if t.get("regras"):
        o.append(section("Regras", bullets(t["regras"])))
    if t.get("estados"):
        o.append(section("Estados", table(["Estado", "O que muda"], [
            (fmt(e["nome"]), fmt(e["efeito"])) for e in t["estados"]])))
    if t.get("rede"):
        o.append(section("Rede", table(["Tipo", "Nome", "Uso"], [
            (esc(r["tipo"]), f'<code>{esc(r["nome"])}</code>', fmt(r.get("uso", ""))) for r in t["rede"]])))
    if t.get("pacotes"):
        o.append(section("Pacotes (bytes do oficial 15.40)", "".join(render_packet(pk, published) for pk in t["pacotes"])))
    if t.get("config"):
        o.append(section("Configuração gravada", table(["Chave", "Onde", "Guarda"], [
            (f'<code>{esc(c["chave"])}</code>', f'<code>{esc(c["onde"])}</code>', fmt(c.get("guarda", "")))
            for c in t["config"]])))
    if t.get("diferencas"):
        o.append(section("Diferenças do oficial", bullets(t["diferencas"])))
    if t.get("testes"):
        o.append(section("Testes", bullets(t["testes"])))
    if t.get("docs"):
        o.append(section("Documentos", "<ul>" + "".join(
            f'<li><a href="{esc(repo_href(d["caminho"], published))}">{esc(titulo_doc(d["caminho"], published))}</a>'
            + (f' · {fmt(d["assunto"])}' if d.get("assunto") else "") + "</li>" for d in t["docs"]) + "</ul>"))
    o.append("</article>")
    return "\n".join(o)


TITULOS = {}


def titulo_doc(caminho, published):
    return TITULOS.get((ROOT / caminho.split("#")[0]).resolve(), caminho)


def area_out(a):
    return SAIDA_TELAS / f'{a["id"]}.html'


def render_area(a, published):
    nav = "".join(f'<li><a href="#{esc(t["id"])}"><span class="ponto ponto-{t["estado"]}"></span>{esc(t["nome"])}</a></li>'
                  for t in a["telas"])
    body = [f'<div class="duas"><nav class="lateral" aria-label="Fichas da área"><h2>{esc(a["nome"])}</h2><ul>{nav}</ul></nav>',
            '<main class="pagina">', f"<h1>{esc(a['nome'])}</h1>", f'<p class="lede">{fmt(a.get("resumo", ""))}</p>']
    if a.get("fluxo"):
        body.append('<ol class="fluxo">' + "".join(f"<li>{fmt(p)}</li>" for p in a["fluxo"]) + "</ol>")
    body += [render_card(t, published) for t in a["telas"]]
    body.append("</main></div>")
    crumbs = f'<div class="migalha">Telas › {esc(a["nome"])}</div>'
    return page(f'{a["nome"]} · Telas', "\n".join(body), crumbs, area_out(a), "Telas")


def main():
    only_check = "--check" in sys.argv
    areas = load()
    docs = load_docs()
    published = {d["path"].resolve(): d["out"] for d in docs}
    TITULOS.update({d["path"].resolve(): d["titulo"] for d in docs})

    outputs = {CAT / "index.html": render_index(areas, docs)}
    for a in areas:
        outputs[area_out(a)] = render_area(a, published)
    for d in docs:
        outputs[d["out"]] = render_doc(d, docs, published)

    velhos = [p for pasta in (SAIDA_DOCS, SAIDA_TELAS) if pasta.exists() for p in pasta.rglob("*.html") if p not in outputs]
    for path, text in outputs.items():
        if only_check:
            old = path.read_text(encoding="utf-8") if path.exists() else None
            if old != text:
                err(path.relative_to(ROOT).as_posix(), "desatualizado: rode python tools/gen_catalogo.py")
        elif not errors:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text, encoding="utf-8", newline="\n")
    for p in velhos:
        if only_check:
            err(p.relative_to(ROOT).as_posix(), "pagina sem fonte: rode python tools/gen_catalogo.py")
        elif not errors:
            p.unlink()

    if errors:
        print(f"{len(errors)} problema(s):")
        for e in errors:
            print("  -", e)
        return 1
    n = sum(len(a["telas"]) for a in areas)
    print(f"ok: {len(areas)} area(s), {n} ficha(s), {len(docs)} documento(s)" + ("" if only_check else ", paginas gravadas"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
