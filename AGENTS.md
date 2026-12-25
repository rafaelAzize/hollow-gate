# Hollow Raid

## Revisão das mudanças do jogo

Ao concluir uma alteração no projeto, delegue uma revisão independente a um agente de QA antes de entregar. Peça ao revisor que confira as mudanças da sessão e o comportamento afetado, incluindo arquivos novos ainda sem commit. A revisão trabalha em modo de leitura, com testes locais que preservem os saves existentes.

Peça ao revisor que compare a mudança com o comportamento anterior e use os fluxos normais do jogo. Conforme o escopo, verifique:

- Inicialização e importação do projeto no Godot.
- Menu, classes, controles, configurações, áudio e transições entre cenas.
- Criação, continuidade e recuperação de saves offline, usando dados de teste isolados.
- Lobby, desconexão e sincronização cooperativa. Use duas instâncias locais se a mudança atingir o modo online.
- Combate, colisões, inimigos e mudanças de área.
- Referências a recursos, tamanho dos arquivos e coerência do README com o estado jogável.

Para cada problema, registre a gravidade, o arquivo e a linha, como reproduzir e o efeito para o jogador. Declare os testes realizados e os comportamentos que não puderam ser verificados. A pessoa ou o agente responsável pela alteração resolve os problemas dentro do escopo, repete os testes afetados e inclui o resultado da revisão na entrega.
