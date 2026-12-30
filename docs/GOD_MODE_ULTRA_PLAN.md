# EvoWorld — Plano God Mode Ultra

**Atualizado:** 2026-12-29  
**Status:** aprovado para planejamento e execução incremental  
**Autoridade:** decisões aprovadas pelo usuário em 2026-12-29  
**Fonte histórica:** [Baixar EvoWorld_MASTER_PLAN.md](../Baixar%20EvoWorld_MASTER_PLAN.md)

## 1. Resumo executivo

O EvoWorld já passou da fase de protótipo técnico para a fase de construção de
um simulador God Mode jogável. O núcleo determinístico, a simulação headless, o
mundo 3D isométrico, a população configurável, o save/load e uma base visual low-poly
low-poly existem e possuem evidência de teste.

O próximo salto não é apenas “mais capacidade”. O objetivo é transformar a
simulação em um mundo onde:

- cada criatura possui um objetivo legível e ações coerentes;
- necessidades e prioridades competem por decisão de forma explicável;
- hábitos, memória e território persistem ao longo do tempo;
- corpos, cores e comportamentos mudam entre gerações;
- clima, terreno, alimento e competição produzem pressão seletiva;
- o jogador intervém com ferramentas de God Mode e observa causa/consequência;
- a interface revela evolução, linhagens, famílias e regiões sem cobrir o mundo.

O plano preserva o princípio do projeto: o mundo continua determinístico,
testável e desacoplado da renderização. Não se adiciona complexidade que apenas
pareça inteligente sem produzir comportamento ou evidência verificável.

## 2. Decisão de escopo

O documento mestre original descreveu um MVP de três dias em 2D. Essas decisões
serviram como base e continuam válidas para:

- simulação separada de apresentação;
- execução headless;
- determinismo por seed;
- uma evolução comprovada por dados, não declarada;
- ausência de Python/PyTorch/RL individual no núcleo;
- sem Node por célula ou criatura;
- limites e testes obrigatórios.

As decisões seguintes foram aprovadas posteriormente e substituem as limitações
de apresentação e de conteúdo do MVP:

- Godot 4.8, Renderer Compatibility.
- Mundo 3D isométrico/top-down, low-poly de era PS2, fantástico-naturalista.
- Terreno triangular contínuo sobre grade ecológica.
- Até 1000 indivíduos no alvo de desempenho local.
- Múltiplas espécies, predadores, ecologia expandida e God Mode entram por fases.
- A visualização deve evidenciar evolução morfológica, não apenas mudança
  interna de rede neural.

## 3. Norte do produto

### Frase do produto

> Um simulador God Mode onde o jogador cria pressões ambientais e observa como
> corpos, comportamentos, famílias, territórios e habitats mudam ao longo das
> gerações.

### Pilares

1. **Comportamento causal**  
   O jogador entende por que um animal está fazendo algo.

2. **Evolução visual**  
   A seleção natural aparece em corpo, cor, padrão, locomoção e adaptação.

3. **Mundo que responde**  
   Terreno, clima e intervenção produzem mudanças ecológicas observáveis.

4. **Intervenção sem roteirização**  
   O God Mode altera condições; ele não finge evolução ou sucesso.

5. **Leitura e contemplação**  
   A interface revela quando pedida e desaparece quando o mundo deve falar.

6. **Escala verificável**  
   1000 criaturas, determinismo e performance são medidos; não prometidos.

### Loop principal

```text
observar mundo
→ localizar uma linhagem, espécie ou problema ecológico
→ intervir por ferramenta
→ ver necessidades e territórios reagirem
→ avançar o tempo
→ comparar gerações e regiões
→ salvar, repetir ou testar outra intervenção
```

### Não objetivos

- Não é um simulador biológico cientificamente completo.
- Não é um jogo de comando militar de unidades.
- Não é treino individual por reforço.
- Não é uma rede neural substituindo decisões legíveis.
- Não é uma enciclopédia de conteúdo com centenas de espécies sem profundidade.
- Não é um mundo 3D com física complexa, fluidos ou rig por criatura.
- Não é uma afirmação de inteligência geral ou evolução comprovada.

## 4. Direções aprovadas

### Comportamento e IA

- Arquitetura híbrida:
  - Utility AI escolhe um objetivo;
  - máquina de estados executa uma ação coerente;
  - a rede neural/genoma ajusta risco, curiosidade, socialidade, agressividade,
    fidelidade territorial, mobilidade e preferências.
- Compromisso médio com o objetivo:
  - reavaliar em intervalos ou mudanças relevantes;
  - emergência pode interromper uma ação.
- Baixa aleatoriedade:
  - a reprodução causal importa mais que movimentos imprevisíveis;
  - ruído serve a pequenas variações, não à escolha do objetivo.
- Estados visíveis:
  - planejando, buscando, viajando, comendo, bebendo, descansando, escondendo,
    seguindo parceiro, acasalando, fugindo, cuidando e morrendo.
- Hábitos/território:
  - locais de comida, água, rotas, abrigo, perigo e relações são lembrados;
  - familiaridade e preferência persistem;
  - território e defesa dependem da espécie.
- Seleção de alvo:
  - distância, qualidade, segurança, familiaridade, ocupação e personalidade.

### Evolução visual

- Traços herdáveis iniciais:
  - tamanho;
  - cor;
  - manchas/listras;
  - comprimento das pernas;
  - forma e velocidade de locomoção;
  - cauda;
  - orelhas/chifres/crista;
  - pelagem/penas;
  - ossatura robusta ou ágil;
  - olhos/sensores;
  - forma do focinho/crânio;
  - especialização térmica;
  - gordura/armazenamento.
- Mutações:
  - pequenas e frequentes em intervalo controlado;
  - raros saltos visuais de mutação;
  - nenhum salto fora dos limites da espécie ou do contrato 3D.
- Pressões seletivas:
  - alimento e água;
  - temperatura/chuva;
  - relevo/terreno;
  - competição;
  - predador;
  - doença/imunidade;
  - custo energético do corpo;
  - camuflagem;
  - preferência sexual;
  - cuidado parental.
- A visualização deve responder “o que mudou?” e “por que pode ter sido
  selecionado?”, sem afirmar causalidade sem experimento.

### Mundo e conteúdo

- Biomas derivados de altitude, umidade, temperatura, água e solo.
- Primeiros habitats:
  - floresta temperada;
  - pradaria;
  - pântano;
  - planalto/terreno rochoso;
  - semiaridez;
  - região fria.
