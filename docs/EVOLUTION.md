# Neuroevolução

## Contrato do núcleo evolutivo

A neuroevolução do MVP usa redes feedforward pequenas cujos parâmetros fazem
parte do genoma de cada criatura. O comportamento não é controlado por um
estado vencedor escrito no código.

## Sensores

Cada criatura recebe oito valores normalizados:

1. Energia, de 0 a 1.
2. Sede, de 0 a 1.
3. Direção normalizada do alimento no eixo X.
4. Direção normalizada do alimento no eixo Y.
5. Proximidade normalizada do alimento.
6. Direção normalizada da água no eixo X.
7. Direção normalizada da água no eixo Y.
8. Proximidade normalizada da água.

A percepção tem raio configurável. Recursos fora desse raio não são observados.
Todos os vetores são limitados para não ultrapassar os intervalos definidos.

## Rede neural

Arquitetura:

- 8 entradas;
- 6 neurônios ocultos;
- 2 saídas;
- ativação `tanh` escondida e nas saídas.

As duas saídas são interpretadas como vetor de movimento em X e Y. O vetor é
limitado ao comprimento unitário. Portanto, a rede participa diretamente da
decisão de movimento.

O custo de inferência é proporcional a `entrada × oculto + oculto × saída`,
aproximadamente `8 × 6 + 6 × 2` multiplicações/somas por criatura e passo.

## Genoma

O genoma inclui:

- pesos da entrada para a camada oculta;
- biases da camada oculta;
- pesos da camada oculta para a saída;
- biases da saída;
- multiplicador de velocidade;
- multiplicador de metabolismo;
- multiplicador de percepção.

Pesos são inicializados aleatoriamente com base no seed da criatura. O genoma
não contém uma política vencedora pré-programada.

## Reprodução e mutação

Uma criatura pode reproduzir quando:

- idade for pelo menos 8 passos de tempo;
- energia for pelo menos 75;
- sede estiver abaixo de 45;
- o cooldown estiver zerado;
- o limite de população não tiver sido atingido.

Regras principais:

- custo: 24 unidades de energia;
- cooldown: 10 segundos de simulação;
- chance: 3,5% por segundo de simulação;
- descendente inicia com 48 de energia;
- descendente herda e muta uma cópia do genoma;
- taxa de mutação: 10%;
- força máxima de mutação: 0,20;
- geração do descendente é incrementada.

O baseline desativa mutação. Ele herda cópias sem alterar pesos ou traços.

## Ciclo de vida

Por passo fixo:

- energia perde `0,018 × metabolismo × delta`;
- sede ganha `0,9 × delta`;
- água reduz sede em `12 × delta`;
- alimento consumido adiciona `8 × quantidade` à energia;
- idade avança em `delta`;
- morte ocorre com energia zero, sede 100 ou idade 70.

Agua é simultaneamente fonte de hidratação e obstáculo. Criaturas não podem
atravessar células marcadas como água, embora possam permanecer nelas para
hidratar.

## Determinismo

O entry point da simulação recebe um seed. WorldGrid, criaturas e genética usam
geradores pseudoaleatórios controlados por esse seed. A mesma seed, nas mesmas
condições e plataforma, deve produzir o mesmo estado observável.

## Métricas

- população;
- nascimentos;
- mortes;
- geração máxima;
- média de energia;
- média de sede;
- alimento obtido;
- alimento obtido por passo;
- passos simulados.

Estas métricas não provam evolução bem-sucedida por si só. É necessário comparar
seeds, baseline sem mutação e condições equivalentes.
