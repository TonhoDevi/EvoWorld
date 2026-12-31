# Arquitetura da Etapa 0

## Objetivo

Esta arquitetura visa um MVP de Godot 4.x com GDScript tipado em tres dias. O objetivo nao e construir um framework extensivel nem uma simulacao biologica realista; o objetivo e manter uma separacao clara entre dados da simulacao, regras evolutivas, experimentos e renderizacao.

## Principio central

Toda logica relevante deve depender de classes e dados simples do nucleo. Cenas, sprites, camera, TileMap e controles podem substituir a apresentacao visual sem alterar o resultado das regras.

O modo headless precisa conseguir criar o nucleo, avancar passos deterministas e produzir metricas sem instanciar a interface.

## Estrutura proposta

```text
project.godot
main.tscn
assets/
  sprites/
  terrain/
src/
  core/
    fixed_step_clock.gd
    simulation_core.gd
  world/
    world_grid.gd
    world_edit_controller.gd
  creatures/
    creature_state.gd
    creature_system.gd
  evolution/
    sensor_system.gd
    neural_controller.gd
    genetics_system.gd
  metrics/
    simulation_metrics.gd
    experiment_runner.gd
  rendering/
    world_view.gd
    camera_controller.gd
  ui/
    hud.gd
    inspector.gd
tests/
  unit/
  experiments/
  run_tests.gd
docs/
  ARCHITECTURE.md
  EVOLUTION.md
  EXPERIMENTS.md
  AGENT_STRATEGY.md
  IMPLEMENTATION_PLAN.md
```

Esses nomes sao defaults ajustaveis mediante justificativa. No Dia 1 eles podem ser reduzidos quando uma classe nao tiver responsabilidade independente clara.

## Modulos

### SimulationCore

Orquestra o loop de passos fixos. Recebe sistemas puros ou quase puros e avanca a simulacao em incrementos configuraveis. Nao consulta sprites nem Nodes visuais.

Responsabilidades principais:

- manter o passo fixo;
- chamar sistemas na mesma ordem a cada tick;
- oferecer pausa e limites de velocidade;
- inicializar e avancar o estado reproduzivel.

### WorldGrid

Representa terreno, agua e alimento em uma grade simples. O jogador altera celulas por uma API dedicada, nao manipulando diretamente detalhes internos.

Regras iniciais sugeridas:

- agua no mapa hidrata criaturas e pode bloquear ou limitar movimento;
- alimento renova em taxa configuravel;
- limites do mapa sao aplicados por uma operacao central.

### CreatureState e CreatureSystem

`CreatureState` contem dados por individuo: ID, posicao, energia, sede, idade, geracao, genoma e memoria minima necessaria.

`CreatureSystem` aplica idade, metabolismo, movimento, consumo de agua/alimento, morte e reproducao. Criaturas nao devem depender de Nodes para existir ou evoluir.

Para nao criar um Node por criatura, a apresentacao pode ser feita por um unico renderer/renderer pool ou por instancias limitadas e justificadas. A decisao final de desempenho sera medida.

### SensorSystem

Constroi o vetor de observacoes normalizado em uma ordem fixa. No MVP, sensores devem cobrir energia, sede e direcao/distancia normalizadas de alimento e agua.

Obstaculos podem entrar depois quando houver um custo implementavel e testavel.

### NeuralController

Implementa uma rede feedforward pequena e deterministica. Os pesos fazem parte do genoma.

Contrato inicial:

- entradas normalizadas;
- uma camada oculta pequena configuravel;
- duas saidas de movimento ou direcao/intensidade;
- custo de inferencia conhecido por individuo;
- sem mutacoes aleatorias fora do sistema genetico.

### GeneticsSystem

Responsavel por reproducao, custo, heranca, mutacao e diversidade basica. O gerador pseudoaleatorio deve ser controlado pelo seed da simulacao.

Cada descendente combina ou herda parametros da rede e, opcionalmente, traços como velocidade, metabolismo e percepcao. Todas as taxas sao configuraveis.

### SimulationMetrics e ExperimentRunner

`SimulationMetrics` registra populacao, nascimentos, mortes, geracoes, energia media, sobrevivencia e eficiencia objetiva de recursos obtidos por tempo/energia.

`ExperimentRunner` cria cenarios equivalentes, roda seeds multiplas e compara baseline sem mutacao ou com politica aleatoria somente se isso couber no prazo. O runner roda sem renderizacao.

### WorldView e HUD

`WorldView` traduz o estado em TileMap/sprites e nao decide regras biologicas.

`HUD` implementa pausa, velocidades, ferramentas de agua/alimento, selecao e metricas. O controle temporal nao altera o tamanho ou a semantica dos passos da simulacao.

