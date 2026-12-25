# Hollow Raid

> Enter together. Survive the darkness.

![Pré-alfa](https://img.shields.io/badge/Status-Pr%C3%A9--alfa-51366D?style=flat-square)
![Godot Engine 4](https://img.shields.io/badge/Godot_Engine-4-51366D?style=flat-square&logo=godotengine&logoColor=white)
![GDScript](https://img.shields.io/badge/GDScript-45424A?style=flat-square)

[Como jogar](#como-jogar) · [Classes](#classes) · [Controles](#controles) · [Roadmap](#roadmap) · [Como contribuir](#como-contribuir)

**Hollow Raid** é um roguelite de ação 2D independente, com perspectiva top-down, pixel art e fantasia medieval sombria. Na pré-alfa, você já pode explorar **The Hollow Gate**, escolher sua classe e atravessar o portal para testar ataques e esquivas na câmara de treino.

![The Hollow Gate em jogo, com o personagem diante do portal roxo e o minimapa no canto superior](docs/images/the-hollow-gate.png)

<details>
<summary>Ver o menu principal</summary>

![Menu de Hollow Raid com atalhos para Continuar, Modo offline, Modo online, Personagens e Configurações](docs/images/menu-principal.png)

</details>

## Como jogar

1. No gerenciador do **Godot Engine 4**, escolha **Importar** e selecione `project.godot` na pasta do jogo.
2. Abra o projeto e pressione **F5** para iniciar o jogo.
3. Escolha **Modo offline** para jogar sozinho ou **Modo online** para treinar em grupo.

O protótipo foi executado no Godot 4.8 no Windows.

| Modo | O que você pode fazer |
| --- | --- |
| **Offline** | Crie uma partida em um dos três espaços de save ou retome pelo botão **Continuar**. O progresso é salvo automaticamente e também pode ser salvo pelo menu de pausa. |
| **Online** | Hospede ou entre em uma sala de até quatro jogadores por conexão direta. Cada pessoa escolhe sua classe e confirma que está pronta. Quando houver pelo menos dois jogadores e todos estiverem prontos, o anfitrião pode iniciar o treino. |

<details>
<summary>Como conectar ao anfitrião</summary>

1. Uma pessoa escolhe **Modo online → Hospedar sala** e informa a porta UDP. A porta padrão é `7000`.
2. Os demais escolhem **Entrar por endereço** e informam o IP do anfitrião e a mesma porta.
3. Fora da rede local, a conexão depende de o roteador e o firewall do anfitrião permitirem tráfego para a porta UDP escolhida.

</details>

## Classes

| Classe | Estilo de jogo |
| --- | --- |
| **Guerreiro** | Usa espada no corpo a corpo e tem quatro corações. |
| **Mago** | Ataca à distância, tem mais energia e três corações. |
| **Assassino** | Usa adagas, move-se mais depressa, gasta menos energia na esquiva e tem três corações. |

O menu **Personagens** permite visualizar as skins de cada classe. As skins extras aparecem bloqueadas nesta versão. Em **Configurações**, você pode ajustar a tela cheia, reduzir as animações e controlar separadamente o volume da música e dos efeitos.

## Controles

| Ação | Teclado e mouse | Controle |
| --- | --- | --- |
| Mover | WASD ou setas | Analógico esquerdo ou direcional |
| Esquivar | Espaço | A |
| Atacar | J ou clique esquerdo | X |
| Interagir com o portal | E | Y |
| Abrir o menu da partida | Esc | Start |

A esquiva consome energia, que se recupera com o tempo. Aproxime-se do portal para entrar na câmara de treino ou voltar ao santuário.

## Roadmap

- [x] Movimentação 2D omnidirecional, esquiva e minimapa do santuário.
- [x] Primeira versão de The Hollow Gate e câmara de treino com combate em tempo real.
- [x] Três classes iniciais, saves locais e lobby cooperativo para até quatro jogadores.
- [ ] Geração procedural de masmorras e expedições cooperativas.
- [ ] Criaturas com inteligência artificial e batalhas contra chefões.
- [ ] Inventário, equipamentos com raridades e maior variedade de armas.
- [ ] Habilidades especiais, armadura e progressão permanente entre expedições.
- [ ] Expansão do santuário e do conteúdo das classes.

## Estrutura do projeto

O jogo usa **Godot Engine 4** e **GDScript**, com **Git** e **GitHub** para versionamento. **Aseprite** e **LibreSprite** são opções para editar os recursos em pixel art.

| Caminho | Conteúdo |
| --- | --- |
| `assets/` | Sprites, fontes, trilhas e efeitos sonoros. |
| `scenes/` | Cenas do menu principal e de The Hollow Gate. |
| `scripts/` | Gameplay, interface, perfis e conexão online. |
| [docs/images/](docs/images/) | Capturas da pré-alfa usadas neste README. |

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
