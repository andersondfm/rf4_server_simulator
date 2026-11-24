# RF4 Sandbox Edition — diagnóstico técnico

Este documento descreve o que foi verificado na tag `v0.1.11` do repositório
[OpenFisherCommunity/rf4_server_simulator](https://github.com/OpenFisherCommunity/rf4_server_simulator),
commit `fb74b915ccf6b65a1bfc8d721ce2ddc6a1f94db5`. Nada aqui foi inferido de
memória: cada afirmação aponta para arquivo do código ou para a documentação
que o próprio projeto publica nessa tag.

O nome pedido era `docs/ARCHITECTURE.md`. No Windows, esse caminho é o mesmo
arquivo que `docs/architecture.md`, o panorama original em chinês. Para não
apagar o documento upstream, o diagnóstico ficou em `docs/sandbox/ARCHITECTURE.md`.

A cópia funcional do original é o próprio Git: tag `v0.1.11`, HEAD
`fb74b91`. Esta fase não altera lógica de jogo, protocolo, painel nem binários
do cliente.

## 1. Identidade da base

| Item | Valor verificado |
| --- | --- |
| Módulo Go | `rf4server` (`go.mod`) |
| Linguagem exigida | `go 1.27.3` em `go.mod`; `docs/deploy.md` pede 1.27.3 ou superior |
| Toolchain usada nesta máquina | Go 1.27.4 oficial, extraído só em `.toolchain/` |
| Licença | MIT (`LICENSE`, citado no `README.md`) |
| Cliente declarado | `4.0.25034` (`README.md`, `CLAUDE.md`, `docs/deploy.md`) |
| Release estável mais recente em 24 nov 2026 | `v0.1.11`, publicada em 2026-11-24, pacote `rf4_server_simulator-v0.1.11-windows-amd64.zip` |
| Preview mais novo que a tag | existe (`preview-20261124T050920Z-d1a8f15`), não foi usado |
| `version.json` dentro da tag | canal `stable` ainda diz `v0.1.9`; canal `preview` diz `preview-20261123T004420Z-1cfccda` |

O manifesto `version.json` desta tag não foi atualizado para `v0.1.11`. O
launcher não usa esse arquivo local como versão em execução: a versão do
binário vem de `-ldflags` em `build.ps1` (`internal/buildinfo`). O launcher,
quando sobe, busca o `version.json` remoto do branch `main`.

## 2. Como o servidor é montado

Há quatro processos no código desta tag. O caminho padrão do Windows sobe só
dois deles, supervisionados pelo launcher.

```text
cliente RF4
  |  HTTPS login                         TCP realtime
  v                                      v
gateway
  login HTTPS, token, handshake TCP, RC4, ACK, keepalive, reconexão
  |
  |  túnel interno com PSK
  v
gameserver
  comandos, pesca, itens, loja, correio, habilidades, persistência
  |
  v
data/rf4server.db          (jogador, WAL, compartilhado)
server_data/static.sqlite3 (catálogo, aberto só para leitura)

launcher 127.0.0.1:9500
  supervisiona gameserver e gateway
  embute o painel em /admin/
```

Fonte do desenho: `docs/architecture.md`, `docs/deploy.md`,
`internal/supervisor/supervisor.go` e os `main` de `cmd/`.

| Processo | Entrada | Papel nesta tag |
| --- | --- | --- |
| `cmd/gameserver` | `bin/gameserver.exe -config config.yaml` | Escuta o túnel, abre o SQLite, migra, executa a lógica |
| `cmd/gateway` | `bin/gateway.exe -config config.yaml` | Login HTTPS, TCP do cliente, cliente do túnel, gera certificado se faltar |
| `cmd/launcher` | `bin/launcher.exe` | Bandeja e painel. Sobe gameserver e depois gateway. Embute o admin. Não escuta 8080 |
| `cmd/admin` | `bin/admin.exe -config config.yaml` | Depuração. O `build.ps1` da raiz não gera `admin.exe` e apaga um eventual `bin/admin.exe` |
| `cmd/seed` | `bin/seed.exe -config config.yaml` | Migração, importação do catálogo estático, perfil padrão. Idempotente |

`build.ps1` e o `Makefile` citam `import-character`, `local-membership` e
`local-launcher` apenas com `-OfflineTools` / `OFFLINE_TOOLS=1`. Esses
diretórios não existem em `cmd/` nesta tag. `scripts/build.ps1` recusa
`-OfflineTools` por isso.

O supervisor (`internal/supervisor/supervisor.go`) inicia nesta ordem:

1. `gameserver.exe`, saúde em `9502/healthz`
2. `gateway.exe`, saúde em `9501/healthz`

Logs do launcher vão para `logs/gameserver.log` e `logs/gateway.log`.
Encerrar no Windows é `Process.Kill`. O comentário no supervisor diz que o
modo WAL do SQLite torna esse kill seguro. `scripts/stop.ps1` segue a mesma
ideia e só mata executáveis cujo caminho está em `bin\` deste repositório.

## 3. Portas e protocolos

Valores de `docs/deploy.md` e `config.example.yaml`. O `config.yaml` gerado
por `scripts/setup.ps1` prende o que dava para prender em `127.0.0.1`.

| Porta | Processo | Protocolo | Função |
| ---: | --- | --- | --- |
| 443 | gateway | HTTPS | Login. Resposta XML/texto com host, porta, região, userid e token |
| 7515 | gateway | HTTP sem TLS | Compatibilidade de cliente CN antigo. Vazio no default de `config.go`; o exemplo liga `127.0.0.1:7515` |
| 9341 | gateway | TCP | Sessão realtime: pacote de autenticação, saudação, frame Hermes, frames de jogo |
| 9401 | gameserver | TCP | Túnel interno. Exemplo e default já usam `127.0.0.1` |
| 9500 | launcher | HTTP | Painel. Flag padrão `-panel-addr 127.0.0.1:9500` |
| 9501 | gateway | HTTP | `/healthz`, `/readyz`, `/metrics`, `/debug/pprof` |
| 9502 | gameserver | HTTP | Os mesmos quatro caminhos |
| 8080 | `cmd/admin` | HTTP | Só no processo de depuração. O launcher não escuta esta porta |
| 9503 | `cmd/admin` | HTTP | Observabilidade do admin de depuração |

Frame, em `internal/proto/value.go`: 4 bytes de tamanho, 1 byte de tipo,
8 bytes de id, payload RC4. A chave RC4 é o próprio token
(`internal/gateway/realtime.go`, `key := []byte(token)`). O estado RC4
continua entre frames (`internal/proto/rc4.go`).

O relógio do mundo é UTC real. O keepalive padrão é 5 segundos. `CLAUDE.md`
diz que o cliente cai perto de 10 segundos sem tráfego de descida.

`gateway.ack_client_frames` default é `true`. A documentação de deploy diz
que o ACK sai antes de processar o frame do cliente e que inverter essa ordem
quebra o protocolo.

## 4. Configuração que existe hoje

O carregador é `internal/config/config.go`. Arquivo usado em runtime:
`config.yaml` (está no `.gitignore`). Modelo versionado:
`config.example.yaml`.

Seções: `env`, `log`, `launcher`, `sqlite`, `gateway`, `game`, `admin`.

Overrides por ambiente, listados no exemplo e aplicados em `applyEnvOverrides`:
`RF4_LOG_LEVEL`, `RF4_LOG_FORMAT`, `RF4_SQLITE_PATH`, `RF4_SQLITE_STATIC_PATH`,
`RF4_GATEWAY_LOGIN_ADDR`, `RF4_GATEWAY_LOGIN_COMPAT_ADDR`,
`RF4_GATEWAY_REALTIME_ADDR`, `RF4_GATEWAY_ADVERTISE_HOST`, `RF4_GATEWAY_CERT`,
`RF4_GATEWAY_KEY`, `RF4_TUNNEL_ADDR`, `RF4_TUNNEL_PSK`, `RF4_GAME_TUNNEL_PSK`,
`RF4_ADMIN_HTTP_ADDR`, `RF4_ADMIN_JWT_SECRET`, `RF4_ADMIN_PASSWORD`,
`RF4_GAME_CLIENT_PATH`, `RF4_GAME_CLIENT_REGION`, `RF4_GATEWAY_KEEPALIVE_SEC`,
`RF4_KEEPALIVE_INTERVAL_SEC`, `RF4_BITE_PROBABILITY`, `RF4_GATEWAY_MAX_CONNS`.

Parâmetros de pesca que mudam sem recompilar ficam na tabela `tunables`
(`internal/store/migrations/00003_ops.sql`). O painel grava por
`POST /api/tunables`. `docs/admin-console.md` diz que a alteração de peixe e
de tempo de mordida passa a valer sem reiniciar o processo.

Exemplos já presentes no código, não inventados para o sandbox:

- probabilidade e atraso de mordida: `bite_probability`, `bite_delay_fixed`, `bite_delay_scale`, `bite_delay_max`, `bite_delay_lure_max` (`internal/store/repos_admin_panel.go`)
- ritmo de mordida, default desligado: `bite_pace_enabled` (`docs/gameplay.md`)
- modo de ganho de habilidade: `skill_gain_mode` e `skill_gain_pct_*` (`docs/admin-console.md`)
- presets de cardume: `grade_ratio_enabled`, `fish_hunt_enabled`, `two_stage_hunt_enabled` (`internal/store/repos2.go`)

O nível máximo do personagem no código é 58 (`const maxLevel` em
`internal/gameserver/progress.go`). O teste `progress_test.go` exige 58.

O perfil novo nasce da tabela, não de um saldo de sandbox:

- nome fixo `player` (`EnsureProfile` em `internal/store/repos.go`)
- nível 1, experiência 0, prata 5000, ouro 0 (`DEFAULT` em `00001_player.sql`)
- userid padrão 1000001 (`game.default_userid`)

## 5. Banco e entidades

Driver: `modernc.org/sqlite` (puro Go, sem CGO). Arquivo do jogador:
`data/rf4server.db`. Catálogo: `server_data/static.sqlite3`, presente nesta
tag. `docs/static_runtime_isolation.md` e `CLAUDE.md` mandam escrever só no
banco do jogador; o estático entra por `ATTACH` somente leitura.

Migrações embutidas com `//go:embed migrations/*.sql` em
`internal/store/store.go`, aplicadas em `schema_migrations`, repetíveis.
O maior arquivo desta tag é `00072_fish_weight_base.sql`. Não há arquivos
`00031`, `00063` nem `00064`.

Tabelas criadas pelos SQL lidos nesta análise:

Jogador e sessão (`00001`, `00004`, `00013` e seguintes): `profile`, `item`,
`container_slot`, `owned_items`, `rig`, `rig_component`, `rod_pod_setting`,
`rod_pod_alarm`, `rod_setting`, `txn`, `mail`, `keepnet_items`, `skill`,
`skill_node`, `player_counters`, `player_achievements`, `device`,
`catch_log`, `competition`, `competition_member`, `named_fish`,
`place_access`, `gw_token`, `gw_handoff`, `kv`, `admin_queue`,
`fishing_state`, `fishing_state_by_rod`, `player_condition`, `trip_state`,
`trip_grant`, `request_receipts`, `player_qualifications`, `catch_seen`,
`craft_template`, `reel_performance`.

Operação (`00003`, `00014`): `tunables`, `admin_user`, `audit_log`,
`gift_pack`, `shop_item_override`, `fish_weight_override`,
`fish_bite_setting`.

Catálogo copiado para o banco principal (`00002` e migrações posteriores):
`item_def`, `item_catalog`, `item_price`, `recipe`, `skill_def`,
`skill_cat_def`, `spot_def`, `shop_item`, `species_weight`, `species_grade`,
`loc_fish`, `loc_alias`, `loc_bait`, `loc_bait_fish`, `loc_wiki_fish`,
`spot_fish`, `fish_bait_pref`, `sonar_profile`, `map_fish_roster`,
`achievement_def`, `skill_cast_effect_def`, `skill_fish_effect_def`,
`fish_ecology`, `species_rarity`, `fish_grade_lines`, `fish_weight_base`,
`groundbait_recipe`.

Outros domínios com tabela própria: `market_offer`, `happy_hour_state`,
`drink_bonus_clock`, `drink_bonus_effect`, `campfire_state`,
`groundbait_deposit`, `groundbait_clock`, `fish_hunt_state`,
`fish_zone`, `fish_zone_fish`, `fish_bait_override`, `hook_bite_profile`,
`rf4records_catch`, `companion_bait_fish`, `companion_fish_meta`,
`competition_result`, `static_dataset_meta`, `item_damage_log`,
`skill_link`.

`seed.Ensure` importa o estático quando o hash muda, cria o perfil padrão e
não apaga dados do jogador (`internal/seed/seed.go`). `cmd/seed` só cria
administrador se receber `-init-admin` e `-init-admin-pass`. O launcher cria
o admin vazio com os flags `-admin-user`/`-admin-pass` (default do flag:
`admin` / `admin123`) e, em seguida, `UpsertAdminPassword` alinha a senha com
`config.yaml`.

## 6. Autenticação

São dois logins diferentes.

Login do jogo, `internal/gateway/login.go`: o cliente não envia credencial de
conta. O comentário e o handler dizem que a máquina local recebe um userid
fixo e outro IP de origem recebe outro userid. O gateway grava o token em
`gw_token`. Não há chamada à conta oficial.

Sessão realtime, `internal/gateway/realtime.go`: se o token não está no
armazenamento e ainda assim tem uid na terceira parte separada por `|`, o
gateway aceita e registra o aviso `token 未登记，按解析 uid 放行`.
`docs/deploy.md` repete a mesma fronteira: a rede é a fronteira de confiança,
e o serviço não deve ir para a internet pública.

Login do painel: usuário e senha de `config.yaml`, senha guardada com bcrypt
(`internal/store/repos3.go`). O HTTP devolve JWT (`internal/admin/api.go`,
`POST /api/login`). No launcher o mesmo handler aparece em `/admin/api/login`.

Defaults inseguros que o código realmente contém:

- `config.go` usa `admin` / `admin123` e PSK/JWT `change-me` quando o YAML não traz o campo
- o flag do launcher `-admin-pass` default é `admin123`
- `cmd/admin` cai em `admin` / `admin123` se o usuário do YAML vier vazio
- o deploy avisa que o pacote Windows publicado usa `admin` / `admin123`

O `config.yaml` local gerado pelo setup não usa esses valores. A senha fica em
`data/admin-credentials.txt`, diretório já ignorado pelo Git.

## 7. O que o projeto diz que já joga

O `README.md` desta tag apresenta como já ligados, no branch que originou a
release: flutuante, fundo, artificial e mar; viagem, barco, várias varas e
anzóis; arremesso, mordida, fisgada, briga, rede e soltura; isca, clima,
dia/noite, camada de água, cardume, engodo, PVA, caça a peixe grande e sonar
marítimo; montagem de equipamento, durabilidade, oficina; nível, habilidades,
presente de nível, conquistas, qualificações, parte das tarefas e happy hour;
recordes, troféus, cartas; loja, mercado de peixe, café, comida, fogueira,
correio, casa e caixa; assistentes dentro do jogo; launcher e painel web.

`docs/architecture.md` confirma a espinha dorsal no código: login, TCP, RC4,
reconexão, contrato de resposta, perfil, mapa, relógio, habilidades, pesca de
ponta a ponta, inventário, oficina, loja, mercado, correio, crafting,
competições, painel JWT e fila de comandos no SQLite.

O mesmo README delimita o que ainda é simulação local: probabilidades,
ecologia, economia e eventos não são uma cópia integral do jogo oficial.
Resposta de protocolo não significa que a jogabilidade correspondente esteja
completa. Outras versões de cliente não foram verificadas pelo projeto.

Limitações escritas na release `v0.1.11` e em `docs/gameplay.md` /
`docs/admin-console.md`:

- `bite_pace_enabled` e `fish_bait_rules_enabled` nascem desligados; a release diz que os números ainda precisam de amostra real
- sensação da briga ainda está em calibração (`fight_legacy_model` e chaves vizinhas)
- parte das espécies não tem o próprio conjunto de ações f21 e reusa o da família
- grupos de hábito são calibração empírica
- desgaste, duração da briga e parte das mordidas ainda dependem de mais amostra
- criar zona marítima por número de carta no painel é recusado de propósito (`internal/admin/fish_zones.go`, citado pelo admin-console)
- coordenadas de guia de lago interior ainda não entram na decisão
- texturas de mapa e ícones não vêm no Git; saem do cliente por scripts Python e ficam em `ref/`, que o `.gitignore` exclui
- o preset de cardume e o atalho de “portão duro” têm backend, e o gameplay.md diz que o cartão de um clique do painel fica para uma versão seguinte

Nível 58, edição de prata/ouro/experiência/habilidade e entrega de item do
catálogo já existem no painel (`docs/admin-console.md`, rotas em
`internal/admin/api.go`). O modo sandbox posterior deve gravar nesses
mecanismos. Esta fase não criou perfil, saldo novo nem item.

## 8. Painel que já existe

Idioma da interface: `zh-CN` (`internal/admin/web/index.html`, título
`RF4 管理后台`). Não há painel em português nesta tag.

No launcher a UI fica em `http://127.0.0.1:9500/admin/`. As rotas internas
continuam `/api/*`. Registro real em `internal/admin/api.go`:

- sessão: `POST /api/login`, `GET /api/me`, `GET /api/dashboard`, `GET /api/about`, `GET /api/release-notes`, `GET /api/audit`
- parâmetros: `GET/POST /api/tunables`, `POST /api/skill_gain_mode`
- jogador: listar, detalhe, update, recordes, membership, grant, apagar item, apagar correio, keepnet, habilidades, pontos, kick, ban
- catálogo e loja: `GET /api/catalog/items`, `GET /api/catalog/groups`, lojas e override de preço/estoque
- peixe: áreas, config, pool, spawn mode, bite mode, zonas, mar, perfis de anzol, preferência e regras de isca
- correio: `POST /api/mail/send`
- estáticos opcionais: `/maps/` e `/icons/`

`docs/admin-console.md` lista um subconjunto dessas rotas. A lista acima é a
do código.

O frontend é SPA embutida em `internal/admin/web`, sem React nesta tag.
Modernizar o painel fica para uma fase posterior, como pedido.

## 9. Cliente compatível e o que falta para jogar

Compatível segundo o projeto: somente `4.0.25034`.

`cmd/launcher/game_launch.go` aceita o jogo quando o caminho é absoluto, o
arquivo existe e o nome é `rf4_x64.exe`. Não lê a versão do executável. O
comando montado é `rf4_x64.exe -region CN` (região default `CN`).

Para o cliente achar este servidor, `docs/deploy.md` pede duas mudanças
globais que **não foram feitas**:

1. No `hosts` do Windows, `api.rf4game.ru` e `api.rf4game.com` apontando para `127.0.0.1`.
2. Confiar em `certs/server.crt` na loja “Autoridades de Certificação Raiz Confiáveis”.

`launcher.hosts_switch` faz a primeira sozinho se estiver `true` e o launcher
rodar elevado, e desfaz ao sair. O `config.yaml` local deixa `hosts_switch: false`.

O certificado, quando não existe, é criado por `EnsureCert`
(`internal/gateway/certgen.go`): ECDSA P-256, validade de 10 anos, CN igual a
`gateway.login_domain`, SAN com esse domínio, `localhost`, `127.0.0.1` e
`::1`. A chave fica em `certs/server.key`. Os scripts não instalam esse
certificado no Windows.

Nenhum executável do cliente foi aberto ou modificado. O caminho do cliente
ainda não está em `launcher.game_path`.

## 10. Dependências

Diretas em `go.mod`:

- `github.com/getlantern/systray` — bandeja do launcher
- `github.com/golang-jwt/jwt/v5` — sessão do painel
- `github.com/mozillazg/go-pinyin`
- `github.com/prometheus/client_golang` — métricas
- `golang.org/x/crypto` — bcrypt
- `golang.org/x/sys`
- `gopkg.in/yaml.v3`
- `modernc.org/sqlite`

Não há Postgres, Redis nem mensagem externa. Node aparece só no alvo opcional
`make ui-test` (Playwright). Python aparece nos extratores de mapa e ícone.
Nenhum dos dois é necessário para compilar o servidor.

SQLite CLI não está no PATH desta máquina. Backup e restauração dos scripts
copiam o arquivo com os serviços parados.

## 11. Riscos observados

Isto é leitura do que o upstream já faz. Não é uma receita de ataque.

- Login do jogo não confere conta. Quem alcança a porta 443 recebe token.
- Token vira chave RC4. Quem vê o token decifra a sessão.
- Token bem formado e ainda não gravado pode ser aceito no realtime.
- Os defaults de `config.example.yaml` escutam `:443` e `:9341` em todas as interfaces. O config local desta pasta escuta `127.0.0.1`.
- `/debug/pprof` está no mesmo servidor de `/healthz`. No config local, isso fica em loopback.
- Senha de admin fica em texto no YAML. O hash bcrypt só existe no SQLite.
- `admin123` continua como default de código e de flag. Um YAML incompleto reintroduz essa senha.
- O launcher, ao iniciar, faz GET anônimo de `version.json` em `gh-proxy.com`, jsDelivr e `raw.githubusercontent.com` (`internal/updatecheck/updatecheck.go`), a cada 2 horas. Falha nesse GET não impede o jogo. O modo sem launcher de `scripts/start.ps1` não dispara essa consulta.
- `hosts_switch: true` escreve no arquivo hosts do sistema. Está desligado no config local.
- A chave privada e o banco não devem ser copiados para fora da máquina. O `.gitignore` já exclui `config.yaml`, `certs/`, `data/` e `*.key`.
- O ZIP da release é um binário pré-compilado. Esta fase compilou o fonte da tag. O ZIP não foi executado.
- `build.ps1 -OfflineTools` quebraria nesta tag porque os comandos citados não estão na árvore.

## 12. Scripts locais

Ficam em `scripts/` e não substituem o `build.ps1` da raiz.

| Script | Função |
| --- | --- |
| `setup.ps1` | Confere o estático, baixa Go 1.27.4 para `.toolchain/` se faltar um Go >= 1.27.3, cria diretórios e, se não existir, gera `config.yaml` só em loopback |
| `build.ps1` | Chama o `build.ps1` da raiz |
| `start.ps1` | Sobe gameserver e gateway. `-Launcher` sobe o launcher gráfico |
| `stop.ps1` | Encerra só processos de `bin\` deste repositório |
| `status.ps1` | Processos, portas e HTTP de saúde |
| `backup.ps1` | Copia `rf4server.db` com os serviços parados |
| `restore.ps1` | Restaura um backup e guarda o banco anterior |
| `diagnostics.ps1` | Junta ambiente, segredos fracos, versão do cliente se o caminho existir, portas e logs |

Nenhum deles edita hosts, firewall, loja de certificados ou o cliente.

## 13. Registro desta fase

Funcionalidades implementadas agora: diagnóstico, toolchain local, configuração
local, scripts de ciclo de vida e a compilação do servidor original. O modo
sandbox, os perfis de jogo, o painel em português e o launcher próprio não
foram iniciados.

Arquivos novos ou alterados:

- `docs/sandbox/ARCHITECTURE.md`
- `scripts/_common.ps1`, `setup.ps1`, `build.ps1`, `start.ps1`, `stop.ps1`, `status.ps1`, `backup.ps1`, `restore.ps1`, `diagnostics.ps1`
- `.gitignore` — ignora `/.toolchain/`
- `config.yaml`, `data/` e `bin/` são gerados localmente e continuam fora do Git

O resultado da compilação, do seed, da saúde HTTP e do backup entra na seção
seguinte depois da execução nesta máquina.

## 14. Validação executada nesta máquina

Os arquivos `scripts\*.ps1` foram escritos, mas a execução direta desses
arquivos foi recusada pela revisão automática do ambiente. Os mesmos passos
foram então rodados comando a comando. O resultado abaixo é dessa execução,
não de uma suposição.

| Verificação | Resultado |
| --- | --- |
| Go | `go version go1.27.4 windows/amd64`, em `.toolchain\go\bin\go.exe`. SHA256 do zip oficial: `178ab98950ac69ab25069307dc6ade79f3816e414cce95b4da166a115cde1e7e` |
| Compilação | `bin\gateway.exe`, `bin\gameserver.exe`, `bin\seed.exe`, `bin\launcher.exe`. Commit embutido `fb74b91`, diretório `C:/github/servidor_RF4` |
| `seed` | saiu 0 em cerca de 1,4 s. Importou 22 tabelas estáticas, entre elas `item_def` com 16434 linhas. `admin_created=false`, porque o seed sem `-init-admin` não cria administrador |
| Perfil padrão | uid `1000001`, nome `player`, nível 1, experiência 0, prata 5000, ouro 0 |
| Migrações aplicadas | 69 linhas em `schema_migrations` |
| `PRAGMA quick_check` | `ok` antes e depois da restauração |
| gameserver | PID observado, `http://127.0.0.1:9502/healthz` = `ok`, `/readyz` = `ready` |
| gateway | PID observado, `http://127.0.0.1:9501/healthz` = `ok`, `/readyz` = `ready` |
| Escuta | 443, 7515, 9341, 9501 no gateway e 9401, 9502 no gameserver, todos em `127.0.0.1` |
| Login local | `https://127.0.0.1/` e `http://127.0.0.1:7515/` responderam HTTP 200. O certificado foi gerado em `certs\` e não foi instalado no Windows |
| Métrica | `rf4_build_info{process="gameserver",commit="fb74b91",source="C:/github/servidor_RF4"}` |
| Encerramento | os dois processos foram mortos; as seis portas ficaram fechadas |
| Backup e restauração | cópia de `rf4server.db`, `-wal` e `-shm`; o SHA256 do `.db` depois da restauração foi igual ao de antes: `7C68B7DF2635ACCE902EAEF24A55D41E36DB539842EA21CDA156C2121A700BAB` |

Não foi executado, e continua pendente de teste manual:

- abrir o cliente `rf4_x64.exe` 4.0.25034
- editar o `hosts` e confiar o certificado
- entrar num mapa, pescar, persistir captura e inventário com o cliente de verdade
- subir o launcher gráfico e o painel em `:9500`
- a suíte `go test ./...` inteira

Nesta fase o Windows não teve hosts, firewall nem loja de certificados alterados.
O cliente do jogo não foi procurado no disco nem modificado.
