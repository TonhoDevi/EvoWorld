# Plano incremental de implementacao — EvoWorld

> Este arquivo e mantido como registro historico do MVP. O planejamento ativo
> da expansao 3D/God Mode, aprovado depois da validacao do nucleo, esta em
> [GOD_MODE_ULTRA_PLAN.md](GOD_MODE_ULTRA_PLAN.md).

## Restricoes

- Prazo: tres dias.
- Etapa atual: implementação incremental do MVP.
- Nenhuma feature da simulacao sera criada antes da aprovacao da Etapa 0.
- Testes, validacoes e evidencias sao entregaveis de cada marco.
- Nao publicar, commitar, enviar ou instalar dependencias sem autorizacao.

## Estado atual da implementacao

- Godot 4.8 stable instalado e verificado.
- Marcos D1.1 a D3.4 implementados no workspace.
- Mapa ambiental por preset e seed implementado.
- Oceano, praia, lagos, floresta e zonas secas implementados.
- Ciclo dia/noite, chuva e temperatura implementados no núcleo.
- Desvio seguro de criaturas da fronteira oceânica implementado.
- Fisiologia de necessidade, descanso, humor, ansiedade, doença e reprodução sexual implementada.
- Rede recorrente 16→6→4 integrada ao estado da criatura.
- Campo contínuo de alimento, capacidade por bioma e pulsos de recurso implementados.
- Visual procedural por bioma e criatura aprimorado.
- HUD com fontes licenciadas e painel cerebral da criatura implementado.
- Atribuição MIT/OFL registrada em THIRD_PARTY_NOTICES.md.
- Eigenwesen e PETRI usados como referências licenciadas, não como substituto integral.
- Projeto abre no headless.
- Cena principal executa no headless.
- Testes principais passam com 0 falhas.
- Runner de experimento evolved/baseline executa no headless.
- O estado funcional inicial foi publicado no commit 82aa3c7.

## Marco 0 — Fundacao

Estado atual:

- Repositorio Git sem commits.
- Apenas `Baixar EvoWorld_MASTER_PLAN.md` existe na raiz.
- O nome canonico citado no plano nao existe no filesystem.
- Godot nao foi encontrado no PATH, em locais comuns ou no registro/winget.
- Git, GitHub CLI, VS Code, Python e dotnet foram encontrados.
- Nenhuma ferramenta GDScript de lint/format/test foi encontrada.
- Nenhuma extensao relevante do Copilot/Godot/GDScript foi encontrada no VS Code.
- `origin/main` existe apenas como referencia remota ausente; a branch local main nao possui commits.

Tarefa zero antes do Dia 1:

1. Apos a aprovacao, confirmar se `Baixar EvoWorld_MASTER_PLAN.md` deve ser renomeado para `EvoWorld_MASTER_PLAN.md`.
2. Instalar Godot 4.x somente se o usuario autorizar ou houver uma necessidade demonstrada.
3. Criar o projeto Godot apenas no marco apropriado.

## Dia 1 — Mundo vivo

### D1.1 — Scaffold do projeto

Dependencias: Marco 0 aprovado.

Entrega:

- `project.godot`;
- cena principal minima;
- pasta `src/core`;
- configuracao de renderizador e input;
- estrutura inicial de testes.

Aceite:

- Godot abre o projeto no headless;
- no renderer, uma cena vazia minima abre sem erro critico.

Validacao sugerida:

```powershell
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/run_tests.gd --quit
```

Observacao: os comandos acima devem ser ajustados somente quando a versao do Godot estiver instalada e a API real tiver sido confirmada.

### D1.2 — Grid e recursos

Dependencias: D1.1.

Entrega:

- grade fixa ou seedada;
- celulas de solo, grama, agua e alimento;
- renovacao configuravel;
- API para adicionar/remover agua e adicionar alimento.

Aceite:

- limites de mapa sao respeitados;
- intervencao altera o estado em uma semente fixa;
- nenhuma celula visual exige Node dedicado.

Validacao:

- testes unitarios de limites e consumos;
- teste headless da semente.

### D1.3 — Estado e ciclo de vida

Dependencias: D1.1 e D1.2.

Entrega:

- estado tipado de criatura;
- energia, sede, idade e posicao;
- movimento, morte e metabolismo;
- limites configuraveis de populacao.

Aceite:

- recursos diminuem energia/sede;
- criatura morre ao atingir limites;
- a populacao nunca ultrapassa o teto configurado;
- o nucleo nao referencia cenas/sprites.

Validacao:

- testes de energia, sede, idade, morte e limites.

### D1.4 — Reproducao inicial

Dependencias: D1.3.

Entrega:

- custo de reproducao;
- regra minima de elegibilidade;
- ID e geracao.

Aceite:

- reproducao cria um descendente legivel;
- pai e descendente alteram energia conforme custo;
- limite de populacao e reprodutibilidade sao respeitados.

Validacao:

- testes de reproducao e limites.

### D1.5 — Renderizacao e controles basicos

