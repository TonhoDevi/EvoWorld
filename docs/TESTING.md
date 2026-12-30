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
& $godot --headless --path . --script res://tests/test_ui_layout.gd --quit
```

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

A medição integrada em 29/12/2026 registrou:

- 1000 criaturas;
- três runs consecutivos;
- p95: `8.367 ms`, `8.211 ms`, `9.183 ms`;
- melhor p99: `11.237 ms`; máximo p99: `13.381 ms`;
- draw calls: `78`;
- primitivos: `85472`;
- resultado do gate de p95: passou.

Sem `--gate`, o profiler sempre imprime o resumo. Com `--gate`, uma p95 acima
do orçamento encerra com código diferente de zero.
