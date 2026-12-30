# EvoWorld

EvoWorld é um laboratório 3D low-poly estilo PS1 onde criaturas herbívoras
autônomas sobrevivem, buscam recursos, descansam, reproduzem-se e evoluem por
neuroevolução. O projeto usa Godot 4.8, GDScript tipado e mantém a simulação
determinística separada da visualização e da interface.

## Requisitos

- Godot 4.8 stable ou outra versão 4.x estável compatível
- Windows, Linux ou macOS
- Nenhuma dependência externa é necessária para o MVP

## Executar

Abra o diretório do projeto no Godot e execute `main.tscn`.

No Windows com o executável portátil, um exemplo é:

```powershell
& "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64.exe" --path . --editor
```

Para iniciar diretamente o projeto:

```powershell
& "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64.exe" --path .
```

## Controles

- Espaço: pausa ou continua a simulação.
- Teclas `1`, `2` e `3`: 0,25×, 1× e 4×.
- Botão do meio do mouse: arrasta a câmera.
- Botão direito e movimento: orbita a câmera.
- Botão direito sem arrasto: limpa a seleção.
- Roda do mouse: aproxima ou afasta.
- `WASD` ou setas: pan da câmera.
- `R` ou `Home`: reinicia a câmera.
- Botão `Select`: seleciona e acompanha uma criatura.
- Botão `Water`: alterna água na célula clicada.
- Botão `Food`: adiciona alimento na célula clicada.
- `F5`/`Ctrl+S`: salva o slot 1.
- `F9`/`Ctrl+L`: carrega o slot 1.
- Setup: configura seed, população, dimensões e preset.

O HUD bloqueia eventos de mundo sobre painéis opacos, e abrir o setup pausa a
simulação. Fechar ou cancelar restaura o estado de execução anterior.

## Testes e validações

Execute a validação integrada:

```powershell
& "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64.exe" --headless --path . --script res://tests/test_runner.gd -- --gate-benchmark
```

Execute os suites focados:

```powershell
& "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64.exe" --headless --path . --script res://tests/run_physiology_tests.gd --quit
& "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64.exe" --headless --path . --script res://tests/run_environment_tests.gd --quit
& "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64.exe" --headless --path . --script res://tests/run_neural_tests.gd --quit
```

Execute um experimento curto:

```powershell
& "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64.exe" --headless --path . --script res://tests/run_experiment.gd --quit
```

Execute o benchmark headless reproduzível de população:

```powershell
& "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64.exe" --headless --path . --script res://tools/run_performance_benchmark.gd --quit
```

O benchmark usa seed `4242`, mundo `48x48`, preset `temperate` e 120 passos
fixos de `0,1 s`. O gate versionado usa 1000 criaturas e 60 passos; um gate
com população ou passos incompatíveis falha com exit code 1. Os valores de
simulação headless são separados das medições OpenGL3.

Perfil de frame da cena real com 1000 criaturas:

```powershell
& "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64.exe" --path . --rendering-driver opengl3 --disable-vsync --max-fps 0 --script res://tools/run_frame_profile.gd -- --population 1000 --warmup 60 --frames 300 --budget-ms 16.67
```

Em 29/12/2026, nesta máquina, três runs OpenGL3 da árvore final registraram
p95 de 8,367 ms, 8,211 ms e 9,183 ms. A terceira registrou p99 13,381 ms,
78 draw calls e 1000 criaturas.
Isso é evidência local, não uma garantia para outro hardware.

Abra o projeto em modo headless:

```powershell
& "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64.exe" --headless --path . --editor --quit
```

## Estrutura

- `src/core`: relógio fixo, microbatches e núcleo da simulação.
- `src/3d`: câmera, world e ferramentas 3D.
- `src/world`: grade, terreno, água e alimento.
- `src/world3d`: chunks triangulares e shader de terreno.
- `src/creatures`: estado e ciclo de vida das criaturas.
- `src/evolution`: sensores, rede neural e genética.
- `src/metrics`: métricas e experimentos headless.
- `src/rendering`: representação visual da simulação.
- `src/ui`: HUD e seleção de indivíduo.
- `tests`: testes unitários e runner experimental.
- `docs`: arquitetura, evolução e experimentos.

## Limites conhecidos

- O MVP possui uma espécie herbívora.
- A neuroevolução não garante comportamento emergente ou melhoria.
- A aceleração máxima disponível é 4×; não há garantia de um modo 100×.
- A visualização 3D PS1 usa instancing e LOD; 1000 criaturas simuladas não
  implicam 1000 rigs individuais.
- O benchmark headless não mede GPU; o perfil OpenGL3 é o gate visual local.
- A experimentação inicial serve para validar mecânicas e reprodutibilidade,
  não para demonstrar inteligência geral ou convergência evolutiva.

## Ambiente atual

- Mapa gerado por seed e preset.
- Oceano infranqueável ao redor da ilha.
- Faixa de praia entre oceano e terra.
- Lagos interiores de água doce.
- Biomas de gramado, floresta e área seca.
- Alimento com renovação específica por bioma.
- Campo contínuo de alimento com capacidade e difusão entre células.
- Pulsos locais de alimento distribuídos pelo gerador reprodutível.
- Ciclo dia/noite configurável e temperatura derivada do horário/clima.

## Fisiologia atual

- Fome, sede, cansaço, humor e ansiedade.
- Descanso em abrigo florestal.
- Temperatura regional e estresse térmico.
- Resistência genética a doença e risco ambiental.
- Reprodução sexual entre indivíduos compatíveis.
- Rede recorrente de 16 entradas, 6 estados ocultos e 4 saídas.
- Inspecção visual da atividade cerebral da criatura selecionada.

## Reutilização MIT

O projeto recebeu adaptações de conceitos e implementações dos projetos
Eigenwesen e PETRI, ambos com licença MIT. Os arquivos de código, fontes e
licenças utilizadas estão registrados em [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Documentação

- [Arquitetura](docs/ARCHITECTURE.md)
- [Neuroevolução](docs/EVOLUTION.md)
- [Experimentos](docs/EXPERIMENTS.md)
- [Estratégia de agentes](docs/AGENT_STRATEGY.md)
- [Plano de implementação](docs/IMPLEMENTATION_PLAN.md)
- [Créditos de terceiros](THIRD_PARTY_NOTICES.md)
