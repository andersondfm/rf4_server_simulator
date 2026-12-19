# Português do Brasil no painel, no chat do servidor e nos avisos

Status: done

## Problem Statement

O cliente oficial 4.0.25034 já tem interface em português do Brasil, mas o
servidor local não. O painel admin só oferece zh/en/ru/ja/fr; um navegador
`pt-BR` cai no chinês. As mensagens de chat, o assistente de equipamento, os
nomes de peixe/item e os avisos de configuração só existem em chinês, inglês e
russo. Quem joga em português vê o jogo traduzido e o restante em outra língua.

## Solution

O painel ganha `?lang=pt` e o botão Português; navegador `pt-BR` escolhe
português sozinho. Chat, assistente, nomes e avisos passam a ter catálogo `pt`.
A região do cliente (`CN`/`RU`/`EN`) continua igual; o idioma do chat pode
seguir a região `PT`/`BR` ou `gateway.language`. O jogo em si só precisa do
locale `pt-BR` nas configurações do cliente. A área da conta local e o
assistente de consulta de peixe também passam a falar português.

## User Stories

1. Como administrador em português, quero o painel em pt-BR ao abrir com o
   navegador em português, para não depender do chinês.
2. Como jogador com o cliente em português, quero avisos do servidor, nomes de
   peixe/item e o assistente em português.
3. Como usuário das línguas já existentes, quero o comportamento atual intacto.
4. Limite: texto sem tradução volta para inglês e depois para o original, sem
   chave crua nem tela em branco.
5. Limite: páginas que não são chinesas continuam sem ideogramas CJK.

## Implementation Decisions

- Painel: `langSpecs`, `i18n.js`, `locales/pt.json`, geradores e testes no
  mesmo molde de `fr`. Código `pt`, `htmlLang` `pt-BR`, fallback `pt→en→zh`.
- Chat: catálogo `chat.pt.json`, `fish.pt.json`, `items.pt.json`. Região
  `PT`/`BR` seleciona `pt`. `gateway.language` opcional sobrepõe a região sem
  mudar o valor de `-region` enviado ao cliente.
- Avisos: `warnings.pt.json`.
- README em português e links nas outras edições.
- Painel: `/api/entity-names` devolve peixe, item e isca no idioma da página;
  a tela mostra esse nome e as regras continuam gravando `name_zh`.
  Mapas de papel entram no catálogo de itens; categorias de isca usam
  `baits.pt.json`. O painel em português usa os nomes oficiais do cliente
  em `admin_items.pt.json` para o restante do catálogo da loja.
- Sem mudança de protocolo, tabela ou economia.

## Testing Decisions

- Testes Go de `lang_page` cobrem query/cookie/`Accept-Language` `pt`.
- Testes Node conferem chaveiro igual e zero CJK em `pt`.
- Testes de chat cobrem região `PT` e o catálogo `pt`.
- `go test ./...`, `go vet ./...`, `go build ./...`.
- Remover `pt.json` ou a linha `pt` da tabela de idiomas deve deixar esses
  testes vermelhos.

## Out of Scope

- Traduzir o launcher OFCL (repositório separado).
- Traduzir `docs/` técnicos, logs do servidor, nomes de jogador.
- Alterar o binário do cliente; o português do jogo já vem no cliente oficial.
- Variante de Portugal (`pt-PT`).

## Further Notes

- [fato] O cliente 4.0.25034 lista `pt-BR` / `Português (Brasil)` e traz
  catálogo `localeId: pt_BR`.
- [fato] O painel atual declara `LANGS = ['zh','en','ru','ja','fr']`.
- [fato] O chat escolhe idioma só por `gateway.region` (`CN`/`RU`/`EN`/`US`).