- Conteúdo começa com variações da espécie atual.
- Segundo herbívoro antes de predador.
- Predador só entra quando presas, fuga, alerta e rota segura funcionam.
- Direção visual: PS2 low-poly fantástico-naturalista.
- Mapa equilibrado por nível de zoom.
- Câmera isométrica com rotação suave.
- Somente o indivíduo selecionado recebe o máximo de detalhe.

### God Mode

Ferramentas-alvo:

- relevo;
- água e rios;
- alimento/vegetação;
- chuva/seca;
- temperatura;
- introdução de espécie;
- mutação;
- doença/cura;
- catástrofe;
- migração;
- inspeção de criatura, família, linhagem e território.

Intervenção nunca edita regras diretamente fora do domínio. UI cria um comando;
o domínio valida, aplica e registra.

## 5. Linha de base atual

O repositório já possui:

- núcleo fixo em microbatches;
- simulação headless;
- 3D e câmera;
- terreno triangular/chunks;
- instancing;
- fisiologia;
- reprodução e mutação;
- rede 16→6→4 recorrente;
- cache espacial;
- save versionado;
- UI, startup, inspector e ferramentas básicas;
- suite integrada;
- benchmark headless e frame profiler;
- medição local de 1000 criaturas.

As principais lacunas do próximo ciclo são:

- decisão de objetivos legível;
- persistência de intenção;
- memória/hábitos;
- território;
- personalidade e espécie;
- fenótipo herdável visível;
- biomas derivados do terreno;
- segunda espécie e predador;
- ferramentas God Mode amplas;
- overlays e analytics;
- refatoração dos módulos que cresceram demais.

## 6. Arquitetura alvo

```text
src/
  core/
    SimulationCore
    FixedStepClock
    CommandBus
    SimulationEvents
  creatures/
    CreatureState
    CreatureSystem
    creature_memory/
    behavior/
      UtilityGoalSelector
      ActionStateMachine
      ActionExecutor
      BehaviorConfig
    personality/
  evolution/
    Genome
    GeneticsSystem
    Phenotype
    SpeciesDefinition
    SexualSelection
    MutationCatalog
  ecology/
    ResourceField
    TerritorySystem
    DiseaseSystem
    FamilySystem
    PredatorPreySystem
  world/
    WorldGrid
    TerrainFields
    BiomeClassifier
    Hydrology
    Climate
  godmode/
    GodCommand
    TerrainTool
    ClimateTool
    ResourceTool
    SpeciesTool
    MutationTool
    CatastropheTool
  view3d/
    WorldView3D
    CreatureBatchRenderer
    PhenotypeRenderer
    OverlayProvider
  ui/
    HUD
    ToolPalette
    CreatureInspector
    LineageView
    RegionInspector
    EvolutionComparison
  metrics/
    SimulationMetrics
    LineageMetrics
    EvolutionExperiments
```

### Autoridade do domínio

| Camada | Pode decidir |
|---|---|
| Utility AI | objetivo atual |
| Action State Machine | transição e duração da ação |
| Action Executor | efeito mecânico da ação no estado |
| Network/genome | tendência, estilo e parâmetros |
| Renderer | aparência e leitura visual |
| HUD | exibir e emitir comandos |
| God Mode | criar/validar/comandar intervenções |
| Experiments | medir e comparar |

Nenhuma dessas camadas pode editar diretamente o estado interno de outra camada.

## 7. Force task permanente

### Regra de orquestração

- No máximo **4 tarefas de implementação ativas** por vez.
- Cada tarefa recebe diretórios exclusivos.
- Agentes não rodam `git add -A`, `commit` ou `push`.
- O coordenador é o único integrador.
- Revisor adversarial não edita.
- Nenhum agente edita arquivos proibidos, mesmo para “corrigir rapidamente”.
- Mudanças de interface são congeladas antes do merge; depois testes de integração.
- Uma tarefa termina somente com arquivos, testes, comandos, resultados e riscos.

### Papéis

| Papel | Responsabilidade | Escopo de escrita |
|---|---|---|
| Coordenador | plano, dependências, integração, checkpoint | docs/plano e arquivos compartilhados de integração |
| Arquiteto do núcleo | contratos e fixed-step | `src/core/**` |
| IA comportamental | Utility AI, estados, ações | `src/creatures/behavior/**` |
| Memória/território | memória, hábitos, relações | `src/creatures/**`, `src/ecology/territory/**` |
| Genética/fenótipo | genes, crossover, mutação, visual | `src/evolution/**` |
| Ecologia/mundo | biomas, altitude, água, clima | `src/world/**`, `src/ecology/world/**` |
| Rendering | fenótipo 3D, LOD, ambiente | `src/view3d/**`, `src/shaders/**` |
| UI/God Mode | controles, tools, overlays | `src/godmode/**`, `src/ui/**` |
| Performance | perfis, caches, benchmarks | `tools/performance/**`, arquivos aprovados |
| QA/science | testes, experimentos e alegações | `tests/**`, `docs/EXPERIMENTS.md` |
| Revisor adversarial | bugs e violações de contrato | sem acesso de escrita |

O repositório pode usar menos agentes por rodada; não precisa criar um agente
se o trabalho couber ao coordenador direto.

## 8. Fase 0 — Contratos, refatoração e baseline

### Objetivo

Preparar os módulos para crescimento sem aumentar `main.gd`,
`creature_system.gd`, `world_3d.gd` ou `hud.gd` de forma descontrolada.

### Tarefas

0.1 Registrar o estado atual em documentação e baseline.  
0.2 Definir vocabulário: `goal`, `action`, `state`, `trait`, `phenotype`,
`species`, `memory`, `territory`, `biome`, `pressure`, `intervention`.  
0.3 Extrair comandos God Mode do controller principal.  
0.4 Extrair seleção/câmera de `main.gd` para controladores próprios.  
0.5 Extrair decisão, ação e movimento de `creature_system.gd`.  
0.6 Definir limites de memória, trait, população e história.  
0.7 Congelar RNG e ordem dos sistemas por testes.  
0.8 Atualizar save schema somente depois dos contratos estabilizados.  
0.9 Manter testes de macrostep/microbatch, save, UI e renderer.

### Estado dos contratos

