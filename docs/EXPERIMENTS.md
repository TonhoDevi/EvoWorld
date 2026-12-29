# Experimentos

## Objetivo

Os experimentos verificam determinismo, reprodução, consumo de recursos e
diferenças entre neuroevolução mutante e um baseline sem mutação.

Um resultado positivo em uma seed não demonstra generalização. Nenhum
comportamento emergente é considerado garantido.

## Executar o runner

```powershell
& "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64.exe" --headless --path . --script res://tests/run_experiment.gd --quit
```

## Executar os testes

```powershell
& "$env:LOCALAPPDATA\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64.exe" --headless --path . --script res://tests/run_tests.gd --quit
```

## Experimento curto registrado

Uma execução isolada da seed `2026`, com 20 indivíduos iniciais e dez passos
fixos, produziu os seguintes valores:

| Configuração | População | Nascimentos | Mortes | Alimento | Passos | Geração máxima |
|---|---:|---:|---:|---:|---:|---:|
| Evoluída com mutação | 20 | 0 | 0 | 2,3346 | 10 | 0 |
| Baseline sem mutação | 20 | 0 | 0 | 2,3346 | 10 | 0 |

Observação: esta é uma verificação curta de execução, não uma demonstração de
melhora evolutiva. A janela foi curta demais para selecionar descendentes ou
comparar eficiência ao longo de gerações.

## Comparações válidas

Cada comparação deve usar:

- seeds documentadas;
- população inicial equivalente;
- mapa equivalente;
- número igual de passos;
- uma versão com mutação;
- uma versão baseline sem mutação;
- métricas evolutivas e de desempenho separadas.

Quando houver diferenças, informe população, mortes, nascimentos, eficiência
alimentar e geração máxima. Não interprete uma única seed como prova científica.

## Saídas honestas

O relatório deve distinguir:

- observação: o que foi medido;
- hipótese: uma explicação possível;
- conclusão: o que os dados efetivamente sustentam.

Se não houver melhora ou o comportamento parecer indiferente ao genoma, a
limitação deve ser registrada em vez de mascarada por movimento programado.
