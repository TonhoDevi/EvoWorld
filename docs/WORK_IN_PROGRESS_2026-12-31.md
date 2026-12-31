# EvoWorld - snapshot de trabalho em andamento

Data do snapshot: 2026-12-31.

Este documento registra onde a implementação foi interrompida por decisão do autor. Ele
não descreve uma versão estável nem substitui o plano aprovado. O snapshot foi publicado
para preservar o código e as referências visuais produzidas até aqui.

## Resumo executivo

- O projeto evoluiu para o contrato de gameplay contemplativo planejado: Fundação,
  cenários, Sandbox, receitas de ilha, Influência, eventos, Sussurrar, modos de sessão,
  Diário, edição de mundo exclusiva e feedback em mundo.
- O trabalho foi dividido entre agentes em áreas separadas. Todos os 11 agentes da onda
  ativa foram cancelados antes de entregar um relatório final; portanto, várias alterações
  estão materializadas, mas algumas integrações ficaram incompletas.
- A compilação estática e os shaders passam. A suíte integrada não está verde.
- Não houve commit ou publicação automática antes deste snapshot.

## Estado dos agentes

| Agente | Estado ao parar | Escopo |
| --- | --- | --- |
| ecology-agent | cancelado | Instintos ecológicos por forma de vida |
| geometry-agent | cancelado | Geometria, anatomia e corpo das criaturas |
| recipes-agent | cancelado | Receitas determinísticas de ilha |
| menu-agent | cancelado | Entrada, cenários e Sandbox |
| hud-agent | cancelado | HUD mínima, cartões, dock e Diário |
| objectives-agent | cancelado | Objetivos e economia de Influência |
| save-agent | cancelado | Estado de gameplay e save v8 |
| terrain-agent | cancelado | Terreno, materiais, atmosfera e vegetação v2 |
| feel-agent | cancelado | Feedback em mundo, câmera e áudio |
| split-neural-lab | cancelado | Divisão do Neural Lab |
| split-ecology-nav | cancelado | Divisão de territórios e navegação |
| contract-review | concluído | Revisão adversarial do contrato |

## O que já ficou no código

### Contrato de gameplay

- Novos módulos em `src/gameplay/` para eventos, sessão, cenários, Influência, objetivos,
  Sussurrar e persistência.
- O Marco 0 (`gameplay-contract-v2`) foi concluído e documentado.
- Antes da integração final, `tests/gameplay/test_game_contract.gd` havia validado 51 casos.
- O snapshot atual usa módulos mais estritos para validação e ainda contém uma divergência
  de expectativa no teste de reembolso.

### Mundo e visual

- Receitas e geração de mundo começaram a ser separadas em `src/world/recipes/` e
  `src/world/world_recipe.gd`.
- A geometria de criaturas passou a usar módulos em `src/3d/creatures/`, incluindo planos
  corporais e rig articulado.
- Terreno e efeitos visuais começaram a ser extraídos para `src/3d/terrain/` e
  `src/3d/feedback/`.
- Há novos shaders de partículas, anéis e fio de Sussurro.
- Foram adicionadas capturas de antevisão das receitas boreal, desértica, savana, temperada
  e tropical, além de capturas de criaturas e ilha.
- Houve mudanças em água, vegetação, criatura e câmera, mas as capturas novas ainda precisam
  ser comparadas, documentadas e aprovadas visualmente.

### Interface e fluxo

- Há módulos novos de HUD em `src/ui/hud/`, menu em `src/ui/main_menu/`, ajustes de
  evolução e configurações.
- O fluxo de aplicação começou a ser extraído para `src/app/`.
- Parte do Neural Lab foi movida para `src/ui/neural_lab/panels/` e `snapshot/`.
- A integração final entre menu, `main.gd`, HUD e `GameSession` não terminou.
- Alguns testes antigos esperam o fluxo anterior, o que explica várias falhas de UI.

### Ecologia, save e dados

