# Experimentos evolutivos

## Ilhas com relevo — ensaio pareado

```powershell
$godot = "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path . --script res://tools/run_evolution_assay.gd -- --population 45 --seeds 4242 --steps 3000 --output user://island_45
```

Observação: 48×48 temperado, 300 s simulados, limite 180. Com mutação,
45 iniciais produziram 121 nascimentos, 163 mortes e 3 sobreviventes; a
primeira das 5 candidaturas apareceu no passo 428. Sem mutação foram 108
nascimentos, 149 mortes, 4 sobreviventes e 2 candidaturas. Nenhuma foi
confirmada. Com `--population 2`, o casal foi extinto sem filhos nos dois casos.

Hipótese: dispersão e poucos encontros internos podem limitar a estabilidade.
Conclusão: há divergência observável, mas não evidência de vantagem evolutiva
ou de confirmação espontânea nesta seed. A confirmação no teste de interface
usa dados controlados. Não combinar estes resultados com os do gerador anterior:
a mesma seed agora produz outro ambiente.

## Objetivo

Este laboratório verifica determinismo, reprodução, consumo de recursos e
diferencas entre uma neuroevolucao com mutacao e um baseline sem mutacao.

Um resultado positivo em uma seed nao demonstra generalizacao. Nenhum
comportamento emergente ou melhoria evolutiva e considerado garantido.

Os arquivos desta area sao somente de observacao e comparacao. Eles nao
alteram diretamente a renderizacao, o mundo ou o ciclo de vida das criaturas.

## Condicoes controladas

Cada par evolved/baseline usa:

- mesma seed;
- mesmo mapa de 48 x 48 celulas;
- preset `temperate`;
- duracao do dia de 180 segundos;
- mesma populacao inicial;
- limite populacional identico;
- mesmo numero de passos fixos;
- mesmo motor de RNG inicial;
- unica diferenca declarada: mutacao ativada ou desativada na reproducao.

O baseline nao desabilita a neurorede. Ele desabilita a mutacao dos
descendentes, tornando a comparacao um controle de mutacao, nao um controle
aleatorio ou um modelo sem rede neural.

O runner e separado da renderizacao e pode ser executado em modo headless.

## Variáveis de navegação disponíveis para ensaio

O checkpoint atual adiciona, sem alterar o esquema experimental pareado:

- `swimming_capacity` herdável e mutável;
- profundidade normalizada e custo de água rasa/profunda;
- flow fields compartilhados para água, alimento e abrigo;
- contagem de repaths causados por stuck;
- revisões separadas de terreno, água e alimento.

Essas variáveis permitem desenhar ensaios futuros por seed, mas não devem ser
tratadas como prova de adaptação. Uma criatura com aptidão maior pode morrer por
energia, fome, calor, idade ou reprodução antes que essa capacidade gere vantagem.

## Executar

Com Godot 4.8 instalado:

```powershell
$Godot = "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64_console.exe"

& $Godot --headless --path . --import
& $Godot --headless --path . --script res://tests/run_tests.gd --quit
& $Godot --headless --path . --script res://tests/run_experiment.gd --quit
```

O ensaio padrao usa cinco seeds, 600 passos e 20 criaturas iniciais:

```powershell
& $Godot --headless --path . --script res://tools/run_evolution_assay.gd --quit
```

Seeds padrao: `4242`, `777`, `2026`, `1337` e `8191`.

Argumentos opcionais:

```powershell
& $Godot --headless --path . --script res://tools/run_evolution_assay.gd -- `
  --seeds 4242,777,2026,1337,8191 `
  --steps 600 `
  --population 20 `
  --output user://evoworld_evolution_assay
```

O argumento `--output` aceita URI Godot como `user://...` ou `res://...`, bem
como um caminho absoluto no Windows.

## Benchmark de desempenho da Fase 0

Execute o benchmark headless de população:

```powershell
& $Godot --headless --path . --script res://tools/run_performance_benchmark.gd --quit
```

Configuração fixa: Godot `4.8.stable`, seed `4242`, mundo `48x48`, preset
`temperate`, passo fixo `0,1 s` e limite curto de `120` passos. O tamanho
máximo da população coincide com o tamanho inicial para isolar cada carga.
Os resultados abaixo foram medidos em 29/12/2026 nesta máquina:
AMD Ryzen AI 5 PRO 340, 6 núcleos físicos, 12 threads e 33.476 MB de RAM.

| População inicial | Parede (ms) | Passos | Passos/simulação/s | População final | Nascimentos | Mortes | Alimento obtido |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 60 | 13339.717 | 120 | 8.996 | 60 | 0 | 0 | 309.984297 |
| 100 | 20832.224 | 120 | 5.760 | 100 | 0 | 0 | 485.608146 |
| 180 | 43374.937 | 120 | 2.767 | 180 | 0 | 0 | 884.254419 |
| 250 | 43695.886 | 120 | 2.746 | 250 | 0 | 0 | 1188.541005 |
| 500 | 104872.790 | 120 | 1.144 | 500 | 0 | 0 | 2120.499107 |
| 1000 | 211868.581 | 120 | 0.566 | 1000 | 0 | 0 | 3276.588852 |

