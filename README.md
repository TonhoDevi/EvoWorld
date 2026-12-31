# EvoWorld

EvoWorld é um laboratório de ilhas 3D low-poly onde criaturas herbívoras
autônomas sobrevivem, buscam recursos, descansam, reproduzem-se e evoluem por
neuroevolução. O projeto usa Godot 4.8, GDScript tipado e mantém a simulação
determinística separada da visualização e da interface.

![Ilha temperada na seed 4242](docs/screenshots/island-4242.png)

Para explorar a ilha da imagem, crie **um mundo novo**, seed `4242`, `48×48`,
45 criaturas, preset temperado. Use `P` para observar sem HUD, a roda para
aproximar e o botão direito para girar. Experimente `777` para outra costa.
O gerador mudou: carregar um save preserva o mapa salvo, não regenera a ilha.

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
- `T`: abre a árvore, o diário e os objetivos de **A Primeira Divergência**.
- `P`: entra ou sai do modo foto, pausando o relógio enquanto estiver ativo.
- `Intervenções +`: chuva ou seca global por 30 s, ou realocação da seleção.
- `Editar mundo`: congela as criaturas, acumula pinceladas e oferece Aplicar/Cancelar.
- Botão `Select`: seleciona e acompanha uma criatura.
- Botão `Water`: alterna água na célula clicada.
- Botão `Food`: adiciona alimento na célula clicada.
- Botões `Raise`, `Lower` e `Flatten`: editam um pincel 3x3 do relevo.
- `Open Neural Lab`: pausa e abre a análise da criatura selecionada.
- `F5`/`Ctrl+S`: salva o slot 1.
- `F9`/`Ctrl+L`: carrega o slot 1.
- Setup: configura seed, população, dimensões e preset.

O HUD bloqueia eventos de mundo sobre painéis opacos, e abrir o setup pausa a
simulação. Fechar ou cancelar restaura o estado de execução anterior. O Neural
Lab usa a mesma regra e restaura jogo correndo ou pausado conforme o estado real.

## Testes e validações

Execute a validação integrada (benchmark opcional, não incluído por padrão):