- Diferentes formas de vida possuem módulos novos em `src/creatures/behavior/instincts/`.
- Há mudanças experimentais em comportamento, Utility AI, sensores, memória e sistema de
  criaturas.
- O save começou a guardar componentes do gameplay v8.
- Migração, validação e round-trip devem ser considerados em andamento, apesar de as
  suítes antigas de save terem passado.

## Revisão adversarial concluída

A revisão do contrato encontrou 11 pontos. Nove foram encaminhados aos agentes de
objetivos/save; dois dependem do marco funcional do Sussurro.

Principais riscos:

1. Fundação ainda pode não conceder Influência ao observar decisões.
2. Contagem de eventos ainda pode variar conforme o agrupamento do avanço.
3. O Sussurro não está funcional de ponta a ponta.
4. Emergência térmica ainda precisa bloquear/interromper Sussurrar.
5. Reembolso, economia, sequência de eventos e IDs de comando precisam de validação final
   de restore/idempotência.

## Refatoração de arquivos grandes

Foi criada `tools/check_file_sizes.gd`. Medição deste snapshot:

- 264 arquivos GDScript.
- 10 arquivos acima do limite duro de 1000 linhas.
- 5 arquivos acima do limite suave de 600 linhas.

Os maiores:

| Arquivo | Linhas |
| --- | ---: |
| `src/3d/world_3d.gd` | 3638 |
| `src/creatures/behavior/creature_behavior_controller.gd` | 1846 |
| `src/creatures/creature_system.gd` | 1603 |
| `src/ui/neural_lab/neural_lab.gd` | 1460 |
| `src/ecology/territory/territory_system.gd` | 1435 |
| `src/save/save_validator.gd` | 1367 |
| `main.gd` | 1219 |
| `src/navigation/navigation_field_system.gd` | 1214 |
| `tests/behavior/test_behavior_integration.gd` | 1190 |
| `src/ui/hud.gd` | 1063 |

As refatorações do Neural Lab, território e navegação foram iniciadas, mas ficaram
interrompidas. O gate `--strict` ainda não foi ativado.

## Validação executada

Com Godot 4.8 stable:

```text
tools/check_project.gd
264 scripts, 3 scenes, 0 failures

tools/check_shaders.gd
7 shaders, 0 failures

tools/check_file_sizes.gd
264 files, 10 acima de 1000, 5 acima de 600

tests/test_runner.gd
38 suites passadas, 8 falhas
```

Falhas integradas registradas:

- Game contract: 50 passaram, 1 falhou (`refund restores spend`).
- Frame profile compatibility: erros de execução no perfil headless.
- 3D foundation: falhas no fluxo inicial de menu.
- UI layout suite.
- Menu and settings.
- Discovery playthrough.
- Main playability.
- Main 3D scene smoke: `screen_router.gd` sem `new_world_requested` quando `main.gd`
  conecta o fluxo.

Os testes de save, comportamento, memória, território, genética, linhagens, comandos de
God Mode, rendering de criatura, LOD, rig, mundo, navegação e editor passavam dentro da
suíte.

## Pendências para a continuação

1. Reintegrar `main.gd` ao novo fluxo de menu, session e HUD.
2. Fechar o contrato e os testes do Sussurro.
3. Corrigir a economia de Influência e a validação completa de reembolso/restore.
4. Separar os módulos restantes e reduzir monólitos abaixo de 1000 linhas.
5. Validar as cinco receitas com capturas comparáveis.
6. Revisar visualmente criaturas, terreno, água, vegetação e feedback.
7. Fechar e testar o editor exclusivo.
8. Rodar novamente a suíte completa após a integração.
9. Atualizar os documentos finais somente depois de o comportamento estar estabilizado.

## Arquivos temporários

Os rascunhos `_scratch_*.gd` criados por agentes foram removidos antes da publicação. O
relatório e os artefatos visuais úteis permanecem no snapshot.
