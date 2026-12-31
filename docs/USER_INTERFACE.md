# EvoWorld Interface 3D/isométrico

## Escopo

A interface fica em `src/ui/**` e usa apenas `Control` nodes montados por um
`CanvasLayer`. Os painéis não são `Node2D` nem dependem da câmera, posição do mundo
ou sprites.

Os scripts preservam os sinais já consumidos pelo controlador:

- `pause_requested`
- `speed_changed(time_scale)`
- `tool_changed(tool_name)`
- `setup_cancelled`
- `world_setup_opened`

O setup inicial usa:

```gdscript
world_setup_requested(seed, population, width, height, preset)
```

A integração continua sendo responsabilidade do controlador do jogo. A UI apenas
emite o pedido:

```gdscript
hud.world_setup_requested.connect(_on_world_setup_requested)
```

O callback aplica o estado no `SimulationCore` e fecha o modal. A interface não
altera energia, reprodução, genoma ou outras regras biológicas.

## Startup e backdrop modal

O menu oferece novo mundo, desafio opcional, continuação, biblioteca,
configurações, tutorial e créditos. Abrir a árvore (`T`) não interrompe
a observação; comparar ou fotografar (`P`) pausa e restaura o estado anterior.
O diário e apelidos pertencem ao save; ativação de objetivos e comparações
marcadas valem para a sessão daquele mundo. O gráfico começa vazio ao trocar de ilha.

A câmera acompanha a elevação da seleção. A roda aproxima até tamanho
ortográfico 12. A ficha identifica o habitat atual; a árvore mostra o bioma
de origem do ramo. Em `Intervenções +`, chuva e seca duram 30 segundos
simulados. Para realocar, selecione um indivíduo antes de clicar no destino.

`EDITAR MUNDO` troca para edição transacional. A simulação para e as criaturas
somem do palco enquanto as pinceladas ficam pendentes. `Aplicar` executa as
alterações de uma vez, recalcula os caminhos e reposiciona corpos bloqueados;
`Cancelar` descarta todas as pinceladas.

No close-up, a criatura selecionada recebe texto curto somente quando sua
decisão muda. O parceiro de uma interação recebe apenas um pictograma. Os
demais indivíduos não recebem balões. A postura do corpo é o sinal principal.

O startup ocupa um único cartão compacto de duas áreas:

- um preview procedural do mundo com preset, dimensões, seed, população e estado
  `READY TO EVOLVE`;
- um formulário curto, agrupado em pares, com resumo de configuração e ações.

O cartão usa fundo opaco desde o primeiro frame. O mapa permanece visível apenas
através de um backdrop escuro em tela cheia, suficiente para criar profundidade sem
reduzir o contraste do texto. Como se trata de um modal, o backdrop intercepta
cliques fora do cartão enquanto o setup está aberto. Ao fechar o modal, todos os
containers decorativos do HUD voltam a usar `MOUSE_FILTER_IGNORE`; somente botões
interagem com o mouse.

O painel inicial mede 730 x 448 px em 1280 x 720, 780 x 448 px em 1920 x 1080 e
2560 x 1080, mantendo a altura abaixo de 66% da tela. A configuração possui foco
inicial no seed, vizinhanças explícitas entre campos e um anel de foco amarelo
independente das cores de hover e pressed.

Os limites seguem o estado atual da interface:

- seed: inteiro de 0 a 2.147.483.647;
- população inicial: 2 a 1000, com atalhos para 2, 10, 45, 180 e 1000;
- mundo: 16 a 128 células em cada dimensão;
- presets: `temperate` e `desert`.
- forma de vida: Mamífero, Réptil ou Ave, escolhida uma vez por mundo.

`Start World` emite `world_setup_requested`; `main.gd` lê a forma de vida
diretamente do setup antes de construir o mundo. `Cancel` preserva o mundo iniciado e
emite `setup_cancelled`. `Defaults` restaura seed 4242, 45 criaturas e 48 x 48.

## Layout responsivo do HUD

O HUD usa três escalas de painel validadas:

| Resolução | Colunas laterais | Metrics card | Altura do painel esquerdo |
|---|---:|---:|---:|
| 1280 x 720 | 280 px + 300 px | 616 x 148 px | 448 px |
| 1920 x 1080 | 310 px + 350 px | 840 x 148 px | 520 px |
| 2560 x 1080 | 340 px + 380 px | 840 x 148 px | 520 px |

A barra superior mede 68 px. O inspector e a lineage ficam em cartões separados à
esquerda. O cérebro usa um cartão flutuante de altura limitada à direita. O metrics
card permanece no centro inferior, com folga em relação às duas colunas. Isso libera
área central para observar a cena 3D sem dependência da câmera.