- Contratos iniciais de `goal`, `action`, fenótipo, bioma e intervenção estão
  implementados como módulos headless.
- Os quatro suites focados estão integrados ao runner principal.
- As ferramentas atuais de água e alimento já saem de `main.gd` como comandos
  validados.
- Utility AI e máquina de ação já controlam o ciclo real de criatura; comer,
  beber, descansar e tentar acasalar são efeitos das ações correspondentes.
- Biomas já produzem campos de solo, declividade e capacidade ecológica.
- O schema v3 persiste fenótipo, capacidade-base e intenção comportamental.
  O cache espacial persiste por bucket com lag de revisão, e o histórico de
  terreno seco permite retirar água sem converter floresta ou sequeiro em
  pradaria. Memória, território e espécie continuam dependentes dos próximos
  marcos.

### Dependências

Nenhuma.

### Aceite

- interfaces/owned paths aprovados;
- nenhum teste atual regredido;
- nenhuma rodada cria ciclo de dependência entre render e domínio;
- módulo novo pode ser testado sem Godot scene;
- p95 visual continua ≤ 16,67 ms na configuração registrada.

## 9. Fase 1 — Utility AI e máquina de estados

### Objetivo

Remover prioridades rígidas espalhadas pelo `CreatureSystem` e substituir por
objetivo selecionado por escore, estado persistente e ação mensurável.

### Objetivos iniciais

- escapar/imediata segurança;
- comer;
- beber;
- descansar;
- buscar abrigo;
- regular temperatura;
- explorar;
- buscar parceiro;
- reproduzir;
- curiosidade/brincar.

### Tarefas

1.1 Criar `GoalScored` e tabela de escores.  
1.2 Normalizar urgência de necessidades.  
1.3 Adicionar personalidade ao peso de cada objetivo.  
1.4 Implementar tie-break determinístico.  
1.5 Adicionar compromisso mínimo de objetivo.  
1.6 Definir reavaliação por evento, tempo ou emergência.  
1.7 Criar estado de ação e tabela de transições.  
1.8 Implementar `Seek`, `Travel`, `Consume`, `Rest`, `Flee`, `Explore`,
`Socialize`, `Mate`, `Care`.  
1.9 Expor objetivo, estado, razão e top 3 escores no inspector.  
1.10 Manter a rede neural como moduladora de parâmetros, não como política
opaca total.  
1.11 Adicionar instrumentação “goal flips/minute” e “action interrupted”.  
1.12 Testar seed, batch, pause e save no meio de uma ação.

### Valores iniciais marcados como ASSUMPTION

- compromisso mínimo: 1,5 s de simulação;
- reavaliação normal: 3–6 s;
- emergência pode interromper imediatamente;
- máximo de cinco objetivos avaliados por agente no MVP da fase;
- no máximo uma interrupção não emergencial por reavaliação.

### Aceite

- mesma entrada produz mesmo objetivo e mesmas pontuações;
- criatura não oscila entre comer/beber em poucos frames;
- objetivo conclui ou é interrompido por causa documentada;
- saída neural continua afetando movimento real;
- estado/ação pode ser visto na UI;
- testes preservam população, morte, energia e determinismo.

## 10. Fase 2 — Memória, hábitos e território

**Status:** em execução incremental, com contratos independentes de memória,
território e renderização paralelos.

### Objetivo

Criaturas deixam de reagir somente ao presente e passam a reutilizar
experiências úteis.

### Tarefas

2.1 Criar memória limitada e decaível.  
2.2 Registrar água, alimento, abrigo, perigos, parceiros, familiares e
indivíduos amigáveis/hostis.  
2.3 Registrar resultado da ação: sucesso, falha, custo e segurança.  
2.4 Criar familiaridade de lugar.  
2.5 Criar hábito diário/rotina por satisfação repetida.  
2.6 Criar território individual, familiar ou de grupo conforme espécie.  
2.7 Definir defesa territorial e fuga.  
2.8 Tornar overlay de território e rota opt-in.  
2.9 Limitar memória por tamanho e orçamento de CPU.  
2.10 Integrar território e memória nos scores de Utility AI.  
2.11 Salvar e restaurar memória crítica.  
2.12 Testar 1000 criaturas com memória ativa.

### Gate de performance desta fase

- memória e território só avançam em cadência escalonada no fixed-step;
- nenhum lookup normal percorre todas as criaturas;
- 1000 criaturas mantêm 8–16 registros de memória persistente, no máximo;
- visual e simulação permanecem separados: culling/LOD nunca removem entidades
  do domínio;
- perfil obrigatório em zoom global e zoom próximo.

### Entrega implementada

- memória limitada, decaível e serializável;
- fallback de alvos lembrados após falha da percepção direta;
- falha explícita de memória obsoleta;
- familiaridade por célula e território por owner;
- territorio atualizado em lotes no fim do macrostep;
- save v4 com migração `3→4`;
- teste 1000 criaturas com memória e território determinísticos;
- LOD/culling independente da simulação.

### ASSUMPTION

- 8–16 registros de memória persistente por criatura;
- atualização territorial em batches, não todos os frames;
- esquecimento gradual por idade/tempo sem removals aleatórios;
- familiaridade cresce com sucesso repetido.

### Aceite

- animal revisita local produtivo;
- local perigoso é evitado depois da experiência;
- família pode permanecer próxima a abrigo/território;
- overlay corresponde ao estado salvo;
- memória não cresce sem limite;
- memória não consome RNG de visualização.

## 10A. Checkpoint de jogabilidade — mundo 3D navegável e legível

**Status:** implementado e validado.  
**Motivo:** o mundo possui relevo visual, Utility AI e fenótipo, porém a captura
de playtest ainda mostra três falhas de leitura fundamentais:

1. o relevo existe como campo, mas não é a fonte mecânica principal do terreno;
2. criaturas ainda usam direção direta e estado simulado em baixa cadência,
   produzindo movimento rígido e entradas em água doce;
3. o painel neural permanente ocupa uma fração alta da tela sem explicar a
   relação entre entradas, saída da rede, Utility AI e ação final.

Este checkpoint prepara o mundo para que altura, caminho, movimento e interface
contem a mesma história.

Resultado integrado:

- `height_field` é a única origem mecânica e visual; a malha usa somente uma
  escala global de projeção;
- `raise`, `lower` e `flatten` são comandos God Mode jogáveis;
- água rasa, água profunda, margem e oceano usam um perfil comum de travessia;
- flow fields compartilham cache por categoria e invalidam somente terreno, água
  ou alimento quando o domínio correspondente muda;
