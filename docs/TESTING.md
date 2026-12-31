# Testes do EvoWorld

Este documento define o caminho de verificacao para o mundo, criaturas,
persistencia, camada 3D e shaders. Os testes usam o modo headless do Godot.

## Importacao e runner principal

Em um checkout novo, importe primeiro:

```powershell
$godot = "C:\Users\$env:USERNAME\AppData\Local\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path . --import
```

Execute o runner principal:

```powershell
& $godot --headless --path . --script res://tests/test_runner.gd --quit
```

O runner conta passagens e falhas, executa os suites existentes e encerra com
codigo 1 quando existir qualquer falha ou erro de runtime. O codigo zero nao
significa por si que nao houve `SCRIPT ERROR`; por isso o runner e o wrapper
verificam tambem stderr/stdout.

No Windows, o wrapper pode executar import, runner principal e verificar logs:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\run_tests.ps1
```

Para incluir o gate de benchmark, use somente depois de existir baseline:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\run_tests.ps1 -Benchmark
```

## Validação das ilhas

Para exercitar só a ilha, sem perfis de desempenho:

```powershell
& $godot --headless --path . --script res://tools/terrain_validate.gd
& $godot --headless --path . --script res://tests/world/test_terrain_domain.gd
& $godot --headless --path . --script res://tests/world/test_biome_integration.gd
& $godot --headless --path . --script res://tests/test_3d_foundation.gd
& $godot --path . --rendering-driver opengl3 --script res://tests/ui/test_discovery_flow.gd
```

Os sweeps verificam 200 seeds; `seeds=200 failures=0` é sucesso. O teste 3D
confere o primeiro cruzamento do raio com uma serra e o foco em altitude.
O fluxo de descoberta usa uma divergência controlada para validar confirmação,
persistência e UI. Não é uma medição da frequência natural de confirmação.

## Checks estaticos

Compile todos os scripts GDScript do projeto:

```powershell
& $godot --headless --path . --script res://tools/check_project.gd --quit
```

O check escaneia scripts, cenas, recursos `res://`, IDs de recursos e caminhos
de pais em `.tscn`. Compile shaders:

```powershell
& $godot --headless --path . --script res://tools/check_shaders.gd --quit
```

Shaders embutidos em cenas devem ser cobertos pelo smoke run da cena principal.

## Suites focados

```powershell
& $godot --headless --path . --script res://tests/test_world_creature_foundation.gd --quit
& $godot --headless --path . --script res://tests/save_roundtrip_test.gd --quit
& $godot --headless --path . --script res://tools/save_migration_test.gd --quit
& $godot --headless --path . --script res://tests/test_3d_foundation.gd --quit
& $godot --headless --path . --script res://src/3d/camera_rig_headless_check.gd --quit
& $godot --headless --path . --script res://tools/terrain_validate.gd --quit
& $godot --headless --path . --script res://tests/run_tests.gd --quit
& $godot --headless --path . --script res://tests/run_environment_tests.gd --quit
& $godot --headless --path . --script res://tests/run_neural_tests.gd --quit
& $godot --headless --path . --script res://tests/run_physiology_tests.gd --quit
& $godot --headless --path . --script res://tests/behavior/test_behavior_kernel.gd --quit
& $godot --headless --path . --script res://tests/behavior/test_behavior_integration.gd --quit
& $godot --headless --path . --script res://tests/behavior/test_observation_scenario.gd --quit
& $godot --headless --path . --script res://tests/memory/run_memory_tests.gd --quit
& $godot --headless --path . --script res://tests/territory/test_territory_contract.gd --quit
& $godot --headless --path . --script res://tests/evolution/test_phenotype_genetics.gd --quit
& $godot --headless --path . --script res://tests/evolution/test_swimming_capacity.gd --quit
& $godot --headless --path . --script res://tests/godmode/test_god_mode_commands.gd --quit
& $godot --headless --path . --script res://tests/navigation/test_navigation_contracts.gd --quit
& $godot --headless --path . --script res://tests/navigation/test_habitat_obstacles.gd --quit
& $godot --headless --path . --script res://tests/world/test_world_edit_session.gd --quit
& $godot --headless --path . --script res://tests/world/test_terrain_domain.gd --quit
& $godot --headless --path . --script res://tests/rendering/test_creature_phenotype_rendering.gd --quit
& $godot --headless --path . --script res://tests/rendering/test_creature_lod_rendering.gd --quit
& $godot --headless --path . --script res://tests/rendering/test_creature_motion_rendering.gd --quit
& $godot --headless --path . --script res://tests/rendering/test_creature_rig_rendering.gd --quit
& $godot --headless --path . --script res://tests/world/test_biome_classifier.gd --quit
& $godot --headless --path . --script res://tests/world/test_biome_integration.gd --quit
& $godot --headless --path . --script res://tests/performance/test_frame_profile_compat.gd --quit
& $godot --headless --path . --script res://tests/test_ui_layout.gd --quit
& $godot --headless --path . --script res://tests/ui/neural_lab/test_neural_lab.gd --quit
```

