# AGENTS.md

## AGENTS.md Loading Budget

- Keep this root file limited to repository-wide invariants and precise routing gates; place detailed workflows in versioned documentation or skills.
- Codex applies a combined instruction budget (32 KiB by default) across global, root, and nested guidance. Keep mandatory gates first and preserve headroom for narrower scopes.
- Do not raise `project_doc_max_bytes` as the first response to oversized guidance; remove duplication and route conditional detail first.

## Verificações obrigatórias (todo agente)

- Pacotes/bytes iguais ao oficial 15.40: `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`; suposição leva `ASSUMED(15.40)` no código.
- Imagens só de `D:\OT SERVER\CLIENTES\Imagens Tibia 15.40\rcc\qresource\res\graphics_resources.rcc`; nunca recortar de print.
- **Nunca usar dado de OT server** (servidor privado, wiki de OTS) como regra oficial: só tibia.com, TibiaWiki/Fandom e o cliente oficial; OTS só como pista a confirmar.
- Cliente de versão única (15.40, fixada em `modules/gamelib/game.lua`): sem seletor de versão; código novo não leva `if getClientVersion()`, feature por versão nem `minClientVersion`. Ver `docs/referencia/versao-unica.md`.
- Na pesquisa, anotar a versão da fonte: dado de versão anterior é provável, a confirmar na 15.40.
- Pesquisar a notícia mais recente em fonte confiável (ver `docs/skills/otclient-pesquisa-regras-jogo.md`).
- Servidor Canary 15.40 com build local; nunca enviar ao repositório oficial; não commitar sem pedido.
- Regras completas: `CLAUDE.md` e `docs/skills/`.

## Client Assets Gate (Mandatory)

Any change touching client-assets auto-installation must preserve the runtime contract below:

1. **Final install paths must remain OTC-standard**
   - `data/things/<version>/`
   - `data/sounds/<version>/`
   - runtime extras in expected runtime locations (for example `bin/*` when distributed upstream)

2. **No alternate permanent source of truth**
   - Do not move runtime loading to `client-assets/` (or any new root) as the primary runtime path.
   - Temporary/cache directories are allowed only as transient staging, never as final runtime source.

3. **Security defaults stay strict unless explicitly justified**
   - `strictManifestSha256 = true`
   - `allowRawFallbackHashMismatch = false`

4. **Cross-platform build safety**
   - Android must not require unsupported `libarchive` linkage.
   - Desktop archive extraction behavior must remain functional.

5. **Verification required in PR description**
   - Explicitly state tested install paths and expected runtime load behavior.

Reference: `docs/client-assets-auto-install.md`
