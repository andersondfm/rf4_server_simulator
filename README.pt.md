# rf4_server_simulator

[中文](README.md) · [English](README.en.md) · [Русский](README.ru.md) · [日本語](README.ja.md) · [Français](README.fr.md)

**Um simulador de servidor local de código aberto para o jogo de pesca, mantido pela OpenFisherCommunity.**

Viva a pesca no seu computador, da montagem do conjunto, escolha da isca, arremesso e briga com o peixe até a progressão, o artesanato, as missões e a coleção. O projeto serve para jogar em casa, estudar, pesquisar e colaborar em comunidade, e também pode rodar numa rede local confiável.

[Baixar a versão estável](https://github.com/OpenFisherCommunity/rf4_server_simulator/releases/latest) · [Experimentar a versão de prévia](https://github.com/OpenFisherCommunity/rf4_server_simulator/releases) · [Início rápido](#início-rápido) · [Comunidade](#comunidade) · [Site da documentação](https://openfishercommunity.github.io/rf4_server_simulator/) · [Documentação](docs/README.md)

> **Gratuito, de código aberto e em desenvolvimento contínuo.** Os mantenedores não cobram pelo projeto, não vendem o servidor, pacotes ou instalação, e não aceitam pagamento, doação ou patrocínio. Desconfie de quem cobrar em nome do projeto.
>
> Isto é um simulador de servidor e não inclui o cliente do jogo. A versão de cliente compatível no momento é a **4.0.25034**.

## O que já dá para jogar

A lista abaixo é o que o ramo `main` já implementa. O alcance exato de cada versão estável ou de prévia está nas notas da release.

| Área | O que já existe |
| --- | --- |
| **Pesca e exploração** | Fluxos de boia, fundo, isca artificial e pesca no mar; viagem no mapa, aluguel de barco, várias varas e conjuntos com vários anzóis; arremesso, mordida, fisgada, briga, viveiro e soltura. |
| **Achar e atrair peixe** | Preferência de isca, clima e horário, profundidade e ponto, distribuição dos peixes, ceva e PVA, caça a troféus e cardumes no sonar do mapa marítimo. Algumas regras precisam ser ligadas ou ajustadas no painel. |
| **Equipamento e artesanato** | Montar e desmontar conjuntos, trocar anzol da isca artificial, fabricar líder e ceva, salvar modelos de receita, carga, durabilidade, desgaste na briga, diagnóstico e reparo na oficina. |
| **Progressão e desafios** | Experiência, habilidades e bônus de equipamento, presentes de nível, conquistas, missões de qualificação, algumas missões de evento e hora feliz. |
| **Coleção e recordes** | Recordes de captura, coleção de peixes raros, troféus do lago, prêmios de marco da espécie, queda de cartas, álbum, venda e plastificação. |
| **Dia a dia e comércio** | Compra e devolução na loja, venda de peixe, pedidos do café, comida e bebida, fogueira, processamento, anexos de correio, depósito da casa e caixas de presente. |
| **Ajudantes no jogo** | O localizador de peixes sugere espécie, isca e área; o assistente de equipamento pode ligar a proteção contra quebra ou avisar a stamina. |
| **Administração local** | O launcher inicia e para os serviços, mostra logs e abre o jogo; o painel web gerencia personagens, inventário, habilidades, lojas, regras de mordida e isca, e correio. |

Para mecânicas, interruptores e alcance, veja [mecânicas de pesca](docs/gameplay.md), [console de administração](docs/admin-console.md) e o [índice da documentação](docs/README.md).

## Início rápido

### Windows: baixar e jogar

**Não é preciso instalar o Go nem compilar o projeto.**

O ZIP completo já traz as ferramentas OFCL do mesmo canal: `bin\launcher.exe`, `bin\join.exe`, `bin\join-config-key.exe` e um `bin\join.json` aceito pelo servidor local.

1. Abra [Releases](https://github.com/OpenFisherCommunity/rf4_server_simulator/releases/latest) e baixe o ZIP Windows x64 que termina em `windows-amd64.zip`. Extraia tudo; não escolha `Source code`.
2. Prepare o cliente **4.0.25034**. O arquivo `快速开始.txt` extraído é a ordem oficial do primeiro uso daquele pacote; este README só indica qual entrada usar.
3. Dê dois cliques em `启动服务器.cmd` (equivale a `bin\launcher.exe`) e espere o [centro de controle local](http://127.0.0.1:9500/) ficar pronto. Essa entrada só inicia e supervisiona o servidor; ela não entra no jogo.
4. Dê dois cliques em `加入服务器.cmd` (equivale a `bin\join.exe`). Para jogar localmente use `127.0.0.1:443` com a conta padrão `player` / `player123`. Na rede local, use o endereço informado pelo anfitrião. A ferramenta de entrada prepara certificado, hosts, sessão e abertura do cliente; aceite o UAC do Windows e escolha `rf4_x64.exe` se o cliente não for encontrado sozinho.
5. Para gerenciar personagens ou regras, abra o painel pelo centro de controle em `http://127.0.0.1:9500/admin/`. No pacote Windows o padrão é `admin` / `admin123`. No seletor de idioma, escolha **Português**.

O cliente oficial já traz português do Brasil. No perfil do jogo, o idioma fica em `pt-BR` e não depende da região `CN`. O chat do servidor usa `gateway.language: pt` em `config.yaml`. O GitHub oficial ainda não inclui este idioma: uma atualização do ZIP ou do repositório oficial sobrescreve o painel e os catálogos locais. Guarde esta árvore (ou um ramo próprio) e reaplique os arquivos de idioma depois de atualizar. Chaves novas do painel oficial precisam entrar em `locales/pt.json` antes do gerador.

Para testar o que acabou de entrar, escolha uma release marcada **Pre-release** na [página de releases](https://github.com/OpenFisherCommunity/rf4_server_simulator/releases). As prévias andam mais rápido e podem ter mudanças menos validadas. Faça backup do save e da configuração antes de atualizar; veja [Dados e backups](docs/deploy.md#数据).

### Docker ou desenvolvimento a partir do código

Na raiz do repositório, suba o servidor com Compose:

```sh
docker compose -f docker/compose.yaml up -d --build --wait
```

O painel no Docker fica em `http://127.0.0.1:8080/`. Configure e inicie o cliente à parte. Veja o [guia do Docker Compose](docker/README.md). Também existe a [opção de um único container](DOCKER.md).

Os scripts `开发启动服务端.cmd` e `开发打包服务端.cmd` são ferramentas de desenvolvimento. Pedem Go **1.27.3+**, não incluem o launcher/join da OFCL e não substituem o pacote Windows da Release/Preview. Para compilar, configurar e iniciar na mão, leia o [guia de implantação](docs/deploy.md).

## Andamento

- **Ciclo principal funcionando**: login local, mapas e personagens, montagem, liquidação da pesca, progressão, coleção, comércio, artesanato e painel estão ligados.
- **Ainda em ajuste**: sensação, números e compatibilidade dos estilos e equipamentos; eventos e sistemas fora do núcleo; estabilidade em sessões longas.
- **Limites conhecidos**: algumas regras são simulação local e não copiam por completo probabilidade, ecologia, economia ou todos os eventos do jogo oficial. Uma resposta de protocolo não significa que a jogabilidade correspondente esteja completa. Outras versões de cliente não foram verificadas.

Veja as [notas de release](https://github.com/OpenFisherCommunity/rf4_server_simulator/releases) e [Issues](https://github.com/OpenFisherCommunity/rf4_server_simulator/issues).

## Comunidade

| Canal | Entrada |
| --- | --- |
| **Discord** | [Entrar na OpenFisherCommunity](https://discord.gg/qaEQEG3TS) |
| **Grupo QQ 4** | `1134665746` |
| **Grupo QQ 5** | `1135201674` |
| Grupo QQ 1 | `379233540` (marcado como cheio nas notas) |
| Grupo QQ 2 | `225460820` (marcado como cheio nas notas) |
| Grupo QQ 3 | `1128152596` (marcado como cheio nas notas) |
| Bugs e sugestões | [GitHub Issues](https://github.com/OpenFisherCommunity/rf4_server_simulator/issues) |

## Documentação

- **Jogar e implantar**: [Guia de implantação](docs/deploy.md) · [Docker Compose](docker/README.md) · [Docker em um container](DOCKER.md)
- **Jogabilidade e administração**: [Mecânicas de pesca](docs/gameplay.md) · [Console de administração](docs/admin-console.md) · [Pedidos do café](docs/cafe_orders.md)
- **Desenvolvimento**: [Arquitetura](docs/architecture.md) · [Mapa de mecanismos](docs/mechanism-map.md) · [Fluxo de depuração](docs/debugging-workflow.md)
- **Índice completo**: [Central de documentação](docs/README.md)

## Licença

Licença [MIT](LICENSE). O projeto é para jogo local, estudo, pesquisa e colaboração em rede local confiável. Não se destina a servidor privado comercial e não fornece o cliente nem assets não autorizados.

## Gerenciador de mods

Há também um [gerenciador de mods](https://github.com/OpenFisherCommunity/OFCM) ainda em rascunho.