Dependencias: D1.2 e D1.3.

Entrega:

- mapa legivel;
- criaturas reconheciveis;
- pan e zoom simples;
- pausa e 1x;
- ferramentas basicas de agua/alimento.

Aceite:

- projeto abre e renderiza sem erros criticos;
- o usuario consegue alterar recursos;
- criaturas respondem mecanicamente;
- pausa impede passos da simulacao sem alterar dados.

Validacao:

- execucao manual curta;
- teste headless sem erro.

Saida do Dia 1:

- o mundo vive, cria, consome, morre e responde a intervencoes.

## Dia 2 — Neuroevolucao

### D2.1 — Sensores normalizados

Dependencias: D1.2 e D1.3.

Entrega:

- vetor fixo de observacoes;
- direcao/distancia normalizadas de alimento e agua;
- energia e sede normalizadas.

Aceite:

- vetores permanecem em limites definidos;
- observacoes sao deterministicas para uma situacao fixa.

Validacao:

- testes de normalizacao e limites.

### D2.2 — Rede neural pequena

Dependencias: D2.1.

Entrega:

- rede feedforward configuravel;
- entrada, camada oculta e saidas definidas;
- inferencia deterministica.

Aceite:

- uma entrada fixa gera uma saida fixa;
- o custo de inferencia e limitado;
- as saidas controlam movimento real.

Validacao:

- testes da rede e benchmark simples de throughput.

### D2.3 — Genoma, heranca e mutacao

Dependencias: D1.4 e D2.2.

Entrega:

- genoma inclui pesos da rede;
- parametros opcionais para velocidade/metabolismo/percepcao;
- mutacao controlada e seedada;
- diversidade inicial configuravel.

Aceite:

- descendentes herdam e variam parametros;
- seed fixa reproduz o mesmo resultado;
- crescimento continua limitado.

Validacao:

- testes de heranca, mutacao e determinismo.

### D2.4 — Metricas e runner headless

Dependencias: D1.3 e D2.3.

Entrega:

- contadores por geracao;
- energia media, sobrevivencia, nascimentos/mortes;
- eficiencia objetiva;
- comparacao por seeds;
- baseline sem mutacao se caber no prazo.

Aceite:

- runner executa sem interface;
- o mesmo seed gera o mesmo resumo;
- metricas sao exportaveis em formato simples.

Validacao:

- testes de runner;
- execucao headless com duas seeds.

Saida do Dia 2:

- sucessivas geracoes possuem genomas variados e dados verificaveis;
- nenhuma melhora e afirmada sem comparacao demonstravel.

## Dia 3 — Laboratorio interativo e entrega

### D3.1 — Controle temporal completo

Dependencias: D1.5 e D2.4.

Entrega:

- 0,25x, 1x e 4x;
- modo rapido desacoplado da renderizacao;
- limites de passo por frame.

Aceite:

- pause/velocidade nao alteram regras;
- o passo fixo permanece consistente;
- a aceleracao nao promete desempenho nao medido.

Validacao:

- teste manual de mudanca temporal;
- teste deterministico em modo batch.

### D3.2 — Inspecao e metricas visuais

Dependencias: D1.5 e D2.4.

Entrega:

- selecao de individuo;
- ID, idade, energia, sede, geracao e genoma resumido;
- linhagem quando estiver pronta;
- graficos simples de populacao e sobrevivencia.

Aceite:

- os dados mostrados correspondem ao estado do nucleo;
- selecionar individuo nao altera sua simulacao.

Validacao:

- verificacao manual com seed curta.

### D3.3 — Experimentos comparativos

Dependencias: D2.4.

Entrega:

- execucao antes/depois de intervencao;
- comparacao entre seeds;
- baseline documentado.

Aceite:

- comandos para reproduzir os experimentos;
- resultados brutos ou resumo persistido;
- limitacoes registradas.

Validacao:

- pelo menos um conjunto automatizado de seeds, se houver tempo.

### D3.4 — Qualidade, arte minima e documentacao

Dependencias: marcos de entrega anteriores.

Entrega:

- visual natural minimo;
- README;
- docs de arquitetura, evolucao e experimentos;
- correcoes de desempenho e erros.

Aceite:

- build jogavel demonstravel;
- nenhum erro critico observado;
- testes relevantes passam;
- README permite reproduzir instalacao, controles e experimentos.

## Validacoes globais

Antes de cada checkpoint:

1. `git status --short --branch`.
2. Abrir o projeto no headless do Godot.
3. Executar o runner de testes do projeto.
4. Verificar loops e crescimento de populacao.
5. Atualizar documentacao diretamente relacionada.
6. Registrar comandos e resultados sem inferir sucesso nao observado.

## Regra de corte

- Se o Dia 2 atrasar, reduzir arte, graficos e ferramentas extras.
- Preservar sensores, rede pequena, genoma, mutacao, headless e metricas.
- Se neuroevolucao nao produzir melhora, relatar inconclusivamente.
- Nao substituir selecao por movimento roteirizado.