O teste de microbatch também cobre save de cache sensor atrasado: a revisão do
mundo, os alvos por bucket e o contador de refresh são restaurados de modo que a
cadência de rebuild coincida com uma execução contínua.

O cenário de oito indivíduos usa quatro pares e prova atenção mútua, ausência
de urgência inicial e ocupação de células transitáveis. `test_creature_rig`
verifica mamífero, réptil e ave; `test_world_edit_session` cobre aplicar,
cancelar e relocação única de um corpo bloqueado. A validação visual desses
estados exige uma captura OpenGL3 real.

Execute a cena principal por frames headless:

```powershell
& $godot --headless --path . --fixed-fps 60 --quit-after 60 res://main.tscn
```

## Saida e stderr limpo

O Godot pode retornar zero apesar de erros de script. Para uma verificacao
manual, capture stdout e stderr separadamente em arquivos dentro de `.godot`:

```powershell
$stdout = ".godot/test_stdout.log"
$stderr = ".godot/test_stderr.log"
& $godot --headless --path . --script res://tests/test_runner.gd --quit 1>$stdout 2>$stderr
$exitCode = $LASTEXITCODE
$bad = Select-String -Path $stdout,$stderr -Pattern "SCRIPT ERROR:|SHADER ERROR:|Parse Error:|^ERROR:|Failed to load resource:|No loader found for resource:"
if ($exitCode -ne 0 -or $bad) {
    Get-Content $stdout,$stderr
    exit 1
}
Remove-Item $stdout,$stderr
```

Falhas conhecidas devem ser corrigidas na implementacao testada. Nao silencie
erros nem repita apenas com `--quit`.

## Benchmark

O benchmark mede uma carga fixa: seed `4242`, mundo `48x48`, seed do RNG fixa,
etapas iguais e populacao configuravel.

Antes de existir baseline, o benchmark e informativo e o gate permanece
desabilitado:

```powershell
& $godot --headless --path . --script res://tools/run_performance_benchmark.gd --quit
```

Apos registrar uma baseline local em `tests/performance_baseline.json`, execute
o benchmark com gate:

```powershell
& $godot --headless --path . --script res://tools/run_performance_benchmark.gd -- --population 1000 --steps 60 --gate
```

Para criar ou atualizar deliberadamente a baseline:

```powershell
& $godot --headless --path . --script res://tools/run_performance_benchmark.gd -- --population 1000 --steps 60 --write-baseline
```

O gate existe somente depois que `tests/performance_baseline.json` contem:

- seed e dimensoes do mundo;
- populacao e numero de etapas;
- tempo medido;
- throughput em etapas por segundo;
- limite de variacao.

O gate falha com exit code 1 se a baseline estiver ausente ou não corresponder
à população, seed, mundo ou número de passos solicitados. Um pedido de gate nunca
é tratado como sucesso ignorado.

Os gates comparam repeticoes na mesma maquina. Editor, debug, renderizacao e
hardware diferente nao devem ser confundidos com uma baseline release. Resultados
headless medem custo de scripts e simulacao; GPU e ritmo real de frames exigem
medicao separada em uma build release e hardware alvo.

Observacao registrada em 2026-12-29 nesta maquina:

- Godot `4.8-stable (official)`;
- seed `4242`, mundo `48x48`, populacao `1000`, etapas `60`;
- baseline: `2951.604 ms`, `20.328 etapas/s`;
- repeticao gate: `1846.099 ms`, `32.501 etapas/s`;
- limite de variacao: `1.75x`;
- resultado da repeticao: passou.

Estes numeros sao uma baseline local de simulacao headless, nao uma estimativa
de FPS ou GPU.

## Frame profile 3D

Para medir renderização real com 1000 criaturas:

```powershell
& $godot --path . --rendering-driver opengl3 --disable-vsync --max-fps 0 `
  --script res://tools/run_frame_profile.gd -- `
  --population 1000 --warmup 60 --frames 300 --budget-ms 16.67
