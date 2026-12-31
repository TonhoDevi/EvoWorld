# Contrato de gameplay (Marco 0)

EvoWorld é um jogo contemplativo de influência e evolução. Este documento fixa
o contrato entre simulação, regras de jogo e interface. Tudo aqui vive em
`src/gameplay/` e não depende de `Node`: roda no headless e nos testes.

## Princípios

- A simulação científica continua sendo a fonte da verdade. O jogo só **observa
  fatos** (eventos) e **oferece poucas intervenções** (Sussurrar, pressão, editor).
- A interface nunca aplica regra biológica: cria comandos e lê resultados.
- Nenhuma opção de jogador expõe população livre, 10, 180 ou 1000. O teto
  técnico `ScenarioCatalog.INTERNAL_MAX_POPULATION = 180` existe só para testes
  e saves antigos.

## Estados da sessão

`GameSessionState.Mode`: `OBSERVE`, `INTERVENE`, `JOURNAL`, `PHOTO`, `EDIT`.

| De | Para | Regra |
|---|---|---|
| OBSERVE ↔ INTERVENE | livre | alterna o foco da HUD |
| OBSERVE/INTERVENE → JOURNAL/PHOTO/EDIT | permitido | guarda `previous_mode` |
| JOURNAL/PHOTO/EDIT → qualquer outro | **bloqueado** | só `leave_overlay()` volta ao modo anterior |

Modos de sobreposição nunca empilham e **não persistem** no save: a sessão
restaurada começa em `OBSERVE`. Quem congela o relógio em Diário, fotografia e
edição é o controlador (`main.gd`); o estado apenas descreve o modo.

## Cenários e Sandbox

`ScenarioCatalog` descreve dados puros:

| Id | Título | Criaturas | Seed |
|---|---|---|---|
| `foundation` | Fundação | 2 (1 par) | 4242 |
| `four_pairs` | Quatro Pares | 8 (4 pares) | 7311 |
| `living_island` | Ilha Viva | 24 | 9127 |
| `first_divergence` | Primeira Divergência | 45 | 5521 |

Sandbox oferece apenas **8 / 24 / 45** criaturas, sem objetivos e sem falha.
Valores inválidos viram o menor preset. `GameSession.start_scenario(id)` e
`GameSession.start_sandbox(population, recipe, life_form, seed)` montam o
`SimulationCore` e aplicam `ObservationScenario.arrange_pairs` quando o
cenário pede pares.

## Eventos de jogo

`GameEvents` define ids estáveis (texto) e `GameEventLog` guarda um buffer
circular de 256 eventos com `seq` crescente. Consumidores guardam o último
`seq` lido. `totals` acumula contagens por id e sobrevive à rotação, então
objetivos como "2 sussurros" não se perdem. `GameSession.collect_events()`
converte fatos da simulação (nascimentos, mortes, diário de linhagens) em
eventos e é idempotente.

## Influência

`InfluenceSystem` é um livro-caixa. Só há **três fontes**, todas raras e
idempotentes (cada chave rende uma única vez):

| Fonte | Ganho | Observação |
|---|---|---|
| Primeira decisão observada | 1 | teto de 3 por dia |
| Divergência confirmada | 5 | por ramo de linhagem |
| Nascimento sob pressão | 2 | por descendente |

Saldo máximo 30; saldo cheio não queima a chave. Custos: Sussurrar 2, pressão
evolutiva 4. Valores iniciais para calibrar com dados reais; ficam em
constantes do próprio sistema. Não há ganho por clique, por tempo parado ou por
evento duplicado. O save rejeita saldo que não bate com `ganho − gasto`.

## Sussurrar curiosidade

`WhisperCommand` (dados) → `WhisperSystem.submit` → `WhisperResult`. A primeira
falha da cadeia decide o resultado e **nenhuma falha cobra Influência**:

1. pedido bem formado — `INVALID`
2. criatura viva e adulta — `CREATURE_UNAVAILABLE`
3. necessidade crítica (≥ 95%) — `CRITICAL_NEED`: a necessidade sempre vence
4. já ouvindo outro sussurro ou limite global — `COOLDOWN`
5. cooldown da dupla criatura+alvo — `COOLDOWN`
6. alvo conhecido pela criatura — `NO_KNOWN_TARGET` (sem verificador, falha fechada)
7. Influência suficiente — `INSUFFICIENT_INFLUENCE`

O sussurro nunca teletransporta nem altera vida, posição ou meta: registra uma
intenção temporária (`active_whispers`) que o seletor de objetivos lê como
**bônus de interesse**, nunca como ordem. Se uma necessidade crítica surgir
durante o efeito, o sussurro termina como `INTERRUPTED`. Cada comando gera
exatamente um resultado inicial e, se aceito, um final (`COMPLETED` ou
`INTERRUPTED`), sempre no `GameEventLog`.

## Save

`GameSessionState.serialize()/restore()` valida antes de trocar o estado: em
falha nada muda. Os campos `active_whispers`, `whisper_cooldowns`, `pressure` e
`journal_state` já fazem parte do contrato; o save v8 do projeto os incorporará.