- posição lógica permanece fixed-step; LOD interpola posição, yaw e passo;
- o Neural Lab deixou de ser painel permanente, abre sob demanda, pausa e
  restaura execução/foco;
- save v5 migra saves v4 e persiste aptidão de natação e estado de stuck;
- os seis gates OpenGL3 finais passaram em zoom 76 e 28.

### Decisões fechadas pelo playtest de 30/12/2026

- A altura será autoritativa: ela afetará visual, slope, navegação, save e
  biome. Não haverá duas interpretações permanentes de relevo.
- A faixa de relevo será média: legível em zoom global, com subidas, vales e
  encostas bloqueantes sem transformar toda a ilha em falésia.
- O primeiro brush terá `raise`, `lower` e `flatten`. `smooth` fica fora do
  primeiro marco até medir o efeito das três ferramentas.
- Baixar terreno não cria água automaticamente. Água continua sendo uma
  intervenção explícita.
- Água rasa será atravessável, porém lenta e energeticamente custosa.
- Água profunda só será atravessável por criatura com aptidão herdável de
  natação. O oceano continua sendo limite do mundo até existir uma fase
  específica de natação oceânica.
- Uma criatura em célula tornada intransitável não recebe snap/teleporte. O alvo
  é invalidado e, após o brush, a navegação procura a saída segura mais próxima.
- A prioridade de movimento é navegação correta e contínua: flow field/waypoint
  no core, interpolação e animação no renderer.
- O Neural Lab será full-screen, pausado e restaurará o estado anterior ao
  fechar.

### Semântica de água aprovada

| Zona | Regra inicial |
|---|---|
| Solo / margem seca | velocidade normal; pode beber se houver água próxima |
| Água rasa | walk permitido com speed e energy modificados |
| Água profunda sem aptidão | walk bloqueado; buscar margem ou rota alternativa |
| Água profunda com aptidão | atravessável com custo energético maior |
| Oceano | limite do mundo até a futura fase oceânica |

O valor atual `water` em `WorldGrid` será a fonte de profundidade normalizada.
Os limiares exatos de “rasa/profunda” são parâmetros de tuning, não números
genéticos codificados. O gene de natação será normalizado, herdável, mutável e
sem política vencedora embutida.

### 1. Diagnóstico factual do código atual

#### Terreno

- `WorldGrid.height_field` existe, é interpolável e entra no save.
- O gerador define primeiro terreno, água, floresta e seca por umidade e borda,
  e somente depois cria alturas pequenas associadas ao tipo de terreno.
- `World3D` soma ruído macro/fino e amplificações por tipo de terreno durante a
  projeção visual. Portanto parte relevante do relevo é apenas visual e pode
  divergir da altura mecânica.
- Inclinação/bioma já existem, mas movimento ainda não usa altura ou inclinação
  para custo, bloqueio ou rota.
- Não existe ferramenta God Mode funcional para elevar, abaixar ou suavizar
  terreno; `TerraformCommand` permanece contrato, não ferramenta jogável.

#### Movimento e água

- `SimulationCore` usa macrostep de `0,1 s` e seis microbatches. Uma criatura é
  atualizada em seu batch, e a renderização lê/submete posições a cada
  `0,10 s`.
- `World3D` usa a posição final diretamente. Não existe interpolação visual
  anterior→atual, suavização de yaw ou ciclo de passada independente da
  simulação.
- Utility AI escolhe um objetivo, mas a execução do movimento ainda recebe uma
  direção direta do alvo e a mistura com a saída neural.
- Não existe caminho em grade, flow field ou waypoint persistente. Água e relevo
  não dividem a rota em etapas.
- A checagem final de movimento bloqueia oceano, mas não água doce; por isso a
  criatura pode entrar no lago e beber no centro.
- `WorldGrid.is_walkable_at_position()` já define água doce como não transitável,
  mas o movimento ainda não usa esse contrato.
- O sensor fornece o centro de uma célula de água como alvo. Não existe um alvo
  de margem “beber da borda”.

#### Rede neural e explicação

- A arquitetura atual é `16 entradas → 6 ocultos → 4 saídas`.
- As saídas 0 e 1 participam do movimento.
- As saídas 2 e 3 ainda são calculadas, mas não há consumidor ativo delas fora
  do save/visualização.
- Utility AI escolhe `goal` e `action`; a rede não escolhe o objetivo atual.
  Exibir o grafo como se ele governasse toda a decisão seria enganoso.
- `BrainView` desenha 120 conexões sem nomes semânticos dos sensores, valor da
  entrada, contribuição efetiva (`entrada × peso`), significado das saídas ou
  relação com o score Utility AI.
- O painel neural fica sempre visível e reserva largura e altura significativas
  no HUD, mesmo sem uma investigação explícita.

### 2. Princípios de correção

1. **Uma altura, várias projeções.**  
   O `height_field` do domínio será a fonte de verdade. Shader, malha, picking,
   slope, custo de movimento e save leem a mesma altura. Ruído visual restante
   será cosmético e explicitamente não bloqueante.

2. **Gravação física, visual separada.**  
   O núcleo continua determinístico em grade/fixed-step. Interpolação, curva de
   giro, stride, bob, pausa visual e overshoot mínimo pertencem ao renderer.

3. **Objetivo, caminho e condução são camadas diferentes.**  
   Utility AI escolhe o objetivo. Um planejador produz caminho/waypoints. Uma
   camada de steering produz velocidade segura. A rede neural modula estilo,
   não ultrapassa água, parede ou slope bloqueante.

4. **Profundidade produz acesso, custo e risco.**  
   Água rasa pode virar célula transponível, porém com custo e velocidade
   explícitos. Água profunda só entra na rota quando a criatura satisfaz a
   aptidão de natação. A ação de beber pode mirar margem ou água rasa acessível;
   nenhuma criatura “teleporta” para o centro do lago.

5. **Neural Lab é um contexto de estudo.**  
   O grafo não é HUD permanente. Ao abrir, o jogo pausa, o modal ganha foco,
   apresenta uma fotografia coerente da decisão e restaura o estado de execução
   ao fechar.

### 3. Arquitetura proposta

