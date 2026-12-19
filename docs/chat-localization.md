# Localização do chat do servidor

Os avisos do servidor e o assistente de equipamento suportam chinês, russo, inglês e português.

## Configuração de idioma

| Configuração | Função | Variável de ambiente |
| --- | --- | --- |
| `gateway.region` | Região enviada ao cliente. Sem `language`, também escolhe o chat: `CN` = chinês (padrão), `RU` = russo, `EN` / `US` = inglês, `PT` / `BR` = português; outros valores usam chinês | `RF4_GATEWAY_REGION` |
| `gateway.language` | Idioma do chat e dos nomes (`zh` / `en` / `ru` / `pt`). Vazio segue `region`. Não altera o `-region` do cliente | `RF4_GATEWAY_LANGUAGE` |
| `launcher.game_region` | `-region` do cliente e os modelos localizados dele | `RF4_GAME_CLIENT_REGION` |

O idioma da interface do jogo é independente: no cliente 4.0.25034 escolha **Português (Brasil)** nas configurações. Para o chat do servidor em português sem mudar a região `CN`, defina `gateway.language: pt` e reinicie os processos.

Em containers, defina isso no YAML lido pelo gateway e pelo gameserver, ou passe `RF4_GATEWAY_LANGUAGE`. O Compose incluso não encaminha essa variável sozinho.

## Assistente de equipamento

Abra o menu e escolha `1` (proteção do equipamento), `2` (stamina do peixe) ou `3` (efeito do álcool). Apelidos comuns:

| Comando | Chinês | Russo | Inglês | Português |
| --- | --- | --- | --- | --- |
| Menu | `帮助`, `菜单` | `помощь`, `меню` | `help`, `menu` | `ajuda`, `menu` |
| Funções 1 / 2 / 3 | `过载` / `耐力` / `酒兴` | `защита` / `выносливость` / `алкоголь` | `overload` / `stamina` / `drink` | `proteção` / `stamina` / `álcool` |
| Ligar / desligar | `开` / `关` | `вкл` / `выкл` | `on` / `off` | `ligar` / `desligar` |
| Status | `状态` | `статус` | `status` | `status`, `estado` |
| Descrição | `说明` | `описание` | `info` | `info` |
| Voltar | `返回` | `назад` | `back` | `voltar` |

Os comandos ignoram maiúsculas. `y` / `n` / `h` / `b` continuam como atalhos. Exemplos: `proteção ligar`, `overload on`.

## Cobertura e recursos

Os avisos de peixe escapado incluem o motivo e os dados disponíveis.
`fish_escape_taunt=0` usa os modelos oficiais do cliente. O chat de entrada no viveiro continua desligado.
Erros de viveiro/soltura, quebra de equipamento e álbum de cartas nessas ações estão localizados. Com `gateway.language: pt`, o assistente de consulta de peixe também responde em português; o nome do mapa pode continuar no texto de origem. Outros erros ainda podem sair em chinês.

Os recursos vêm de `internal/gameserver/locales/chat.*.json` (IDs estáveis em `chat_ids.go`) e de `internal/i18n/locales/fish.*.json` / `items.*.json`.
Cobrem os 252 peixes da wiki e 231 IDs de item, inclusive presentes iniciais e troféus.
Nomes de peixe e item em português usam o catálogo oficial do cliente quando o ID existe.
No painel, `admin_items.pt.json` completa os nomes oficiais da loja e `baits.pt.json` traduz as categorias de isca.
Tradução ausente volta ao chinês ou ao nome de origem, depois ao ID.
Pedidos em chinês preservam o nome recebido. Mensagens de jogador e nomes explícitos de caixa não mudam; caixa sem nome usa um nome genérico localizado.
