# Neuroevolução

## Contrato do núcleo evolutivo

A neuroevolução do MVP usa redes recorrentes pequenas cujos parâmetros fazem
parte do genoma de cada criatura. O comportamento não é controlado por um
estado vencedor escrito no código.

## Decisão: A Primeira Divergência

Uma linhagem é um ramo observado da população herbívora, não uma nova espécie
biológica comprovada. O núcleo decide quando há evidência; a apresentação
apenas lê eventos. A referência funcional é congelada, não uma média móvel
que apagaria a divergência a cada geração. A versão 1 mede a média das
diferenças absolutas divididas pela amplitude de cada traço:

```text
D = 0,70 * média(velocidade, metabolismo, percepção, longevidade,
                 resistência, descanso, natação)
  + 0,30 * média(tamanho, pernas, adaptação térmica, gordura)
```

Pesos neurais e cosméticos ficam de fora. Versões diferentes não são
comparáveis. Aos 20% nasce uma **candidata**. Para confirmar são necessários
sete vivos, descendência do fundador histórico, persistência por dois
intervalos de reprodução e isolamento. A morte do fundador não apaga a origem.
Uma diferença de eficiência sem pares da mesma geração, bioma e origem não
demonstra vantagem. Os objetivos são opcionais e não concedem mutações ou
recursos.

Cada janela tem 120 passos (12 s). São necessários pelo menos 240 passos,
nascimentos em duas janelas, 70% dos vivos a pelo menos 18% da referência,
encontros e reprodução interna. Cruzamentos não podem passar de 25% dos
nascimentos nem de 25% dos encontros. Limites: 128 ramos e 256 eventos.
O índice descritivo é a média de `alimento/(alimento+s)`, `água/(água+s)`
e `min(1, idade/vida_alvo)`, com `s = max(1, idade)`.

## Forma de vida e expressão

Mamífero, réptil e ave são três planos corporais escolhidos por mundo. Todos
continuam herbívoros e usam o mesmo sistema de decisões. A escolha altera
pernas, postura, cabeça, cauda e interpretação da ação; não concede aptidão,
alimento, reprodução ou mutação adicional. Sem vantagem codificada, uma
forma não pode ser declarada vencedora por motivo visual.

O corpo não cria personalidade paralela. Um símbolo “Observando” só aparece
quando o estado de atenção existe. Pausas, olhares e passos são lidos a partir
de `GoalId`/`ActionId`, necessidade fisiológica e alvo real. O save v7 persiste
a forma do mundo; saves anteriores migram conservadoramente para mamífero.

```text
Menu → Novo mundo (sandbox ou desafio) → Observação
     → Continuar / Biblioteca / Configurações / Créditos → Voltar
Mapa → [Candidata · 20% · 1/7] → [Confirmada · 7+ · isolamento]
     → Árvore → Ficha: fundador, passo, local, traços, amostra → Apelido
     → Diário: nascimento do ramo → confirmação → eventual epitáfio
```

| Referência de interação | Aplicação | Limite |
|---|---|---|
| Sims | necessidade e intenção | sem controlar decisões |
| Spore | silhueta e nomeação | sem editor ou estágios |
| CK3 | fundador e cronologia | sem política ou guerra |
| 4X | filtros e comparação | sem vitória obrigatória |

Orçamento: um marcador por ramo visível, no máximo oito; um banner de cada
vez. Áudio por eventos em pool limitado, nunca por indivíduo. Sem hit-stop.

## Fisiologia

O estado individual inclui fome, sede, cansaço, humor, ansiedade, temperatura,
abrigo, doença, imunidade, idade e sexo. A utilidade de alimentação considera
o maior entre `fome/100` e `2,8 × (1 − energia/capacidade)²`, limitado a 1.
A refeição satisfaz com fome inferior a 15 e déficit inferior a 8%.
A ansiedade pode cair: ao estresse líquido soma-se `−0,16 × ansiedade`
por segundo, com resultado limitado a [0, 1].

Para `d = tamanho − 1`, a capacidade é `95 + 10d`. O metabolismo basal
recebe fator `1 + 0,35d`, o custo de locomoção `1 + 0,60d` e a velocidade
`1 − 0,25d`. Um corpo maior não é universalmente vantajoso.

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
MultiMesh por nível de detalhe.

## Natação e travessia

A capacidade de natação é um trait genético independente dos pesos neurais.
Água rasa é transitável por toda criatura, com velocidade menor e custo
energético maior. Água profunda exige `swimming_capacity` igual ou maior que a
profundidade normalizada. O gene usa RNG derivado, portanto inicialização e
mutação não consomem o fluxo legado dos pesos, e é salvo desde o schema v5.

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
- probabilidade por tentativa elegível: `min(1, 0,42 × delta × compatibilidade)`;
- descendente inicia com 48 de energia;
- descendente combina partes dos dois genomas;
- descendente recebe mutação controlada;
- taxa de mutação: 10%;
- força máxima de mutação: 0,20;
- geração do descendente é incrementada.

O controle desativa mutação, mas mantém a recombinação dos pais. Assim,
candidaturas também podem surgir sem mutação.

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