```text
WorldGrid/TerrainFields
  altura, slope, walkability, shoreline
        │
NavigationFieldSystem
  água/comida/abrigo, custo de terreno, flow fields
        │
CreatureBehaviorController
  objetivo (Utility AI) + alvo
        │
MovementPlanner
  waypoint + steering + stuck guard
        │
CreatureSystem
  posição lógica determinística
        │
CreatureMotionRenderer
  posição interpolada, yaw, step/bob, LOD
```

UI futura:

```text
HUD mínimo
  inspector compacto
  botão “Neural Lab”
        │
NeuralLabOverlay (modal + pausa)
  Decision | Inputs | Network | Evolution
```

Nenhum Node será criado por criatura. O fluxo de MultiMesh/LOD atual permanece.

### 4. Fase A — Terreno 3D autoritativo e ferramentas God Mode

#### Tarefas

A.1 Separar elevação macro, microvariação e nível da água na geração.  
A.2 Mover a escala do relevo para configuração de domínio/render, sem ruído
visual desconhecido pelo core.  
A.3 Implementar `raise`, `lower` e `flatten` no `TerraformCommand`.  
A.4 Pincel com raio, falloff e intensidade, com pré-visualização no cursor.  
A.5 Recalcular somente células afetadas, vizinhos e dirty chunks.  
A.6 Atualizar slope, biome, capacidade de recursos e walkability localmente.  
A.7 Definir regra para criatura presente em célula tornada intransitável.  
A.8 Persistir brush result e campo de altura no schema de save posterior.  
A.9 Atualizar picking para trabalhar na altura nova sem alterar regras de
seleção.  
A.10 Validar seed, save, 1000 entidades e performance de edição.

#### Gate

- subir/baixar altera o mesmo valor usado pelo ray, save, slope e movimento;
- editar uma célula nunca cria diferença não reproduzível entre headless e 3D;
- debaixo de um brush, a malha não é reconstruída globalmente a cada frame;
- pico visual e prazo econômico não tornam `height_field` apenas decorativo.

### 5. Fase B — Navegação, margem da água e steering

#### Tarefas

B.1 Fazer `CreatureSystem` usar `WorldGrid.is_walkable_at_position()`.  
B.2 Marcar células de margem bebível e converter alvo de água → margem segura.  
B.3 Criar campos de navegação cacheados para água, alimento e abrigo.  
B.4 Recomputar campos somente em revisão de terreno/recurso, em batch limitado.  
B.5 Adicionar custo de slope e células bloqueadas; impedir cortar esquina inválida.  
B.6 Para alvo dinâmico, usar waypoints locais ou path request com limite de
expansões.  
B.7 Adicionar steering de separação em buckets, sem O(N²).  
B.8 Evitar água, encosta excessiva e criatura parada usando prioridades,
não soma de vetores que se anulem.  
B.9 Detectar stuck e reprojetar alvo em `1–2 s` de simulação.  
B.10 Expor path, waypoint e razão do bloqueio no inspector/debug overlay.

#### Defaults aprovados

- água rasa transponível com custo;
- água profunda bloqueada sem aptidão de natação;
- oceano continua fronteira do mundo;
- beber em margem ou água rasa dentro de raio pequeno configurável;
- max slope por espécie/body plan, não global eterno;
- campo de navegação compartilhado por categoria;
- path requests de alvo dinâmico escalonados;
- exploração neural permanece, mas nunca vence um obstáculo.

### 6. Fase C — Movimento contínuo e legível

#### Tarefas

C.1 Manter estado lógico de posição no fixed-step e histórico visual separado.  
C.2 Interpolar `previous/current position` em render 30–60 Hz conforme LOD.  
C.3 Interpolar yaw pelo caminho mais curto, limitado por turn speed.  
C.4 Analisar velocidade visual, virada e passo sem alterar energia/genoma.  
C.5 Animar pernas por fase de movimento no shader ou buffers visuais.  
C.6 Reduzir bob/stride em LOD2 e manter silhueta no zoom global.  
C.7 Preservar seleção e ray pick na posição visual atual.  
C.8 Evitar “deslizar” ao descansar, consumir ou morrer.  
C.9 Medir teleporte visual, inclinação de corpo e atraso máximo de render.  
C.10 Testar 0,25×, 1× e 4× sem mudar a semântica da simulação.

#### Aceite

- nenhuma criatura muda de transform por salto maior que o deslocamento
  permitido do passo sem interpolação;
- movimento LOD0 é contínuo em 60 Hz e LOD1/LOD2 usa cadência menor medida;
- corpo acompanha a inclinação local sem atravessar a malha;
- pausa e Neural Lab congelam posição e animação;
- 1000 entidades permanecem dentro do gate de p95.

### 7. Fase D — Neural Lab útil e pausado

#### Tarefas

D.1 Remover o painel neural permanente do HUD.  
D.2 Adicionar CTA compacto no inspector: “Abrir Neural Lab”.  
D.3 Abrir modal full-screen ou quase full-screen, pausar simulação e trancar
foco/inputs ao modal.  
D.4 Ao fechar, restaurar exatamente o estado de pausa anterior.  
D.5 Mostrar seleção de criatura congelada: ID, seed, step, geração, goal, action,
target, memória/path source.  
D.6 Exibir os 16 sensores com nome, valor normalizado, faixa e explicação.  
D.7 Mostrar Utility AI: top 3 goals, scores, histerese, compromisso e razão.  
D.8 Mostrar rede: entrada, oculto, saída, ativação e contribuição efetiva.  
D.9 Destacar apenas top-K conexões e permitir selecionar um neurônio/saída.  
D.10 Nomear as quatro saídas e separar:
`movimento X`, `movimento Y`, `modulador de descanso`, `modulador social`.  
D.11 Até que saídas 2 e 3 sejam integradas, marcá-las honestamente como
“calculada, ainda sem efeito mecânico”.  
D.12 Mostrar “mente e experiência” em três blocos:

- **Agora:** objetivo, ação, alvo, score, caminho, urgências e razão da escolha;
- **Memória/Hábito:** locais produtivos, falhas, confiança, familiaridade,
  territórios e tentativas recentes;
- **Tendências genéticas:** curiosidade, risco, sociabilidade, territorialidade,
  mobilidade e natação, com indicação do que é herdado e do que é mutação.

D.13 Comparação pai/filho entra em uma seção separada de evolução, nunca como
afirmação de aprendizado individual. Pesos neurais mudam entre gerações; durante
a vida, memória e hábito mudam sem treinar/regravar a rede.  
D.14 Testar 1280×720, 1920×1080 e ultrawide, mouse e teclado.

