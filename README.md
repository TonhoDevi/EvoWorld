# EvoWorld

EvoWorld é um pequeno mundo 2D onde criaturas herbívoras autônomas sobrevivem,
buscam recursos, reproduzem-se e evoluem por neuroevolução. O projeto usa Godot
4.x, GDScript tipado e uma separação explícita entre simulação, visualização e
interface.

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
- Roda do mouse: aproxima ou afasta.
- Botão `Select`: seleciona uma criatura.
- Botão `Water`: alterna água na célula clicada.
- Botão `Food`: adiciona alimento na célula clicada.

## Testes e validações

Execute o runner headless:

```powershell
& "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64.exe" --headless --path . --script res://tests/run_tests.gd --quit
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

Abra o projeto em modo headless:

```powershell
& "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64.exe" --headless --path . --editor --quit
```

## Estrutura

- `src/core`: relógio fixo e núcleo da simulação.
- `src/world`: grade, terreno, água e alimento.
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
