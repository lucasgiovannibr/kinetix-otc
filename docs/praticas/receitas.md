---
tipo: pratica
status: vivo
area: desenvolvimento
versao: "15.40"
---

# Receitas

## 1. Nova janela / funcionalidade só no cliente

1. Criar `modules/game_nome/` com `.otmod`, `.lua`, `.otui`.
2. Adicionar `game_nome` ao `load-later` de `modules/game_interface/interface.otmod`.
3. Usar `Controller`.

```lua
nomeController = Controller:new()

function nomeController:onInit()
    self:bindKeyDown('Ctrl+Shift+N', function() self:toggle() end)
end

function nomeController:onGameStart()
    self.window = g_ui.loadUI('nome', modules.game_interface.getRootPanel())
    self.window:hide()
end

function nomeController:onGameEnd()
    if self.window then
        self.window:destroy()
        self.window = nil
    end
end

function nomeController:toggle()
    if self.window then
        self.window:setVisible(not self.window:isVisible())
    end
end
```

Antes de usar, confira os nomes em um módulo parecido (por exemplo `game_stash`, `game_highscore`).

Opcodes ficam em `onInit`, não em `onGameStart` (ver [12-padroes-e-armadilhas](padroes-e-armadilhas.md)).

## 2. Integração com o servidor sem compilar

Usar extended opcode (ver `docs/referencia/protocolo-rede.md`).

1. Escolher um código livre (0–255) fora da tabela de `docs/referencia/protocolo-rede.md` e anotá-lo nela.
2. Cliente: `self:registerExtendedOpcode(...)` / `self:sendExtendedOpcode(...)`.
3. Servidor: handler correspondente (TFS/Canary).
4. Garantir que o servidor envie o opcode 0 de ativação.

## 3. Pacote binário novo

1. Opcode em `src/client/protocolcodes.h`.
2. Declaração em `protocolgame.h`.
3. Leitura em `protocolgameparse.cpp` (função + `case`) ou envio em `protocolgamesend.cpp`.
4. Envio: método em `game.h/.cpp` e binding em `luafunctions.cpp`.
5. Evento: `g_lua.callGlobalField("g_game", "onXxx", ...)`.
6. `meta.lua`.
7. Compilar e testar contra o servidor.

Protótipo sem compilar: `ProtocolGame.registerOpcode(op, function(protocol, msg) ... end)`.

## 4. Variação de protocolo (feature flag)

Só para opção que se liga e desliga (do usuário ou do servidor). Diferença de versão **não** vira feature nem `if getClientVersion()`: o cliente é de versão única (`docs/referencia/versao-unica.md`).

1. `const.h`: nova entrada antes de `LastGameFeature` (o enum é `uint8_t`).
2. `modules/gamelib/const.lua`: mesmo nome e número.
3. `modules/game_features/features.lua`: só se for opção de verdade, ligar no topo (fora de `FIXED_FEATURES`), ou o servidor liga pelo opcode 67. Feature que vale sempre na versão atual entra em `FIXED_FEATURES` e não ganha `getFeature` no Lua.
4. Condicionar o parser com `g_game.getFeature(Otc::GameXxx)`.

## 5. Mudar a tela existente

1. Achar o módulo em `docs/referencia/catalogo-modulos.md`.
2. Buscar o texto visível ou o `id` do widget.
3. Layout no `.otui`/`.html`; comportamento no `.lua`; estilo compartilhado em `data/styles/`.
4. Traduções em `data/locales/pt.lua`.

## 6. Configurar o próprio servidor

Editar `Servers_init` no `init.lua` (host, porta, `httpLogin`; sem versão); assets em `data/things/<versão fixa>/`.

## Checklist antes de concluir

- [ ] Eventos e opcodes desregistrados (relogar duas vezes sem erro duplicado)
- [ ] `otclient.log` sem erros novos
- [ ] Testado na versão fixa do cliente; nenhum `if` de versão, feature por versão ou `minClientVersion` novo
- [ ] Arquivos novos em CMake **e** vcxproj
- [ ] `meta.lua` e este guia atualizados
- [ ] Se tocou em assets: regras do `AGENTS.md`