#### Modelo de informação

```text
Entradas perceptuais
→ Utility AI: o que a criatura quer
→ Navigation: para onde ela pode ir
→ Rede: como ela modula direção/estilo
→ Steering: qual velocidade segura resultou
→ Ação: o que realmente aconteceu
```

Essa cadeia deve impedir que peso, score e ação sejam confundidos.

O laboratório deve responder três perguntas em linguagem clara:

1. **“O que ela está pensando agora?”**  
   Meta, ação, alvo, scores e obstáculo dominante.
2. **“O que ela já aprendeu?”**  
   Memórias, sucesso/falha, familiaridade e hábitos da vida atual.
3. **“Como a personalidade/evolução moldam isso?”**  
   Tendências herdadas, peso neural, mutação e diferença entre gerações.

“Aprendeu” será usado para memória e hábito da vida atual. “Evoluiu” será usado
para alteração genética entre gerações. A UI não chamará ambas as coisas de
aprendizado.

### 8. Ordem recomendada de integração

```text
1. contrato de relevo autoritativo
2. brush de altura + save/bioma/slope
3. walkability + shoreline + flow field
4. stuck guard + steering local
5. interpolação/turn/stride
6. Neural Lab modal e instrumentação
7. polish visual, tutorial e perfil final
```

Terreno vem antes de pathfinding; pathfinding vem antes de animação. O Neural Lab
pode ser construído em paralelo assim que o snapshot de decisão estiver estável.

### 9. Métricas de aceite

- `0` entradas em água rasa/profunda quando a aptidão e o custo não permitem;
- `0` entradas em oceano até existir a fase oceânica;
- `100%` dos alvos de água resolvem para margem ou ponto walkable;
- distância percorrida continua positiva em cenários com obstáculo;
- stuck count não cresce sem limite;
- ações completas têm razão observável: sucesso, alvo perdido, perigo ou
  compromisso;
- deslocamento visual não apresenta salto discreto de `0,10 s`;
- abrir/fechar Neural Lab restaura running/paused sem mudar clocks;
- os 16 inputs aparecem com nome, unidade e valor;
- o top 3 Utility scores fecha com objetivo escolhido;
- saída neural 2/3 nunca é apresentada como causa mecânica antes de ser usada;
- a UI diferencia memória aprendida em vida de genoma evoluído entre gerações;
- 1000 criaturas, p95 ≤ `16,67 ms`, p99 ≤ `33,33 ms`;
- save, seed, headless e 3D produzem o mesmo estado lógico.

### 10. Riscos e decisões ainda abertas

- Converter altura em mecânica pode exigir save v5 e alterar biomas existentes.
- Elevação extrema pode criar ilhas desconexas; precisa de soft-lock/route check.
- Flow fields reduzem trabalho, mas precisam invalidar por revisão correta.
- Interpolação deve permanecer puramente visual; caso contrário pode quebrar
  determinismo de save/replay.
- Separação de agentes pode melhorar legibilidade, mas precisa de limite local.
- Abrir Neural Lab durante setup, load ou mutation exige política de modal stack.

As respostas do playtest devem decidir amplitude do relevo, regra de água,
prioridade de suavidade versus precisão e quantas ferramentas de terreno entram
no primeiro marco.

## 11. Fase 3 — Personalidade, espécie e fenótipo visual

### Objetivo

Tornar evolução observável em silhueta, cor, proporção, movimento e adaptações.

### Tarefas

3.1 Definir `SpeciesDefinition` com body plan e limites.  
3.2 Separar genótipo de fenótipo.  
3.3 Adicionar genes de tamanho, cor, padrões, pernas, cauda, orelhas/chifres,
pelagem/penas, ossatura, olhos e focinho.  
3.4 Adicionar genes térmicos, gordura e custo metabólico.  
3.5 Adicionar genes comportamentais: curiosidade, risco, socialidade,
agressividade, territorialidade, mobilidade, cuidado parental e aprendizagem.  
3.6 Implementar crossover e mutação pequenos e raros.  
3.7 Definir mutações extremas raras, dentro de limites da espécie.  
3.8 Mapear fenótipo para `MultiMesh`/material/variante sem alterar RNG de
simulação.  
3.9 Criar `LOD0`, `LOD1` e `LOD2` por body plan.  
3.10 Criar retrato determinístico do indivíduo.  
3.11 Criar comparação pais/filho e linhas do tempo.  
3.12 Testar herança visual e bounds.

### Critérios de evolução

- filho fica reconhecível como combinação dos pais;
- irmãos podem variar sem perder espécie;
- mutação rara produz diferença nítida;
- tamanho/força/resistência alteram custo ou capacidade real;
- traço puramente cosmético é marcado como cosmético;
- visual não depende de Node por criatura.

## 12. Fase 4 — Geografia, clima e biomas consequentes

### Objetivo

Fazer o mapa surgir de altitude, umidade, temperatura e hidrologia, não de manchas
aleatórias.

### Pipeline

```text
ruído/tectônica
→ altitude
→ inclinação
→ oceano/rios/lagos
→ umidade
→ temperatura
→ classificação de bioma
→ vegetação/alimento/abrigo
→ presença e pressão ecológica
```

### Tarefas

4.1 Definir campos de altitude, umidade e temperatura.  
4.2 Definir formação costeira, bacia e rio.  
4.3 Implementar classificador de bioma.  
4.4 Implementar floresta temperada.  
4.5 Implementar pradaria.  
4.6 Implementar pântano.  
4.7 Implementar planalto/área rochosa.  
4.8 Implementar semiaridez.  
4.9 Implementar área fria.  
4.10 Relacionar vegetal, alimento e abrigo ao bioma.  
4.11 Relacionar travessia/custo metabólico ao relevo.  
4.12 Relacionar temperatura à fisiologia/tamanho.  
4.13 Manter transições e fronteiras suaves no visual.  
4.14 Rodar sweep de seeds e validar proporção mínima/máxima dos biomas.

### Regras de guardrail

- bioma não existe só porque foi pintado;
- água deve ter origem hidrográfica ou preset claramente documentado;
- árvore, planta e alimento não aparecem em qualquer célula sem restrição;
- clima não altera regras fora do fixed-step;
- qualquer biome precisa de papel ecológico antes de arte.

