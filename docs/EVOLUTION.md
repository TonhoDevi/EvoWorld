# Neuroevolução

## Contrato do núcleo evolutivo

A neuroevolução do MVP usa redes recorrentes pequenas cujos parâmetros fazem
parte do genoma de cada criatura. O comportamento não é controlado por um
estado vencedor escrito no código.

## Fisiologia

O estado individual inclui fome, sede, cansaço, humor, ansiedade, temperatura,
abrigo, doença, imunidade, idade e sexo. A decisão fisiológica usa prioridades:
sede acima de 55 busca água doce, fome acima de 55 busca alimento, cansaço
acima de 65 busca abrigo e adultos qualificados podem buscar parceiros.

Descansar em floresta reduz cansaço e ansiedade. Falha térmica, doença, idade
avançada e energia baixa podem aumentar estresse e custo metabólico.

## Reprodução sexual

A reprodução exige adulto, sexo oposto próximo, energia pelo menos 75, sede
abaixo de 45, fome abaixo de 45 e cansaço abaixo de 55. O custo é aplicado aos
dois pais. O genoma descendente combina partes dos genomas dos pais e recebe
mutação controlada.

## Sensores

Cada criatura recebe 16 valores normalizados:

1. Energia, de 0 a 1.
2. Fome, de 0 a 1.
3. Sede, de 0 a 1.
4. Cansaço, de 0 a 1.
5. Humor, de 0 a 1.
6. Ansiedade, de 0 a 1.
7. Carga de doença, de 0 a 1.
8. Fração da idade em relação à vida máxima.
9. Direção normalizada do alimento no eixo X.
10. Direção normalizada do alimento no eixo Y.
11. Proximidade normalizada do alimento.
12. Direção normalizada da água no eixo X.
13. Direção normalizada da água no eixo Y.
14. Proximidade normalizada da água.
15. Abrigo atual.
16. Presença de parceiro ou vínculo recente.

A percepção tem raio configurável. Recursos fora desse raio não são observados.
Todos os vetores são limitados para não ultrapassar os intervalos definidos.

## Rede neural

Arquitetura:

- 16 entradas;
- 6 neurônios ocultos;
- 4 saídas;
- ativação `tanh` escondida, `tanh` em movimento X/Y e sigmoide nas duas
  saídas de modulação.

A camada oculta usa memória recorrente curta. Quatro saídas representam
movimento X, movimento Y, desejo de descanso e desejo social. O vetor de
movimento é limitado ao comprimento unitário.

O custo de inferência é proporcional a `entrada × oculto + oculto × saída`,
aproximadamente `16 × 6 + 6 × 4` multiplicações/somas por criatura e passo.

Neste marco, somente movimento X/Y participa da mecânica. As saídas 2 e 3 ainda
são calculadas e aparecem no Neural Lab como “computadas, ainda sem efeito
mecânico”; elas não são apresentadas como causa falsa de descanso ou socialização.

## Genoma

O genoma inclui:

- pesos da entrada para a camada oculta;
- biases da camada oculta;
- pesos da camada oculta para a saída;
- biases da saída;
- multiplicador de velocidade;
- multiplicador de metabolismo;
- multiplicador de percepção.
- sexo;
- vida máxima;
- resistência a doença;
- eficiência de descanso;
- capacidade de natação normalizada de `0` a `1`;
- um `Phenotype` com traits morfológicos limitados e herdáveis.

Pesos são inicializados aleatoriamente com base no seed da criatura. O genoma
não contém uma política vencedora pré-programada.

## Contrato de fenótipo

O fenótipo separa aparência e adaptação visual dos pesos neurais. A primeira
versão controla tamanho corporal, hue, padrões, proporção das pernas, cauda,
orelhas, chifres, pelagem, crânio, adaptação térmica e reserva de gordura.

Traits permanecem dentro de limites definidos, são herdados por crossover,
podem receber mutações raras e produzem dados simples para persistência futura.
A randomização e a mutação do fenótipo usam RNG derivados, preservando o fluxo
aleatório legado da neuroevolução. O schema de save v3 inclui e restaura todos
os traits. A renderização 3D converte esses valores em cor, escala, plenitude,
proporção de pernas/cabeça, orelhas, cauda, chifres e padrão de pelagem em um
único MultiMesh.