Os componentes principais são:

- `TopBar`: identidade, estado, pausa, velocidades, ferramentas e setup.
- `InspectorPanel`: detalhes de ciclo de vida do indivíduo selecionado.
- `LineagePanel`: geração, sexo, parceiro e estado reprodutivo.
- `BrainPanel` e `BrainView`: rede 16-6-4, pesos positivos/inibitórios e atividade.
- `MetricsPanel`: população, nascimentos, mortes, alimento por passo e histórico.
- `StartupWorldSetup`: seed, população, dimensões, preset, preview e status.

Os dados continuam sendo recebidos pelas chamadas já existentes (`update_status`,
`update_inspector`, `update_brain`) e por eventos da interface. Não há polling do
estado de simulação em `_process` dentro da HUD.

## Hierarquia e legibilidade

Títulos usam 14–27 px, corpo usa 13–15 px e labels secundários 10–11 px. O texto
principal usa cor clara sobre superfícies quase opacas; o teal identifica ação e o
amarelo informa foco ou estado. Os botões principais têm contraste invertido.

O inspector distingue `AWAITING` de `TRACKING` por texto e cor. A lineage mantém a
limitação explícita sobre IDs de pais ausentes no modelo. O cérebro possui:

- estado vazio ilustrado para orientar a seleção;
- cabeçalhos de entrada, camada oculta e saída;
- largura e opacidade dos pesos proporcionais;
- legenda textual para pesos positivos e inibitórios;
- valor de atividade além da cor.

## Metrics card

O metrics card exibe quatro leituras rápidas:

- população;
- nascimentos;
- mortes;
- alimento obtido por passo.

Temperatura e chuva ficam no cabeçalho do cartão. A área de série mantém no máximo
60 snapshots e desenha `POP` e `ENERGY` em linhas distintas, com legenda textual,
grid de referência e marcadores nos valores atuais. Ele é atualizado apenas quando
`update_metrics` recebe um snapshot.

## Controles

| Ação | Controle |
|---|---|
| Pausar/retomar | `PauseButton` / `PlayButton` |
| Velocidade | 0.25x, 1x, 4x |
| Ferramenta | Select, Water, Food |
| Setup | `WorldSetupButton` |
| Selecionar criatura | ferramenta Select + clique no mundo |

Os atalhos existentes no controlador continuam válidos: Espaço, 1, 2 e 3.
Todos os controles navegáveis possuem `FOCUS_ALL`. O modal entrega foco ao seed;
ao fechar, devolve o foco ao botão de pausa. A navegação principal possui vizinhos
explícitos entre tempo, ferramentas e setup.

## Transições e redução de movimento

O setup não começa transparente: no primeiro frame a opacidade está entre 0,96 e
1,0 e somente a escala faz um assentamento de 0,985 para 1,0 em 0,18 s. O HUD principal
entra em 0,14 s ao fechar o modal. Os tweens usam tempo real, portanto a pausa da
simulação não congela a interface. `set_reduced_motion(true)` restaura a escala e a
opacidade finais imediatamente.

Não há shake, flash ou deslocamentos longos. As transições são curtas para preservar
o estado e a leitura da cena.

## Validação

Importar, compilar scripts e executar o layout:

```powershell
& "C:\Users\antonio.h.nascimento\AppData\Local\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64_console.exe" --headless --path . --import
& "C:\Users\antonio.h.nascimento\AppData\Local\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64_console.exe" --headless --path . --script res://.agents/skills/godot-gdscript/assets/check_scripts_compile.gd
& "C:\Users\antonio.h.nascimento\AppData\Local\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64_console.exe" --headless --path . --script res://tests/test_ui_layout.gd
```

Última execução validada:

- `scripts checked: 58, broken: 0`;
- `UI layout: 501 passed, 0 failures`.

O runner preserva 1280 x 720, 1920 x 1080 e 2560 x 1080. Também verifica foco,
defaults reproduzíveis, opacidade do modal, compactação dos painéis, ausência de
clicáveis decorativos no HUD, separação entre cartões, conteúdo dos gráficos e
permanência de todos os `Control` visíveis dentro da tela.

Para capturar uma imagem da cena 3D real com o modal fechado:

```powershell
& "C:\Users\antonio.h.nascimento\AppData\Local\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64_console.exe" --path . --script res://tests/test_ui_layout.gd -- --capture-real-hud --capture-path=ui-hud-final.png
```

As capturas verificadas desta alteração são `ui-startup-final.png` e
`ui-hud-final.png`.