Memória estática final observada: `47145645`, `47250557`, `47458317`,
`47641157`, `48327405` e `49623925` bytes, respectivamente. A memória
estática máxima observada foi `52653928` bytes.

Os números medem vazão da simulação headless, não FPS renderizado. O benchmark
não estabelece 60 FPS no modo visual: 1000 criaturas alcançaram apenas
`0,566` passos fixos por segundo de parede neste teste.

## Saidas

O runner exporta um JSON e um CSV com:

- metadata de formato, seeds e condicoes;
- uma linha por seed em cada arm;
- populacao, nascimentos, mortes e geracao maxima;
- alimento obtido e alimento por passo;
- energia, sede, fome e cansaco medios;
- quantidade de descendentes vivos;
- alimento dos descendentes;
- tempo de parede e passos simulados por segundo;
- memoria estatica antes, depois e delta;
- resumo pareado e status de reclamacao.

Nome padrao dos arquivos:

```text
evolution_assay_5seeds_600steps_20pop.json
evolution_assay_5seeds_600steps_20pop.csv
```

No Windows, o destino padrao `user://evoworld_evolution_assay` normalmente fica
em:

```text
C:/Users/<usuario>/AppData/Roaming/Godot/app_userdata/EvoWorld/evoworld_evolution_assay/
```

O JSON inclui metadata completa e o CSV facilita tabelas e planilhas. Os
artefatos nao devem ser apresentados como uma evidencia estatistica completa.

## Testes do runner

`tests/run_experiment.gd` verifica:

- equivalencia de mundo, preset, populacao inicial e passos;
- ativacao ou desativacao de mutacao nos dois arms;
- pareamento correto por seed;
- determinismo de metricas simuladas para seeds repetidas;
- existencia e parse do JSON;
- existencia do cabecalho e dos dois cohorts no CSV;
- nota de honestidade no resumo.

O teste usa tres seeds e 120 passos para manter uma verificacao curta.

## Registro medido: cohort de cinco seeds

Executado em 29/12/2026 com Godot `4.8.stable`, cinco seeds, 600 passos e
20 individuos iniciais por arm.

| Seed | Arm evoluido: alimento/passo | Arm evoluido: nascimentos | Arm evoluido: descendentes vivos | Arm evoluido: geracao maxima | Arm baseline: alimento/passo | Arm baseline: nascimentos | Arm baseline: descendentes vivos | Arm baseline: geracao maxima |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 4242 | 0.657030 | 11 | 11 | 2 | 0.678990 | 16 | 16 | 3 |
| 777 | 0.712788 | 14 | 14 | 2 | 0.723616 | 14 | 14 | 2 |
| 2026 | 0.761619 | 12 | 12 | 2 | 0.707954 | 11 | 11 | 2 |
| 1337 | 0.706839 | 16 | 16 | 2 | 0.680673 | 14 | 14 | 2 |
| 8191 | 0.724747 | 17 | 17 | 3 | 0.669409 | 17 | 17 | 2 |

Resumo pareado:

| Metrica | Evoluido | Baseline | Diferenca/direcao |
|---|---:|---:|---:|
| Alimento medio por passo | 0.712605 | 0.692128 | +0.020477; evoluido maior |
| Nascimentos medios | 14.0 | 14.4 | -0.4; baseline maior |
| Descendentes vivos medios | 14.0 | 14.4 | -0.4; baseline maior |
| Geracao maxima media | 2.2 | 2.2 | igual |
| Seeds em que evoluido foi maior | 3 | 2 | nenhuma das seeds empatou |

Observacao: o alimento por passo foi maior no evoluido em tres das cinco
seeds, com media pareada 0.020477 acima do baseline. Nascimentos e
descendentes vivos nao foram maiores no evoluido nesse mesmo cohort.

Hipotese: mutacoes herdadas poderiam alterar eficiencia alimentar ou
sobrevivencia ao longo das geracoes, mas este resultado curto nao identifica
o mecanismo. Os genomas foram misturados, reproduzidos e selecionados por
sobrevivencia; nao houve recompensa de fitness aplicada pelo runner.

Conclusao: o cohort mede uma direcao positiva e descritiva para
alimento/passo. Nao estabelece melhoria evolutiva causal, significancia
estatistica ou generalizacao. A mensagem correta para divulgar o resultado e
`direcao evoluida maior em tres de cinco seeds`, nao `evolucao comprovada`.

Se uma nova execucao tiver delta menor, seeds negativas, menos descendentes
ou populacao instavel, o resultado deve ser registrado como inconclusivo ou
sem melhoria medida. O runner nunca substitui movimento roteirizado por
direcao neural nem atribui melhoria sem dados.

## Como interpretar

O relatorio deve distinguir:

- observacao: o que foi medido;
- hipotese: explicacao possivel;
- conclusao: o que os dados efetivamente sustentam.

Variacoes em FPS, memoria ou tempo de execucao sao metricas de desempenho.
Sobrevivencia, nascimentos, geracao e eficiencia alimentar sao metricas
evolutivas. Ambas devem ser relatadas separadamente.