## Determinismo

- Cada execucao recebe um seed no ponto de entrada.
- O mesmo seed, no mesmo conjunto de sistemas e no mesmo hardware, deve produzir o mesmo estado observavel.
- Acoes de tempo e renderizacao nao alteram o resultado das regras.
- No modo acelerado, multiplos passos fixos podem ser processados por frame sem chamar renderizacao a cada passo.

## Estrategia de desempenho

- Otimizacao de arranjo sera baseada em medicao, nao em previsoes.
- O primeiro lote usa dados simples e iteracao direta.
- TileMapLayer pode representar terreno.
- Evitar Node por celula.
- Evitar Node por criatura ate medir que o custo nao limita o MVP.
- O limite de populacao sera configuravel e protegido por uma regra central.

## Contratos da expansão God Mode Ultra

Os contratos abaixo são independentes de cena e podem ser exercitados
diretamente em testes headless:

- `src/creatures/behavior/` define IDs estáveis, entrada normalizada, seleção
  Utility AI e máquina persistente de ações. O kernel está integrado ao
  `CreatureSystem`.
- `src/evolution/phenotype/` concentra traits morfológicos limitados. `Genome`
  herda, clona, cruza e muta esses dados sem alterar o fluxo RNG legado da rede
  neural. O schema de save v3 persiste os traits, e `World3D` consome somente
  dados visuais sem alterar o estado genético ou biológico.
- `src/world/biomes/` classifica habitats a partir de altitude, relevo, umidade,
  temperatura, solo e água. O classificador é puro e não modifica `WorldGrid`.
  `WorldGrid` materializa IDs, solo, declividade e multiplicadores de capacidade
  derivados, preservando o oceano como sentinela separada.
- `src/godmode/` recebe comandos validados, prepara operações antes da aplicação
  e registra efeitos. Água, alimento, `raise`, `lower` e `flatten` em `main.gd`
  emitem esses comandos ao domínio. Terreno alterado recalcula somente o bairro
  dirty e preserva o campo de água.
- `src/navigation/` expõe perfis de travessia e campos compartilhados para água,
  alimento e abrigo. O módulo não escolhe objetivos nem altera fisiologia.

Esses módulos estabelecem fronteiras de domínio. UI, câmera e renderer não
aplicam regras e `World3D` continua somente como observador do estado.

O `CreatureBehaviorController` integra Utility AI ao fixed-step real: reutiliza
um selector, entrada e score buffer compartilhados; cada criatura persiste apenas
seu estado de ação, compromisso, timer, alvo e razões de decisão. Movimento de
exploração continua vindo da rede neural, enquanto ações direcionadas combinam o
alvo de domínio com flow field, margem segura e uma modulação neural limitada.
Steering valida a aptidão de natação, água, slope e canto diagonal antes de
produzir uma posição lógica.

Na fase 2, cada criatura possui um `MemoryStore` próprio com 12 registros por
default e no máximo 16. O store lembra alimento, água, abrigo, perigo e relações,
decai por delta de simulação e apenas propõe candidatos/evitação à Utility AI.
Alvos diretos continuam prioritários; uma memória só é usada quando a percepção
atual não fornece recurso válido.

`TerritorySystem` é compartilhado pelo `CreatureSystem`, indexado por buckets e
atualizado em lotes no fim do macrostep. Cada criatura possui um owner ID;
familiaridade permanece limitada a 32 células por owner. Memória e território
não chamam renderização, UI ou RNG visual.

O schema de save anterior, v3, persistia fenótipo, capacidade-base, intenção
comportamental e cache sensor com `revision_lag`, mantendo a cadência entre uma
execução contínua e uma retomada.

O schema v4 criou stores vazios e um território válido
para saves anteriores. Saves v4 persistem memória por criatura, origem e ID do
alvo lembrado, pending claims territoriais, cursor de batch e toda a cadência
necessária para retomar um microbatch sem decay multiplicado por seis.

O schema atual é v7. A migração `6→7` persiste a forma de vida do mundo;
saves anteriores adotam mamífero. A migração `5→6` registra origem incompleta sem inventar
pais. Novos saves incluem referências genéticas, IDs, ramos, janelas reprodutivas
e diário. `LineageSystem` recebe eventos do ciclo de vida e consolida ramos
ao final do passo. `LineageMetrics` compara coortes; `DiscoveryController`
consome os snapshots e eventos sem conceder vantagens às criaturas.

A migração `4→5` adiciona `swimming_capacity`, estado de
travamento/repath e invalida caches sensores antigos que apontavam para o centro
de lagos. Altura, água, revisões de terreno/recurso e biomas são restaurados antes
da primeira consulta de navegação. Caches de flow field e posições interpoladas
do renderer são derivados e nunca substituem o estado persistido.

