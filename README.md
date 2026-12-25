# Hollow Raid

> Enter together. Survive the darkness.

<!-- Inserir o banner oficial do Hollow Raid aqui quando o arquivo estiver disponível. -->

**Status do projeto · Pré-alfa**

## Sobre o jogo

Hollow Raid é um jogo independente de ação roguelite 2D, com perspectiva top-down e ambientação medieval de fantasia sombria. A proposta combina exploração de masmorras, combate dinâmico e multiplayer cooperativo online para até quatro jogadores.

A direção visual prevê pixel art 2D, sprites de personagens animados, cenários construídos com tilesets e iluminação dinâmica 2D. A paleta terá preto, roxo, cinza e dourado, com uma interface minimalista.

## Mecânicas planejadas

- **Exploração.** Partir de **The Hollow Gate**, o santuário inicial, e usar o minimapa para se orientar em masmorras geradas proceduralmente.
- **Combate.** Mover-se em qualquer direção, enfrentar criaturas controladas por IA e derrotar chefões em tempo real com armas brancas, mágicas e de longo alcance.
- **Equipamentos e progressão.** Coletar itens de diferentes raridades, organizá-los no inventário, desenvolver habilidades especiais e manter avanços entre expedições.
- **Cooperação.** Formar grupos online de até quatro jogadores para combinar personagens, classes e habilidades enquanto administram vida, armadura e energia.

<!-- Inserir capturas de tela e GIFs de gameplay aqui quando houver material disponível. -->

## Tecnologias

![Godot Engine 4](https://img.shields.io/badge/Godot_Engine-4-51366D?style=flat-square&logo=godotengine&logoColor=white)
![GDScript](https://img.shields.io/badge/GDScript-51366D?style=flat-square)
![Aseprite ou LibreSprite](https://img.shields.io/badge/Aseprite_ou_LibreSprite-B89A56?style=flat-square)
![Git](https://img.shields.io/badge/Git-45424A?style=flat-square&logo=git&logoColor=white)
![GitHub](https://img.shields.io/badge/GitHub-17161A?style=flat-square&logo=github&logoColor=white)

## Roadmap de desenvolvimento

- [ ] Movimentação 2D omnidirecional.
- [ ] Combate em tempo real.
- [ ] Multiplayer cooperativo online para até quatro jogadores.
- [ ] Geração procedural de masmorras.
- [ ] Personagens e classes exclusivas.
- [ ] Armas brancas, mágicas e de longo alcance.
- [ ] Sistema de raridade de equipamentos.
- [ ] Inventário.
- [ ] Habilidades especiais.
- [ ] Inimigos com inteligência artificial.
- [ ] Batalhas contra chefões.
- [ ] Sistema de vida, armadura e energia.
- [ ] Progressão permanente entre expedições.
- [ ] Minimapa.
- [ ] Santuário inicial The Hollow Gate.

## Organização dos diretórios

Estrutura sugerida para o projeto Godot.

```text
.
├── README.md
├── project.godot
├── assets/
│   ├── sprites/
│   ├── tilesets/
│   └── audio/
├── scenes/
│   ├── characters/
│   ├── enemies/
│   ├── levels/
│   └── ui/
├── scripts/
├── resources/
└── docs/
    └── images/
```

## Instalação e execução local

A instalação e a execução local estão pendentes de validação. O arquivo `project.godot` ainda não está disponível. Os requisitos e os passos testados serão registrados nesta seção quando o projeto puder ser aberto no Godot.

## Convenções de branches e commits

| Branch ou prefixo | Uso |
| --- | --- |
| `main` | Versão estável. |
| `develop` | Integração do desenvolvimento. |
| `feature/` | Novas funcionalidades. Exemplo `feature/combate-basico`. |
| `fix/` | Correções de bugs. Exemplo `fix/consumo-de-energia`. |
| `assets/` | Criação e atualização de recursos visuais. Exemplo `assets/tileset-do-santuario`. |

Use [Conventional Commits](https://www.conventionalcommits.org/pt-br/v1.0.0/) no formato `tipo(escopo): descrição`. O escopo é opcional.

```text
feat(combate): adicionar ataque básico
fix(energia): limitar recuperação ao valor máximo
docs: atualizar instruções de execução local
refactor(inventario): simplificar a troca de equipamentos
chore: atualizar arquivos de configuração
```

## Como contribuir

1. Registre a proposta ou o bug em uma issue. Para bugs, inclua os passos para reproduzir e o resultado esperado.
2. Crie uma branch a partir de `develop`, com o prefixo adequado à mudança.
3. Faça commits com um propósito claro. Para mudanças de gameplay, teste a cena afetada e registre o cenário de validação.
4. Abra um pull request para `develop`. Resuma as mudanças, vincule a issue relacionada e descreva os testes realizados. Para alterações visuais, inclua capturas quando disponíveis.
5. Solicite revisão antes da integração. Use `main` para versões estáveis.

## Créditos da equipe

Os nomes e as funções da equipe serão registrados nesta seção quando forem confirmados.

## Licença

A definir.