```powershell
& "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64.exe" --headless --path . --script res://tests/test_runner.gd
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

Os números de desempenho abaixo são **anteriores às ilhas e sombras novas**.
Após as correções de determinismo e save, três runs finais OpenGL3 em 30/12/2026
registraram p95 de 7,328 ms, 7,248 ms e 9,375 ms. Os p99 foram 10,033 ms,
9,257 ms e 25,405 ms, com 78 draw calls, até 87.466 primitivos e 1000
criaturas. Os três gates p95 passaram abaixo de 16,67 ms; houve picos isolados
de até 44,928 ms.
Isso é evidência local, não uma garantia para outro hardware.

Abra o projeto em modo headless:

```powershell
& "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64.exe" --headless --path . --editor --quit
```

## Estrutura

- `src/core`: relógio fixo, microbatches e núcleo da simulação.
- `src/3d`: câmera, world e ferramentas 3D.
- `src/world`: grade, terreno, água e alimento.
- `src/world/biomes`: classificação e definição de habitats ecológicos.
- `src/world3d`: chunks triangulares e shader de terreno.
- `src/creatures`: estado e ciclo de vida das criaturas.
- `src/creatures/behavior`: Utility AI e máquina persistente de ações.
- `src/evolution`: sensores, rede neural e genética.
- `src/evolution/phenotype`: traits visuais herdáveis e mutáveis.
- `src/navigation`: flow fields, água, slope e perfis de travessia.
- `src/godmode`: comandos validados e auditoria de intervenções.
- `src/metrics`: métricas e experimentos headless.
- `src/rendering`: representação visual da simulação.
- `src/ui`: HUD, seleção de indivíduo e Neural Lab.
- `tests`: testes unitários e runner experimental.
- `docs`: arquitetura, evolução e experimentos.

## Limites conhecidos

- O MVP possui uma espécie herbívora.
- A neuroevolução não garante comportamento emergente ou melhoria.
- A aceleração máxima disponível é 4×; não há garantia de um modo 100×.
- A visualização 3D low-poly usa instancing, culling e LOD; 1000 criaturas simuladas não
  implicam 1000 rigs individuais.
- O benchmark headless não mede GPU; o perfil OpenGL3 é o gate visual local.
- A experimentação inicial serve para validar mecânicas e reprodutibilidade,
  não para demonstrar inteligência geral ou convergência evolutiva.

Na fase 2, 1000 criaturas foram testadas três vezes em zoom próximo (`28`) e
três vezes em zoom global (`76`). Todos os gates de p95 passaram:

- zoom 28: p95 `10,413`, `10,884` e `11,165 ms`;
- zoom 76: p95 `10,886`, `11,715` e `11,701 ms`;
- zoom próximo: 524–526 criaturas visíveis, 474–476 descartadas visualmente;
- zoom global: 1000 visíveis, distribuídas em 945 LOD1 e 55 LOD2;
- zoom global: 51.130 triângulos estimados de criaturas;
- 78–79 draw calls totais, incluindo HUD.

O culling remove somente submissões visuais. A simulação continua atualizando
as 1000 entidades.

Após o checkpoint de navegação 3D, as três repetições finais passaram com p95
`15,077 / 13,403 / 11,257 ms` no zoom 76 e
`12,949 / 13,483 / 15,918 ms` no zoom 28. O HUD adaptativo usa 33 draw calls
no zoom global e 32 no próximo para a carga de 1000 criaturas.

## Ambiente atual

- Mapa gerado por seed e preset.
- Oceano infranqueável ao redor da ilha.
- Faixa de praia entre oceano e terra.
- Lagos interiores de água doce.
- Quatorze classificações de habitat: campo, floresta temperada, alagado,
  planalto rochoso, semiárido, frio, savana, alpino, brejo, tundra, taiga,
  pântano, deserto pedregoso e costa tropical. Nem todas ocorrem em toda ilha.
- Alimento com renovação específica por bioma.
- Campo contínuo de alimento com capacidade e difusão entre células.
- Pulsos locais de alimento distribuídos pelo gerador reprodutível.
- Ciclo dia/noite configurável e temperatura derivada do horário/clima.
- Relevo mecânico autoritativo: a mesma altura dirige malha, picking, slope,
  navegação, comandos de terreno e save.
- Flow fields e margens de água evitam rota direta para o centro de lagos.
- Troncos e rochas visíveis bloqueiam navegação. Grama, flores e juncos baixos
  continuam atravessáveis.
- O cenário inicial pode usar mamífero, réptil ou ave como forma de vida do
  mundo. A escolha é visual, herdada e persistida por mundo; não muda as
  vantagens biológicas.
- No close-up, um rig articulado substitui temporariamente o MultiMesh. Ele
  expressa a decisão existente por respiração, cabeça, corpo, cauda e patas.

## Fisiologia atual

- Fome, sede, cansaço, humor e ansiedade.
- Descanso em abrigo florestal.
- Temperatura regional e estresse térmico.
- Resistência genética a doença e risco ambiental.
- Reprodução sexual entre indivíduos compatíveis.
- Rede recorrente de 16 entradas, 6 estados ocultos e 4 saídas.
- Capacidade de natação herdável e mutável.
- Água rasa com lentidão/custo; água profunda limitada pela aptidão genética.
- Neural Lab pausado com Utility AI, memória e herança apresentadas separadamente.

O save atual é v7. A migração `6→7` registra a forma de vida; saves anteriores
usam mamífero. De v5 para v6, a ancestralidade ausente é marcada como
incompleta. Saves v4 migram aptidão de natação para `0` por segurança e
invalidam alvos de água antigos que apontavam para o centro dos lagos.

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
- [Plano God Mode Ultra](docs/GOD_MODE_ULTRA_PLAN.md)
- [Créditos de terceiros](THIRD_PARTY_NOTICES.md)
