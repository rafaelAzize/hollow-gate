# Hollow Raid

> Enter together. Survive the darkness.

![Pré-alfa](https://img.shields.io/badge/Status-Pr%C3%A9--alfa-51366D?style=flat-square)
![Godot Engine 4](https://img.shields.io/badge/Godot_Engine-4-51366D?style=flat-square&logo=godotengine&logoColor=white)
![GDScript](https://img.shields.io/badge/GDScript-45424A?style=flat-square)

[Como jogar](#como-jogar) · [Fronteira](#the-withered-frontier) · [Classes](#classes) · [Controles](#controles) · [Roadmap](#roadmap) · [Como contribuir](#como-contribuir)

**Hollow Raid** é um roguelite de ação 2D independente, com perspectiva top-down, pixel art e fantasia medieval sombria. Na pré-alfa, você já pode escolher sua classe, atravessar o portal de **The Hollow Gate** e jogar a **Fase 1: a Cripta Esquecida**, do primeiro esqueleto ao chefão. Entre uma expedição e outra, explore **The Withered Frontier**, um mundo aberto para ganhar experiência, moedas e equipamentos.

![The Hollow Gate em jogo, com o personagem diante do portal roxo e o minimapa no canto superior](docs/images/the-hollow-gate.png)

<details>
<summary>Ver o menu principal</summary>

![Menu de Hollow Raid com atalhos para Continuar, Modo offline, Modo online, Personagens e Configurações](docs/images/menu-principal.png)

</details>

## Fase 1: a Cripta Esquecida

![Primeira sala da cripta, com o Dreadknight atacando entre pilares de runas, esqueletos e uma armadilha de espinhos](docs/images/cripta-esquecida.png)

| Sala | Desafio |
| --- | --- |
| **1-1 Cripta Esquecida** | Sentinelas esqueléticas e espíritos em duas ondas. |
| **1-2 Corredor das Armadilhas** | Faixas de espinhos, cada uma com seu ritmo. |
| **1-3 Câmara dos Mortos** | Três ondas. O baú aumenta seu máximo de corações. |
| **1-4 Altar Amaldiçoado** | O altar atira e chama reforços até ser destruído. |
| **1-5 The Hollow Guardian** | Chefão com duas fases. |

![The Hollow Guardian erguendo a espada antes de um golpe no chão](docs/images/chefao-hollow-guardian.png)

Ao entrar, os portões se fecham. Vença todos os inimigos para abri-los e liberar o baú. Se cair, você recomeça da sala atual com a vida cheia. Na cripta, cada classe tem dois corações a mais. A fase existe só no modo offline.

## The Withered Frontier

![Acampamento da Fronteira, com barraca, fogueira e o mercador, entre trilhas e pinheiros](docs/images/fronteira.png)

No modo offline, a passagem à direita do santuário leva à Fronteira. O portal roxo, ao norte do mapa, traz você de volta.

| Lugar | O que há |
| --- | --- |
| **Acampamento** | Área segura, onde ninguém ataca, nem você. A fogueira cura, e o mercador compra e vende. |
| **Círculo Esquecido** | Fogos-fátuos que atiram magia. |
| **Mina de Cobre** | Minério para coletar, guardado por saqueadores. |
| **Bosque dos Uivos** | Matilhas e o lobo alfa, que chama reforços. |
| **Cemitério Velho** e **Ruínas do Vigia** | Saqueadores e brutos com escudo, do outro lado da ponte. |

- **Inimigos** dão experiência e moedas, e os bandos voltam depois de um tempo. Os da cripta também deixam moedas.
- **Cobre e lavanda** são coletados com **E**, rebrotam em um minuto e podem ser vendidos.
- **O mercador** vende poções, bombas e melhorias de dano, corações, energia e velocidade. As melhorias valem também na cripta.
- **Se você cair**, perde 20% das moedas e acorda no acampamento ou volta ao santuário.

## Como jogar

1. No gerenciador do **Godot Engine 4**, escolha **Importar** e selecione `project.godot` na pasta do jogo.
2. Abra o projeto e pressione **F5** para iniciar o jogo.
3. Escolha **Modo offline** para jogar sozinho ou **Modo online** para enfrentar a cripta em grupo.

O protótipo foi executado no Godot 4.8 no Windows.

| Modo | O que você pode fazer |
| --- | --- |
| **Offline** | Crie uma partida em um dos três espaços de save ou retome pelo botão **Continuar**. O progresso é salvo automaticamente e também pode ser salvo pelo menu de pausa. |
| **Online** | Hospede ou entre em uma sala de até quatro jogadores por conexão direta. Com pelo menos dois jogadores, todos prontos, o anfitrião inicia a partida e o grupo atravessa as cinco salas da Fase 1. |

<details>
<summary>Como conectar ao anfitrião</summary>

1. Escolha **Modo online** e escreva seu nome. Todos precisam ter a mesma versão do jogo.
2. O anfitrião informa a porta UDP (a padrão é `7000`) e escolhe **Hospedar sala**. O endereço dele na rede local aparece no alto da sala, e um clique o copia.
3. Os demais colam esse endereço e escolhem **Entrar por endereço**.
4. Fora da rede local, a conexão depende de o roteador e o firewall do anfitrião permitirem tráfego para a porta UDP escolhida. Nesse caso, use o IP público do anfitrião.

</details>

### Como funciona o grupo

- **Herói:** comece com um novo ou traga o de um save pelo botão **Herói**. O de save leva nível, subclasse, moedas e melhorias, e guarda o que ganhar. O novo dura só aquela partida.
- **Entrada na cripta:** quem usa o portal chama o grupo, que parte junto depois de três segundos.
- **Aliado caído:** fique ao lado dele por alguns segundos para levantá-lo com metade da vida. Vencer a sala também levanta todos. O grupo só perde quando todos caem.
- **Recompensas:** experiência, moedas e baús valem para todos. Os inimigos ficam mais resistentes conforme o tamanho do grupo.
- **Portões:** quando alguém cruza um portão longe dos outros, o grupo tem quatro segundos para se reunir antes de seguir.
- **Conexão:** quem sair ou cair pode entrar de novo com a partida em curso. Se o anfitrião sair, a partida termina, e os heróis de save ficam guardados.
- **Pausa:** o menu não para o jogo, porque os outros continuam jogando.

## Classes

| Classe | Função | Arma | Especial |
| --- | --- | --- | --- |
| **Dreadknight** | Tanque | Espada e escudo | **Investida:** atropela inimigos e ganha uma barreira. |
| **Nightblade** | Assassino | Adagas | **Passo Vazio:** avanço cortante, invulnerável por um instante. |
| **Deadeye** | Distância | Arco | **Marca:** o alvo marcado recebe 50% mais dano. |
| **Warlock** | Magia em área | Cajado | **Explosão Oca:** projétil que explode. |
| **Templar** | Suporte e cura | Maça e relicário | **Chama Sagrada:** área que cura e queima. |
| **Berserker** | Dano em área | Machados duplos | **Fúria:** cada morte aumenta o dano e a velocidade. |

### Subclasses

Os inimigos da cripta e da Fronteira dão experiência, e cada nível aumenta o dano em 4%, até o nível 20. No nível 10, você escolhe uma subclasse entre as outras cinco classes, e o especial muda. A ordem importa: Dreadknight com Warlock é diferente de Warlock com Dreadknight. A escolha vale até o fim daquela partida salva.

![Tela de escolha de subclasse, com as cinco opções do Berserker e a descrição de Bladestorm](docs/images/subclasses.png)

Níveis, especiais e subclasses funcionam na cripta e na Fronteira, e as curas, auras e barreiras de grupo alcançam os aliados no modo online.

<details>
<summary>Ver as 30 híbridas</summary>

**Dreadknight**

| Subclasse | Híbrida | Efeito |
| --- | --- | --- |
| Nightblade | **Voidreaver** | A investida vira um teleporte em cadeia que golpeia vários inimigos. Matar devolve a energia. |
| Deadeye | **Dragoon** | Arremessa uma lança que puxa o inimigo até você. |
| Warlock | **Runeblade** | Os golpes acumulam runas que explodem sozinhas em uma onda ao redor. |
| Templar | **Doomguard** | Aura que reduz o dano do grupo e cura a cada inimigo derrotado. |
| Berserker | **Juggernaut** | A investida termina em um impacto. Quanto mais atingidos, maior a barreira. |

**Nightblade**

| Subclasse | Híbrida | Efeito |
| --- | --- | --- |
| Dreadknight | **Bladedancer** | Turbilhão de adagas em movimento. Cada morte acelera golpes e passos. |
| Deadeye | **Phantom Stalker** | Fica invisível. O primeiro golpe causa dano triplo em alvo marcado. |
| Warlock | **Mirage** | Deixa clones de sombra que repetem seus golpes. |
| Templar | **Soulreaper** | Rouba vida dos inimigos. Ao matar, cura o aliado mais ferido. |
| Berserker | **Bloodfang** | O avanço deixa cortes que sangram. Morte por sangramento devolve a energia. |

**Deadeye**

| Subclasse | Híbrida | Efeito |
| --- | --- | --- |
| Dreadknight | **Ironstrider** | Rajadas em leque enquanto anda. Acertos de perto recarregam a barreira. |
| Nightblade | **Ghostshot** | Salta para trás, some e solta um tiro que atravessa todos na linha. |
| Warlock | **Starbow** | Flechas de energia que perseguem inimigos e se dividem. |
| Templar | **Dawnstrider** | Flechas de luz que ferem inimigos e curam aliados. |
| Berserker | **Predator** | Cada morte acelera os disparos. No auge, cada tiro sai triplicado. |

**Warlock**

| Subclasse | Híbrida | Efeito |
| --- | --- | --- |
| Dreadknight | **Spellblade** | Lâmina arcana de longo alcance. Cada feitiço lançado dá um escudo. |
| Nightblade | **Voidwalker** | Abre duas fendas, teleporta entre elas e amaldiçoa quem estiver perto. |
| Deadeye | **Stormcaller** | Marca os alvos em volta e faz raios caírem sobre todos. |
| Templar | **Chronomancer** | Desacelera o tempo em uma área e restaura a energia dos aliados. |
| Berserker | **Chaosborn** | Feitiços seguidos ficam mais fortes e baratos, ao custo de um pouco de vida. |

**Templar**

| Subclasse | Híbrida | Efeito |
| --- | --- | --- |
| Dreadknight | **Crusader** | Avança com a maça, atordoa inimigos e dá escudo aos aliados. |
| Nightblade | **Inquisitor** | Condena um alvo: sofre dano crescente e explode em cura ao morrer. |
| Deadeye | **Herald** | Planta um estandarte que aumenta o dano do grupo. |
| Warlock | **Starseer** | Chuva de estrelas que fere inimigos e cura aliados. |
| Berserker | **Martyr** | Gasta um coração para fortalecer o grupo. Inimigos derrotados o devolvem. |

**Berserker**

| Subclasse | Híbrida | Efeito |
| --- | --- | --- |
| Dreadknight | **Warbringer** | Salta sobre os inimigos com um impacto e ganha barreira por alvo atingido. |
| Nightblade | **Bladestorm** | Gira com os machados enquanto anda, mais rápido a cada morte. |
| Deadeye | **Headhunter** | Lança machados que atravessam inimigos e voltam para a mão. |
| Warlock | **Thunderlord** | Os golpes soltam raios que saltam entre inimigos. |
| Templar | **Zealot** | Envolto em chamas, queima ao redor e rouba vida de quem arde. |

</details>

O menu **Personagens** permite visualizar as skins de cada classe. As skins extras aparecem bloqueadas nesta versão. Em **Configurações**, você pode ajustar a tela cheia, reduzir as animações e controlar separadamente o volume da música e dos efeitos.

## Controles

| Ação | Teclado e mouse | Controle |
| --- | --- | --- |
| Mover | WASD ou setas | Analógico esquerdo ou direcional |
| Esquivar | Espaço | A |
| Atacar | J ou clique esquerdo | X |
| Especial (gasta energia) | C, K ou clique direito | RB |
| Beber poção | Z ou Q | B |
| Jogar bomba | X | LB |
| Usar o portal, abrir o baú, coletar, falar com o mercador ou treinar | E | Y |
| Abrir o menu da partida | Esc | Start |

A esquiva consome energia, que se recupera com o tempo. Especial, poção e bomba funcionam na cripta e na Fronteira. O portal do santuário leva à cripta e a mesa de armas abre a câmara de treino. A passagem à direita leva à Fronteira no modo offline e ao treino no modo online.

## Roadmap

- [x] Movimentação 2D omnidirecional, esquiva e minimapa do santuário.
- [x] Primeira versão de The Hollow Gate e câmara de treino com combate em tempo real.
- [x] Seis classes, saves locais e lobby cooperativo para até quatro jogadores.
- [x] Fase 1 completa, com inimigos, armadilhas, chefão e cutscenes.
- [x] Níveis e 30 combinações de classe e subclasse na cripta.
- [x] Fronteira em mundo aberto, com coleta, moedas, mercador e melhorias permanentes.
- [x] Fase 1 cooperativa para até quatro jogadores.
- [ ] Geração procedural de masmorras.
- [ ] Fronteira no modo online.
- [ ] Novas fases, criaturas e chefões.
- [ ] Equipamentos com raridades e maior variedade de armas.
- [ ] Expansão do santuário e do conteúdo das classes.

## Estrutura do projeto

O jogo usa **Godot Engine 4** e **GDScript**, com **Git** e **GitHub** para versionamento. **Aseprite** e **LibreSprite** são opções para editar os recursos em pixel art.

| Caminho | Conteúdo |
| --- | --- |
| `assets/` | Sprites, fontes, trilhas e efeitos sonoros. |
| `scenes/` | Cenas do menu principal, de The Hollow Gate, da cripta e da Fronteira. |
| `scenes/crypt/` | Peças reutilizáveis: portão, baú, pilar, tocha, armadilha, inimigos e herói. |
| `scenes/crypt/rooms/` | As cinco salas, editáveis no Godot com camadas de tiles. |
| `scenes/wilds/` | Mapa da Fronteira, objetos, pontos de coleta e inimigos. |
| `scripts/` | Gameplay, interface, perfis e conexão online. |
| `scripts/crypt/` | Regras da cripta: salas, combate, inimigos, câmera e mapa da masmorra. |
| `scripts/wilds/` | Regras da Fronteira: bandos, coleta, loja e interface. |
| [docs/images/](docs/images/) | Capturas da pré-alfa usadas neste README. |

<details>
<summary>Como editar uma sala da cripta</summary>

1. Abra uma cena de `scenes/crypt/rooms/`. Pinte o cenário nas camadas `Ground`, `Walls`, `Decorations`, `Obstacles` e `Foreground`.
2. Coloque pilares, vasos e baú em `Sorted/Props` e armadilhas em `Traps`.
3. Cada marcador em `Spawns` cria um inimigo. Os metadados `kind` (`skeleton`, `shield`, `spirit`, `altar` ou `guardian`) e `wave` (a partir de 0) definem qual e quando.
4. A ordem e as ligações entre as salas ficam em `scripts/crypt/dungeon_plan.gd`. A rota dos inimigos é recalculada quando a sala abre.

</details>

<details>
<summary>Como editar o mapa da Fronteira</summary>

1. Abra `scenes/wilds/wilds_map.tscn`. O terreno fica nas camadas de tiles, e os objetos, em `Sorted/Props`.
2. Cada marcador em `Spawns` é um bando. Escolha `kind` (`slime`, `wolf`, `raider`, `brute`, `wisp` ou `alpha`) e `amount` no Inspetor.
3. Se mover objetos sólidos ou água, limpe a propriedade **Navigation Polygon** do nó `Navigation`. A rota dos inimigos será recalculada quando o mapa abrir.
4. O minimapa é a imagem `assets/sprites/wilds/minimap.png` e precisa ser atualizado à parte.

</details>

## Como contribuir

1. Abra uma issue para propor mudanças ou relatar um problema. Para bugs, inclua os passos para reproduzir e o resultado esperado.
2. Crie uma branch a partir de `develop` e faça commits pequenos, com um propósito por commit.
3. Abra um pull request para `develop` com a descrição da mudança e os testes realizados. Inclua capturas quando a mudança for visual.

<details>
<summary>Convenções de branches e commits</summary>

| Branch ou prefixo | Uso |
| --- | --- |
| `main` | Versão estável. |
| `develop` | Integração do desenvolvimento. |
| `feature/` | Novas funcionalidades. |
| `fix/` | Correções de bugs. |
| `assets/` | Criação e atualização de recursos visuais. |

Use [Conventional Commits](https://www.conventionalcommits.org/pt-br/v1.0.0/) com escopo opcional.

```text
feat(combate): adicionar ataque básico
fix(energia): limitar recuperação ao valor máximo
docs: atualizar os controles
refactor(inventario): simplificar a troca de equipamentos
chore: atualizar arquivos de configuração
```

</details>

## Créditos da equipe

Os nomes e as funções serão adicionados quando forem confirmados.

## Licença

A definir.