## Testabilidade

Testes unitarios exercitam o nucleo sem cenas:

- limites de mapa;
- consumo de energia e sede;
- reproducao e custo;
- heranca e mutacao;
- morte;
- determinismo por seed;
- consumo de recursos;
- crescimento populacional.

O Godot abre o projeto e o runner headless executa os testes sem window/renderer.

## Decisoes registradas

1. Renderer Compatibility sera usado no inicio.
2. GDScript tipado sera usado sem C# ou extensoes nativas.
3. Sem Python, FastAPI, PyTorch ou outras ferramentas externas no nucleo.
4. O MVP tera uma especie herbivora.
5. O primeiro modelo neural sera pequeno e feedforward.
6. Nao haverah garantia ou afirmacao de comportamento emergente antes dos experimentos.
7. O modo rapido sera limitado pelo desempenho medido, nao por uma promessa fixa como 100x.

## Fundacao 3D isometrica

A direcao 3D aprovada substitui a apresentacao 2D por uma cena 3D top-down isometrica no `main.tscn`. A mudanca visual nao altera as regras da simulacao:

- `main.gd` instancia o `SimulationCore` existente e avanca o nucleo em `_physics_process(delta)`, mantendo o mesmo fixed-step clock independente da taxa de renderizacao.
- `src/3d/world_3d.gd` observa a grade e as criaturas. Uma malha contínua,
  dez lotes de habitat e três níveis de detalhe para criaturas dispensam
  um Node por célula ou planta. Um pool de no máximo oito rigs detalhados é
  promovido apenas no close-up ou seleção.
- `CreaturePresentation` traduz `GoalId`/`ActionId` em pose e símbolo somente
  leitura. Decidir, calcular caminho e animar continuam em camadas separadas.
- O rig mamífero, réptil ou ave recebe estado real de caminhada, observação,
  consumo, descanso e atenção social. Ele nunca altera energia ou destino.
- `HabitatLayout` produz posição, classe e raio de bloqueio uma única vez.
  Renderer e `WaterTraversalProfile` consomem o mesmo layout; troncos e rochas
  são fatos da navegação, não uma colisão visual separada.
- O gerador combina ruídos derivados da seed para costa, cristas, umidade e
  temperatura. Preserva terra ligada ao centro por vizinhos cardinais,
  escava lagos em bacias e limita o desnível inicial a 0,19 por passo cardinal.
  A edição pode tornar um passo intransitável a partir de 0,28.
- O `height_field` alimenta declividade, navegação, save e vértices 3D.
  A malha usa altura × 14 e uma superfície de mar em −0,35 acima do fundo.
  Picking e posicionamento usam os mesmos triângulos. O oceano além da
  grade é decorativo e não admite intervenções.
- Savana (6), alpino (7) e brejo (8) seguem os seis IDs originais. A capacidade
  em terra é `base × (0,75 + 0,25 × recurso × vegetação)`, limitada pelo teto
  da grade. O oceano e a água doce não produzem alimento terrestre.
  Os multiplicadores recurso/vegetação/abrigo são respectivamente
  `0,85/0,80/0,45`, `0,40/0,35/0,85` e `1,15/1,40/0,75`.
- `src/3d/camera_rig.gd` fornece uma camera ortografica isometrica, reset em R/Home, pan por WASD/setas ou botao do meio e zoom por roda. O foco e limitado ao retangulo continuo do mundo.
- `World3D` mantém posição, yaw e passo visuais independentes da posição lógica.
  LOD0 usa 60 Hz e LODs distantes atualizam com cadência menor.
- O painel neural não é persistente. O `NeuralLab` é criado sob demanda, pausa a
  simulação e restaura exatamente o estado de execução anterior ao fechar.
- `src/core/world_boundaries.gd` concentra operacoes puras de limite e conversao entre coordenadas de grade e coordenadas 3D. Esse modulo pode ser usado por testes headless sem carregar a cena.
- `WorldEditSession` trabalha sobre um clone do estado do terreno. Enquanto
  ativo, a simulação e os corpos ficam congelados; Apply recalcula uma vez,
  reposiciona corpos bloqueados e reconstrói a cena. Cancel descarta o clone.
- A populacao inicial continua limitada ao nucleo existente e nao foi elevado artificialmente para 1000 nesta fundacao.

### Controles da fundacao

| Controle | Acao |
|---|---|
| Espaco | Pausa/retoma |
| 1, 2, 3 | Velocidades 0,25x, 1x e 4x |
| R ou Home | Reset da camera |
| WASD ou setas | Pan da camera |
| Botao do meio | Pan por arrasto |
| Roda do mouse | Zoom |