## Natação e travessia

A capacidade de natação é um trait genético independente dos pesos neurais.
Água rasa é transitável por toda criatura, com velocidade menor e custo
energético maior. Água profunda exige `swimming_capacity` igual ou maior que a
profundidade normalizada. O gene usa RNG derivado, portanto inicialização e
mutação não consomem o fluxo legado dos pesos, e é salvo pelo schema v5.

O oceano continua infranqueável. Criaturas bebem em margem seca ou água rasa
adjacente; o alvo nunca precisa apontar para o centro profundo de um lago. Uma
célula tornada intransitável faz a criatura esperar e solicitar reavaliação,
sem teletransporte.

## Kernel comportamental isolado

`UtilityGoalSelector` seleciona objetivos por escores normalizados com empate
determinístico, histerese e compromisso mínimo. `ActionStateMachine` executa
transições persistentes como buscar, viajar, consumir, descansar, fugir e
acasalar.

Esse kernel já é integrado ao `CreatureSystem`. Recurso, descanso, hidratação,
alimentação e reprodução seguem objetivo e ação persistentes. `NavigationFieldSystem`
produz o próximo passo para água, comida e abrigo; steering aplica obstáculo,
slope, separação e aptidão de natação. A rede neural continua movimentando
exploração e modula trajetórias direcionadas sem ultrapassar obstáculos.

## Memória, familiaridade e território

As criaturas armazenam no máximo 12–16 memórias de domínio. Uma observação
repetida atualiza o slot existente; alvos sem resultado útil decaem e podem ser
substituídos por evidência melhor. Memórias de perigo alimentam evitação, mas não
selecionam uma ação diretamente.

Comer, beber, descansar e reproduzir com sucesso fortalecem memória e enviam uma
visita produtiva para o sistema territorial. Famílias, grupos e espécie ainda não
possuem regras adicionais de defesa; nesta fase, território e familiaridade são
considerações modestas para abrigo e exploração.

O requisito de causalidade permanece: chegar a uma lembrança de água que não
existe mais registra falha e encerra a ação. Não há teletransporte, hidratação
gratuita ou rota roteirizada para ocultar alvo inválido.

A ação `MATE` reaplica a identidade do parceiro escolhido e respeita o cooldown
dos dois indivíduos. Reavaliação com outro parceiro exige nova seleção de objetivo.

## Reprodução e mutação

Uma criatura pode reproduzir quando:

- idade for pelo menos 10 unidades de simulação;
- energia for pelo menos 75;
- sede estiver abaixo de 45;
- fome estiver abaixo de 45;
- cansaço estiver abaixo de 55;
- o cooldown estiver zerado;
- o limite de população não tiver sido atingido.
- parceiro elegível do sexo oposto estiver próximo.

Regras principais:

- custo do primeiro progenitor: 20 de energia;
- custo do segundo progenitor: 12 de energia;
- aumento de fome e cansaço dos dois pais;
- cooldown: 12 segundos de simulação;
- chance: 2,8% por segundo de simulação;
- descendente inicia com 48 de energia;
- descendente combina partes dos dois genomas;
- descendente recebe mutação controlada;
- taxa de mutação: 10%;
- força máxima de mutação: 0,20;
- geração do descendente é incrementada.

O baseline desativa mutação. Ele herda cópias sem alterar pesos ou traços.

## Ciclo de vida

Por passo fixo:

- energia perde custo basal, fome, temperatura e doença;
- fome ganha `0,32 × metabolismo × delta`;
- sede ganha `0,72 × delta`;
- cansaço ganha `0,18 × delta` ou diminui ao descansar;
- água doce reduz sede em `12 × delta`;
- alimento consumido aumenta energia e reduz fome;
- humor deriva das necessidades fisiológicas;
- ansiedade deriva de necessidades, temperatura e doença;
- idade avança em `delta`;
- morte ocorre com energia zero, sede 100, fome 100, idade/vida máxima ou saúde zero.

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
