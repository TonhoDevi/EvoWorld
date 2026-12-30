# EvoWorld — Instrucoes permanentes do GitHub Copilot

## Referencia principal

- Leia integralmente `EvoWorld_MASTER_PLAN.md` antes de qualquer implementacao.
- Neste workspace, o plano recebido existe atualmente como `Baixar EvoWorld_MASTER_PLAN.md`; nao renomeie nem substitua esse arquivo sem autorizacao.
- Em caso de conflito entre uma instrucao curta e o plano mestre, pare e explique o conflito antes de alterar o projeto.
- Nao altere decisoes aprovadas sem justificativa tecnica objetiva e aprovacao explicita.

## Objetivo e limite atual

- A entrega do MVP ocorre em tres dias.
- A prioridade e um mundo vivo e evolutivo enxuto, nao um ecossistema biologicamente realista.
- No esta permitido implementar predadores, multiplas especies, clima, RL individual, Python/PyTorch, 3D ou ecologia avancada antes da validacao do nucleo.
- Nao exponha secrets, tokens, credenciais ou dados sensiveis.
- Nao publique, faca push, abra PR ou envie dados a sistemas externos sem autorizacao.

## Arquitetura obrigatoria

- Separe estado e regras de simulacao de renderizacao e interface.
- A simulacao deve possuir um ponto de entrada deterministico, independente de `Node`, suficiente para executar testes e modo headless.
- Use composicao e dados simples; evite Node por celula ou por criatura sem evidencia de necessidade.
- Modulos centrais:
  - `SimulationCore`: clock fixo e orquestracao dos sistemas.
  - `WorldGrid`: terreno, agua e alimento renovavel.
  - `CreatureState` e `CreatureSystem`: estado e ciclo de vida.
  - `SensorSystem`: observacoes normalizadas.
  - `NeuralController`: rede pequena, feedforward e deterministica.
  - `GeneticsSystem`: reproducao, heranca e mutacao controlada.
  - `SimulationMetrics`: contadores e metricas objetivas.
  - `ExperimentRunner`: execucao headless comparavel por seed.
  - `WorldView` e `HUD`: representacao visual e controles.
- A UI pode observar o estado, mas nao deve aplicar diretamente regras biologicas.
- O experimento headless nao pode depender de sprites, TileMap visual, camera ou cenas 2D.

## GDScript e Godot

- Use Godot 4.x e GDScript tipado.
- Habilite tipagem explicita em parametros, retornos, membros quando ajudarem o contrato e sinais.
- Prefira nomes claros em ingles para classes, metodos e arquivos; comentarios em portugues sao aceitos.
- Use `class_name` somente quando o tipo precisar ser compartilhado de forma simples.
- Prefira recursos e structs simples a hierarquias complexas.
- Use `PackedVector2Array` ou arrays tipados apenas onde tiverem vantagem clara; evite otimizacoes prematuras.
- Mantem uma unidade fixa de tempo da simulacao separada do frame renderizado.
- Acoplamento com engines deve ficar nas camadas visual/controller.
- O Renderer Compatibility e o ponto de partida, salvo mudanca aprovada.

## Simulacao e ciencia

- Energia, sede, idade, morte, reproducao e consumo de recursos devem ter regras explicitas.
- Agua adicionada pelo usuario deve afetar mecanicamente hidratacao, passagem ou outra consequencia documentada.
- A rede neural deve participar da decisao real de movimento; nao existe apenas como demonstracao.
- Genoma, mutacao e selecao nao podem conter uma estrategia vencedora codificada.
- A reproducao deve ter custo, limites e regras configuraveis de populacao.
- Seed fixa deve produzir o mesmo estado em uma mesma plataforma e conjunto de regras.
- Compare populacao inicial e descendentes em seeds equivalentes; nao invente melhora sem dados.
- Separe metricas evolutivas de metricas de desempenho.
- Diferencie observacao, hipotese e conclusao em docs e reports.

## Qualidade

- Alteracoes devem ser pequenas, revisaveis e cobertas pelo menor teste relevante.
- Nao adicione testes apenas para cobrir constantes ou detalhes triviais.
- Adicione testes para regras biologicas, reproducao, mutacao, limites, determinismo e consumo de recursos.
- Validacoes obrigatorias por marco: projeto abre no headless do Godot, testes passam, nenhum erro critico aparece e a documentacao da mudanca foi atualizada.
- Nao alegue que um teste passou sem executar a verificacao correspondente.
- Antes de concluir, apresente os comandos executados e os resultados reais.
- Corrija loops, vazamento de memoria e crescimento populacional antes de ampliar o visual.
- Limites de populacao devem ser configuraveis e nunca permitir crescimento descontrolado.
- Nao maquie falhas da neuroevolucao com movimentos roteirizados.

## Documentacao

- Mantenha README para instalar, executar e reproduzir.
- Mantenha `docs/ARCHITECTURE.md`, `docs/EVOLUTION.md` e `docs/EXPERIMENTS.md`.
- Use comentarios apenas onde a logica ou o algoritmo nao forem autoexplicativos.
- Registre defaults, limites, formulas e trade-offs de engenharia.

## Git

- Trabalhe por marcos pequenos em commits separados somente quando o usuario autorizar commitar.
- Nao execute reset, checkout destrutivo, push, merge ou rebase sem autorizacao.
- Nunca remova ou sobrescreva arquivos preexistentes.
- Verifique `git status` antes e depois de qualquer alteracao.

## Agentes e dependencias

- Para qualquer tarefa de desenvolvimento de jogos, use primeiro a skill `router` de `.agents/skills/router/` e siga a skill especializada indicada.
- Use apenas as skills do pacote de gamedev que sejam diretamente relevantes ao trabalho; nao habilite ou execute integracoes externas sem necessidade.
- Quando a tarefa envolver desempenho, use `performance-optimization` e valide qualquer mudanca com baseline e repeticao.
- Quando a tarefa envolver GDScript, use `godot-gdscript`, `godot-gdscript-headless-testing` e a skill Godot especifica da area.
- Quando a tarefa envolver visual, use `game-visuals`/`create-game-assets` junto com `godot-shaders` ou `godot-tilemap` apenas quando forem tecnicamente necessarias.
- Prefira instrucoes nativas do Copilot VS Code a agentes e skills redundantes.
- Nao instale ECC integralmente nem conte centenas de skills/hooks como solucao.
- Uma skill externa deve ser pequena, auditada e demonstravelmente necessaria.
- Nao crie custom agents enquanto nao houver suporte confirmado pela versao/extensao ativa.
- Se custom agents forem criados, use um conjunto minimo: implementacao, arquitetura/ciencia e revisao adversarial.