## 13. Fase 5 — Primeira expansão de espécies

### Objetivo

Testar pressão ecológica real sem dezenas de espécies.

### Subfase 5A — Diversificação da espécie atual

- variações ecológicas por clima/bioma;
- variantes de locomoção;
- variação de corpo robusto/ágil;
- hábitos territoriais ou migratórios;
- preferência por alimento/horário.

### Subfase 5B — Segundo herbívoro

`[ASSUMPTION]` Criar uma espécie-pivô “browser” com dieta distinta:

- come menos grama e mais folhas/frutos;
- prefere habitats com vegetação maior;
- possui metabolismo, tamanho e reprodução próprios;
- compete parcialmente, não totalmente, com a espécie atual.

### Aceite

- nichos não são intercambiáveis;
- espécie pode coexistir;
- limites populacionais independentes;
- competição pode surgir sem script de superioridade;
- desempenho permanece dentro do orçamento.

## 14. Fase 6 — Predador, presa e fuga

### Objetivo

Adicionar predação somente após fuga, alerta e ambiente funcionarem.

### Tarefas

6.1 Definir espécie predadora com sensores e custo.  
6.2 Implementar alerta, fuga, esconderijo e distância segura.  
6.3 Implementar ataque, perseguição, captura e desistência.  
6.4 Implementar custo energético do predador.  
6.5 Separar morte por predador de fome, idade e doença.  
6.6 Adicionar medo/memória de área de risco.  
6.7 Exibir evento sem criar efeito visual excessivo.  
6.8 Validar que predador não cria só “morte aleatória”.

### Regra de entrada

Não iniciar predador enquanto:

- presa não foge de forma coerente;
- não existem rotas e abrigo;
- a UI não diferencia causas de morte;
- um teste não comprova ação de evasão repetível.

## 15. Fase 7 — Família, socialidade e cuidado

### Objetivo

Tornar linhagens e relações visíveis e relevantes.

### Tarefas

7.1 Registrar pais/familiares e eventos.  
7.2 Implementar reconhecimento parental.  
7.3 Implementar ninho/abrigo familiar.  
7.4 Implementar cuidado parental com custo.  
7.5 Implementar filhotes dependentes.  
7.6 Implementar grupo/rebanho por espécie.  
7.7 Implementar relações amistosas/hostis.  
7.8 Criar overlay de família/território.  
7.9 Exibir árvore filogenética com retratos.  
7.10 Medir sobrevivência com e sem cuidado parental.

## 16. Fase 8 — Ferramentas God Mode

### Ferramentas por ordem de entrega

1. Ferramentas atuais:
   - selecionar;
   - água;
   - alimento.
2. Terreno:
   - elevar;
   - abaixar;
   - suavizar;
   - pintar areia/solo/rocha.
3. Água:
   - rio;
   - lago;
   - drenagem;
   - salinidade.
4. Ecologia:
   - planta;
   - seca;
   - chuva;
   - temperatura;
   - fertilidade.
5. Vida:
   - introduzir espécie;
   - curar;
   - infectar;
   - alterar fertilidade;
   - mutar.
6. Catástrofes:
   - incêndio;
   - inundação;
   - frio intenso;
   - seca prolongada;
   - doença localizada.
7. Observação:
   - raio/área;
   - picker de célula;
   - apply preview;
   - undo/redo se viável.

### Contrato do comando

Cada ferramenta usa:

```text
id
parâmetro
área
intensidade
custo opcional
validadores
eventos produzidos
efeitos imediatos/por passo
```

UI nunca escreve diretamente no `WorldGrid`, criatura ou clima.

## 17. Fase 9 — HUD, overlays e experiência de observação

### Objetivo

Mostrar evolução e consequência sem esconder o mundo.

### Always-on HUD

- tempo;
- população;
- births/deaths;
- alerta ecológico mínimo;
- ferramenta ativa;
- estado de seleção.

### Overlays opcionais

- território;
- água/umidade;
- temperatura;
- bioma;
- risco/doença;
- traços médios;
- linhagens;
- memória/rotas.

### Painéis por demanda

- Creature Inspector;
- Region Inspector;
- Lineage View;
- Species Overview;
- Evolution Comparison;
- World Event Timeline.

### Comportamento UX

- overlays nunca interceptam clique onde não devem;
- painel opaco bloqueia o mundo;
- modal de setup pausa/restaura o estado;
- seleção e câmera persistem;
- UI do indivíduo aparece na escala selecionada;
- zoom define nível de detalhe visual.

## 18. Fase 10 — Laboratório evolutivo

### Objetivo

Comparar populações e intervenções com método claro.

### Tarefas

10.1 Definir métricas por geração, espécie, bioma e linhagem.  
10.2 Comparar população inicial, descendentes e baseline.  
10.3 Registrar distribuição de cada traço.  
10.4 Executar pares de seed equivalentes.  
10.5 Exportar JSON/CSV.  
10.6 Criar relatório automático de observação/hipótese/conclusão.  
10.7 Criar timeline de intervenção antes/depois.  
10.8 Mostrar população média, custo energético e sobrevivência.  
10.9 Validar que o render não muda a simulação.  
10.10 Permitir reprodução de seed/preset exatos.

### Regras científicas

- não chamar tendência pequena de evolução comprovada;
- não misturar métrica de FPS com métrica evolutiva;
- não ocultar seeds negativas;
- declarar controles;
- não usar movimento roteirizado para esconder falha da rede;
- diferenciar observação, hipótese e conclusão.

## 19. Fase 11 — Visual e conteúdo PS2 low-poly

### Objetivo

Transformar o protótipo visual em um mundo fantástico-naturalista coeso com
legibilidade de silhueta de PS2, geometria econômica, textura estável e LOD.

### Tarefas

11.1 Consolidar style guide, paleta e escala.  
11.2 Dar silhueta única por espécie/body plan.  
11.3 Melhorar olhos, cauda, pernas, crista e pelagem.  
11.4 Usar cor e padrão como herança visual.  
11.5 Melhorar transição de água, praia, rio e lago.  
11.6 Melhorar floresta, gramado, pântano, rocha e frio.  
11.7 Ajustar fog, dither seletivo e iluminação ao estilo PS2 low-poly.  
11.8 Criar animações simples por estado.  
11.9 Adicionar áudio discreto por eventos/ambiente.  
11.10 Criar modo foto/cinematográfico.  
11.11 Revisar visual em 720p, 1080p e ultrawide.  
11.12 Verificar legibilidade em zoom global e individual.

