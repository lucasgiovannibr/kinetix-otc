---
tipo: referencia
status: vivo
area: assets
versao: "15.40"
---

# Assets e dados

## `data/`

| Pasta | Conteúdo |
|---|---|
| `things/<versão>/` | sprites e appearances do Tibia (não versionado) |
| `sounds/<versão>/` | sons (opcionais; falha não bloqueia o login) |
| `images/` | imagens da interface (onde cada tipo mora e como evitar cópias: `docs/praticas/design-visual.md`, "Imagens compartilhadas") |
| `styles/` | estilos OTUI e CSS |
| `fonts/` | bitmap e TTF |
| `locales/` | de, en, es, pl, pt, sv |
| `particles/` | sistemas de partículas |
| `cursors/`, `json/` | cursores e dados auxiliares |
| `setup.otml` | parâmetros do jogo (sprite-size, viewport, tempos, fontes) |

- Versão < 1281: `data/things/<v>/Tibia.dat` e `Tibia.spr`.
- Versão >= 1281: pasta com `catalog-content.json`, `appearances-*.dat`, folhas de sprite e `assets.json.sha256`.

O identificador de assets (`assets.json.sha256`) é enviado no login para versões >= 1334.

## Download automático (`client_assets`)

Configurado em `Services.clientAssets` no `init.lua`. Detalhes: `docs/client-assets-auto-install.md`.

**Regras obrigatórias (`AGENTS.md`):**

1. Destino final: `data/things/<v>/`, `data/sounds/<v>/`, extras como `bin/*`.
2. Não criar outra raiz permanente de assets.
3. Manter `strictManifestSha256 = true` e `allowRawFallbackHashMismatch = false`.
4. Android não pode depender de `libarchive`; extração no desktop deve continuar funcionando.
5. A descrição do PR deve citar os caminhos de instalação testados.

## Configurações

| Arquivo | Para quê |
|---|---|
| `init.lua` | serviços, servidores, ordem de boot |
| `config.ini` | atlas gráfico e fontes |
| `data/setup.otml` | parâmetros do jogo |
| `otclientrc.lua` | código do usuário executado no fim do boot |
| `config.otml` (pasta do usuário) | preferências salvas por `g_settings` |
| `src/framework/config.h` | opções de compilação (criptografia, Discord) |

### `Servers_init`

```lua
["host ou URL"] = {
    port = 7171,
    httpLogin = true,
    useAuthenticator = false
}
```

- Não há campo de versão: o cliente usa sempre a fixa (`docs/referencia/versao-unica.md`). Um `protocol` numa entrada (ou num servidor salvo antigo) é ignorado, com aviso no log se for diferente.
- Com **uma** entrada: `setUniqueServer` esconde host e porta na tela de login.
- Com várias: a primeira (ordem de `next`, não garantida) só preenche a tela quando não há host salvo.
- A porta decide entre login TCP e HTTP (ver `docs/referencia/protocolo-rede.md`).

## Molduras de raridade

`data/images/ui/rarity_frames*.png` (opção "frames") e `containerslot-coloredges*.png` ("corners") são composições do slot `ui/item.png` com `containerslot-glowingborders` e `containerslot-coloredges` da `graphics_resources.rcc`. As versões `-34` são para slots de 34px; `ItemsDatabase.setRarityItem` escolhe pelo tamanho do widget.