```

Uma medição histórica em 29/12/2026, antes da integração Utility AI/biomas/fenótipo,
registrou:

- 1000 criaturas;
- três runs consecutivos;
- p95: `8.367 ms`, `8.211 ms`, `9.183 ms`;
- melhor p99: `11.237 ms`; máximo p99: `13.381 ms`;
- draw calls: `78`;
- primitivos: `85472`;
- resultado do gate de p95: passou.

Sem `--gate`, o profiler sempre imprime o resumo. Com `--gate`, uma p95 acima
do orçamento encerra com código diferente de zero.

As três medições finais em 30/12/2026, após as correções de save/determinismo,
registraram:

- p95: `7.328 ms`, `7.248 ms`, `9.375 ms`;
- p99: `10.033 ms`, `9.257 ms`, `25.405 ms`;
- máximo observado: `44.928 ms`;
- `78` draw calls;
- até `87466` primitivos;
- 1000 criaturas;
- três gates p95 abaixo de `16.67 ms`;
- 1, 1 e 4 frames acima do orçamento; somente um deles acima de 2× o orçamento.

Esses números são uma medição local desta máquina e build, não uma promessa para
outro hardware ou configuração gráfica.

Para perfis de LOD/culling, use os mesmos três runs em zoom próximo e global:

```powershell
& $Godot --path . --rendering-driver opengl3 --disable-vsync --max-fps 0 `
  --script res://tools/run_frame_profile.gd -- `
  --population 1000 --warmup 60 --frames 300 --budget-ms 16.67 --gate --zoom 28
& $Godot --path . --rendering-driver opengl3 --disable-vsync --max-fps 0 `
  --script res://tools/run_frame_profile.gd -- `
  --population 1000 --warmup 60 --frames 300 --budget-ms 16.67 --gate --zoom 76
```

O gate de perfil exige que `visible + culled = total`, que LOD0+LOD1+LOD2 seja
igual ao conjunto visível e que o zoom real esteja alinhado ao configurado.
Durante a coleta, `run_frame_profile.gd` desabilita input da cena para que mouse,
wheel ou atalhos externos não alterem o zoom solicitado.

O HUD entra em modo compacto a partir de 500 criaturas: o cartão inferior de
métricas deixa de renderizar e a informação essencial permanece na barra
superior. Painéis de seleção só são desenhados quando existe uma criatura
selecionada; o Neural Lab é instanciado ao abrir.

### Matriz LOD/culling da fase 2

Medição OpenGL3 de 30/12/2026, 1000 criaturas, 300 amostras, HUD visível:

| Zoom | p95 ms | p99 ms | visíveis | culled | distribuição |
|---:|---:|---:|---:|---:|---|
| 28 | 10.413 | 13.400 | 525 | 475 | LOD0=525 |
| 28 | 10.884 | 16.208 | 526 | 474 | LOD0=526 |
| 28 | 11.165 | 17.120 | 523 | 477 | LOD0=523 |
| 76 | 10.886 | 16.399 | 1000 | 0 | LOD1=945, LOD2=55 |
| 76 | 11.715 | 18.501 | 1000 | 0 | LOD1=945, LOD2=55 |
| 76 | 11.701 | 17.954 | 1000 | 0 | LOD1=945, LOD2=55 |

Todos passaram no gate p95 de `16.67 ms`. O render de criaturas usa 51.130
triângulos estimados no zoom global. A cena reportou 78–79 draw calls totais com
HUD; picos isolados ainda existem e permanecem separados do gate de p95.

### Matriz final do checkpoint de navegação 3D

Após a integração de relevo autoritativo, flow fields, natação, movimento
interpolado e Neural Lab sob demanda, seis runs OpenGL3 foram repetidos com
1000 criaturas, 60 frames de warmup, 300 amostras e input da cena bloqueado:

| Zoom | p95 ms | p99 ms | draw calls |
|---:|---:|---:|---:|
| 76 | 15.077 | 19.838 | 33 |
| 76 | 13.403 | 17.625 | 33 |
| 76 | 11.257 | 17.383 | 33 |
| 28 | 12.949 | 18.138 | 32 |
| 28 | 13.483 | 19.064 | 32 |
| 28 | 15.918 | 21.683 | 32 |

Todos os seis p95 passaram no orçamento de `16.67 ms`. Os picos p99 continuam
separados do gate; eles não devem ser descritos como latência típica.