### Direção visual complementar aprovada

- LOD0 para indivíduo selecionado e câmera próxima;
- LOD1 para média distância;
- LOD2 para zoom global;
- somente instâncias no volume visível ampliado entram nos MultiMeshes;
- cabeça, tronco, pernas, cauda e cor devem continuar identificáveis no LOD2;
- draw calls, primitivas visíveis, instâncias submetidas e culling precisam ser
  observáveis pelo profiler.

### Estado técnico inicial

- LOD0: 139 triângulos;
- LOD1: 53 triângulos;
- LOD2: 19 triângulos;
- 16 px de margem de culling;
- seleção força LOD0 e não altera estado de domínio;
- perfil expõe totais visíveis, culled, triângulos estimados e zoom.

### Evidência de performance inicial

Em 30/12/2026, 1000 criaturas passaram em seis runs OpenGL3: três em zoom 28
e três em zoom 76. O pior p95 medido foi `11.715 ms`, abaixo do orçamento de
`16.67 ms`. No zoom 76, 945 instâncias usaram LOD1 e 55 usaram LOD2, com
51.130 triângulos estimados de criaturas. No zoom 28, 474–476 entidades ficaram
fora da submissão visual por culling, sem sair da simulação.

## 20. Fase 12 — Performance, release e qualidade

### Orçamento

- 1000 criaturas no cenário registrado;
- p95 ≤ 16,67 ms na máquina alvo;
- p99 ≤ 33,33 ms;
- nenhum Node por criatura/célula;
- draw calls dentro do baseline;
- memória history limitada;
- nenhum crescimento por save ou frame;
- build Godot abre sem erros críticos.

### Tarefas

12.1 Perfil release-like.  
12.2 Benchmarks de 60/100/250/500/1000.  
12.3 Três runs por configuração.  
12.4 Benchmark de UI aberta e overlays.  
12.5 Benchmark por espécie/população.  
12.6 Smoke headless/renderer.  
12.7 Testes de save antigo/corrupto.  
12.8 Testes de determinismo microbatch.  
12.9 Testes de UI, foco e input.  
12.10 Exportação Windows.  
12.11 Documentação de hardware e limites.  
12.12 Changelog e release checkpoint.

## 21. Task force por fase

### Onda 1 — Fase 0 e Fase 1

1. Coordenador/arquitetura.
2. Core behavior/Utility AI.
3. Testes de determinismo e performance.
4. Revisor adversarial.

### Onda 2 — Fases 2 e 3

1. Memória/território.
2. Genética/fenótipo.
3. Render de criatura.
4. QA de save e evolução.

### Onda 3 — Fases 4 e 5

1. Mundo/biomas.
2. Ecologia/espécies.
3. Visual de ambiente.
4. Testes de seed e desempenho.

### Onda 4 — Fases 6 e 7

1. Social/predação.
2. Família/reprodução.
3. God tools.
4. QA de regras e intervenções.

### Onda 5 — Fases 8, 9 e 10

1. UI/overlays.
2. Analytics/linhagens.
3. Visual QA.
4. Experimentos e honestidade.

### Onda 6 — Fases 11 e 12

1. Art/polish.
2. Audio/feel.
3. Performance/release.
4. Revisor final.

## 22. Ordem obrigatória de integração

```text
contratos
→ testes
→ Utility AI
→ memória
→ genética/fenótipo
→ biomas
→ espécie adicional
→ predador
→ God tools
→ overlays e analytics
→ polish
→ release
```

Nenhuma onda posterior deve integrar antes de a anterior ter:

- interface estável;
- testes verdes;
- benchmark mínimo;
- documentação atualizada;
- revisão adversarial.

## 23. Matriz de risco

| Risco | Probabilidade | Impacto | Mitigação |
|---|---:|---:|---|
| Utility AI compete com rede neural | alta | alto | autoridade e score separados por contrato |
| Memória/território aumenta O(N²) | média | alto | buckets, limites, cadência |
| Fenótipo custa draw calls | alta | alto | MultiMesh, atlas, LOD |
| Biomas viram manchas decorativas | alta | alto | classificação por campos e testes |
| Segunda espécie quebra seed/save | média | alto | species ID, migrations e fixtures |
| Predador causa extinção artificial | alta | alto | gate de fuga antes da introdução |
| UI esconde o mundo | alta | médio | HUD contextual e overlays opcionais |
| God tools permitirem estado inválido | média | alto | comandos validados/atômicos |
| Evolução visual vira mutação aleatória | média | alto | pressão, custo e dados comparáveis |
| Documentos divergem do código | alta | médio | sync a cada marco |

## 24. Critério de saída por marco

Cada marco somente é concluído quando:

1. possui objetivo e efeito visível/jogável;
2. usa a mesma seed de forma determinística;
3. possui teste headless relevante;
4. possui teste de 1000 entidades quando entra no caminho quente;
5. possui test de save/restore quando altera estado persistido;
6. possui UI/overlay somente se necessário;
7. possui documentação atualizada;
8. não aumenta erro crítico, p95 ou crescimento de população;
9. passa revisão adversarial;
10. possui comandos/resultados reais no handoff.

## 25. Próximo checkpoint recomendado

**Checkpoint A — Behavior Kernel**

Entregar apenas:

- `UtilityGoalSelector`;
- estados `Idle`, `SeekFood`, `SeekWater`, `Travel`, `Consume`, `Rest`,
  `Explore`, `SeekMate`;
- score/razão no inspector;
- compromisso médio;
- baixa aleatoriedade;
- testes determinísticos;
- benchmark de 1000.

Este é o próximo passo recomendado porque corrige a maior lacuna percebida
sem introduzir novas espécies, predadores ou ferramentas complexas.

## 26. Fonte das decisões

- arquivo mestre;
- feedback aprovado sobre comportamento, evolução visual e God Mode;
- respostas de discovery sobre Utility AI híbrida;
- preferência por baixa aleatoriedade e causalidade;
- preferência por bioma/conteúdo dependente de espécie;
- prioridade em seleção visual, linhagem, território e competição;
- medições atuais do projeto;
- revisão adversarial e suites existentes.

Valores numéricos marcados como `[ASSUMPTION]` ainda podem ser ajustados por
playtest sem alterar a arquitetura.
