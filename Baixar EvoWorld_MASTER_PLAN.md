# EvoWorld — Master Plan e instruções para GitHub Copilot

> Documento de transferência de contexto e execução. Leia integralmente antes de modificar arquivos. Estado: planejamento aprovado conceitualmente; instalação, repositório e implementação ainda precisam ser verificados. Não alegue que etapas foram realizadas sem inspecionar o ambiente.

## 1. Visão e motivação

Construir em **três dias** um pequeno mundo natural 2D, interativo, no qual criaturas autônomas sobrevivem, se reproduzem e **evoluem ao longo das gerações**. O usuário observa e intervém: adiciona água e alimento, modifica terreno e, futuramente, introduz espécies. Deve ser divertido contemplar o mundo em velocidade lenta e também acelerar a simulação para investigar resultados após muitas gerações.

Não é um SaaS, uma solução para problema cotidiano nem um exercício didático genérico. É um experimento fascinante com experiência de *god game*, mas sustentado por simulação verificável. Evitar repetir o erro de escopo do projeto anterior VideoMaker3D: primeiro um núcleo realmente funcional, depois expansão.

### Prioridades, em ordem (pesos aprovados)

| Critério | Peso |
|---|---:|
| Fascínio, diversão e interesse pessoal | 5,06 |
| Conhecimento e experiência | 3,38 |
| Potencial futuro | 2,25 |
| Prestígio profissional | 1,50 |
| Construção de repertório | 1,00 |

Pesos somam 13,19. Se for necessário comparar alternativas, atribuir notas de 0–10 e usar média ponderada. **Prazo de três dias é restrição de escopo, não licença para declarar sucesso sem testes.**

## 2. Decisões já tomadas

- Nome provisório: **EvoWorld**.
- **Godot 4.x estável**, edição padrão com **GDScript tipado**, mundo 2D visto de cima. Renderer Compatibility é ponto de partida razoável.
- **Obrigatório: GitHub Copilot no VS Code** como ambiente de implementação; não migrar para Claude Code, Codex ou outra ferramenta.
- Visual **natural**, agradável, simples e coeso: água, terra, grama, vegetação e pequenos animais reconhecíveis; preferir pixel art/low-poly 2D estilizado, sem 3D ou rigs complexos.
- O usuário delegará a maior parte da programação ao Copilot e **estudará o código depois**. Documentação arquitetural e explicações de algoritmos são entregáveis.
- Separar estado/lógica da simulação de renderização e interface. Permitir simulação headless para experimentos rápidos.
- Núcleo de IA: **neuroevolução**, isto é, pequenas redes neurais cujos parâmetros são herdados com mutações e selecionados indiretamente pela sobrevivência/reprodução. Não chamar isso de aprendizado individual por reforço. O comportamento emergente não é garantido.
- O usuário pode pausar, observar devagar e avançar rapidamente no tempo.
- Considerar ECC (affaan-m/ECC) apenas **seletivamente**; priorizar recursos nativos do Copilot e evitar instalar centenas de skills/hook sem auditoria e necessidade.

## 3. MVP estrito (entrega mínima de três dias)

### Mundo e interação
1. Mapa 2D pequeno, inicialmente fixo ou gerado por seed, com solo, grama, água e alimento renovável. Visão superior, câmera com pan e zoom.
2. Ferramentas simples para **adicionar/remover água** e **adicionar alimento** durante a execução. A água deve ter consequência mecânica clara (ex.: fonte de hidratação, obstáculo ou ambos, documentado); nunca apenas efeito visual.
3. Um único tipo de criatura herbívora, visualmente legível, com energia, sede, idade, percepção, movimento, alimentação, hidratação, morte e reprodução. A reprodução deve ter custo e regras explícitas.
4. Controles: pausa, 0,25×, 1×, 4×, e modo rápido de simulação desacoplado da taxa de renderização, sujeito ao desempenho. Não prometer 100× se o hardware não sustentar.
5. Inspeção de indivíduo: ID, idade, energia, sede, geração, genoma resumido e, se possível, linhagem.

### Neuroevolução verificável
6. Percepções normalizadas (ex.: direção/distância de alimento e água, energia, sede, obstáculos) alimentam uma rede pequena feedforward; saídas determinam direção e intensidade de movimento. Definir arquitetura, limites e custo de inferência em documento.
7. Genoma inclui parâmetros da rede e opcionalmente traços como velocidade/metabolismo/percepção. Descendentes herdam com mutações controladas; manter diversidade genética.
8. Seleção emerge da reprodução e sobrevivência, sem codificar uma estratégia vencedora. Evitar recompensas artificiais que finjam evolução.
9. Seed reprodutível e modo de teste headless. Registrar população, nascimentos, mortes, gerações, média de energia, sobrevivência e pelo menos uma métrica objetiva de eficiência (por exemplo alimento obtido por unidade de energia/tempo).
10. Comparar **população inicial versus descendentes** sob condições equivalentes e múltiplas seeds. Se não houver melhora, relatar honestamente. Adicionar baseline de controle sem mutação ou política aleatória, se couber no prazo.

### Qualidade mínima
11. Testes automatizados para energia, consumo de recursos, reprodução, herança/mutação, morte, limites de mapa e determinismo com seed.
12. Execução sem erros críticos, sem loops infinitos, sem explosão populacional descontrolada, sem regressões evidentes de FPS. Definir limites configuráveis de população.
13. README com instalação, execução, controles, limitações, experimentos reproduzíveis; docs/ARCHITECTURE.md, docs/EVOLUTION.md e docs/EXPERIMENTS.md.

## 4. Fora do MVP (backlog, não implementar antes da validação)

- Predadores e presas, múltiplas espécies, introdução de novos animais pelo jogador.
- Clima, estações, biomas, ecologia complexa, doenças, comunicação, comportamento social.
- Reinforcement Learning durante a vida, PyTorch/Python, 3D, multiplayer, economia, narrativas e efeitos gráficos avançados.
- Simulação de fluidos: a ferramenta de água pode pintar células com regras simples; não exigir hidrodinâmica.

**Importante:** o desejo de introduzir um animal específico e alterar o equilíbrio do ecossistema é parte da visão de longo prazo, mas fica para depois de um ciclo evolutivo convincente com uma espécie.

## 5. Arquitetura sugerida (ajustável mediante justificativa)

- `SimulationCore`: estado do mundo e loop de passos discretos com delta de simulação fixo; não depender de nodes visuais para regras.
- `WorldGrid`: células/terreno, água, vegetação/alimento e alterações feitas pelo jogador.
- `CreatureState` + `CreatureSystem`: estado e ciclo de vida dos indivíduos.
- `SensorSystem`: constrói vetor de observações consistente e normalizado.
- `NeuralController`: inferência de rede pequena e determinística.
- `GeneticsSystem`: reprodução, herança e mutação, com gerador pseudoaleatório controlado.
- `SimulationMetrics` e `ExperimentRunner`: coleta de dados, execução sem renderização, comparação de seeds e baselines.
- `WorldView` e `HUD`: representação visual, seleção de criaturas, ferramentas de edição, controle temporal e gráficos simples.

Usar composição e dados simples onde possível. Evitar criar um Node por célula do mapa ou arquitetura distribuída desnecessária. Godot `TileMapLayer` pode ajudar no terreno; não usar centenas de Nodes por criatura sem avaliar desempenho. Não adicionar Python/serviço FastAPI apenas por associação com IA.

## 6. Plano de execução em três dias

### Dia 1 — Um mundo que vive
- Verificar ambiente, criar/importar projeto Godot e Git; estabelecer instruções e testes mínimos.
- Implementar mapa, recursos, criatura com ciclo de vida e interface visual básica.
- Ferramentas para adicionar água/alimento; pausa e 1×.
- **Critério de saída:** abrir o projeto, ver criaturas buscando recursos, reproduzindo e morrendo; intervenção do usuário altera a simulação de maneira observável.

### Dia 2 — Um mundo que evolui
- Implementar sensores, rede neural pequena, genoma, mutação, reprodução e seed.
- Testes de herança e determinismo; runner headless e métricas.
- **Critério de saída:** sucessivas gerações com genomas variados e dados verificáveis. Não afirmar melhora sem comparação com baseline.

### Dia 3 — Laboratório interativo e entrega
- Controle de tempo lento/rápido, câmera, seleção de indivíduos, métricas e gráficos.
- Experimentos antes/depois de intervenção ambiental; comparação entre seeds e baseline.
- Refinar visual com assets simples/licenciados ou próprios, melhorar UX, documentação e correções.
- **Critério de saída:** build jogável e demonstrável, README reproduzível, testes passando, resultados e limitações registrados.

**Regra de corte:** se o Dia 2 atrasar, reduzir arte, gráficos e ferramentas extras; preservar núcleo evolutivo e evidências. Se a neuroevolução não funcionar, não maquiar com movimentos roteirizados: entregar a simulação e registrar o experimento como inconclusivo.

## 7. Instruções operacionais para o GitHub Copilot Agent no VS Code

Você é o agente implementador principal deste projeto. Antes de codificar:

1. Inspecione o workspace, Git, versão instalada do Godot, extensões e arquivos existentes. **Não assuma que o usuário já criou o projeto**; o roteiro anterior foi apenas uma orientação.
2. Leia este documento e apresente um plano concreto, riscos e estrutura de pastas. Identifique decisões técnicas realmente abertas e recomende defaults. Evite perguntas desnecessárias.
3. Configure `.github/copilot-instructions.md` com invariantes: núcleo desacoplado da renderização; GDScript tipado; testes; documentação; não inventar resultados; não expandir escopo sem aprovação.
4. Se útil, crie agentes específicos em `.github/agents/` para arquitetura, revisão científica e revisão de qualidade, conforme suporte real da versão instalada do Copilot. Não instalar ECC integralmente. Revise qualquer skill/hook externo antes de executá-lo.
5. Trabalhe por marcos pequenos, com checkpoints Git claros. Não apagar arquivos ou sobrescrever alterações preexistentes sem autorização. Não publicar nem enviar dados para serviços externos sem aprovação.
6. Para cada marco: implementar, rodar validação automatizada (incluindo Godot em modo headless quando disponível), corrigir erros, atualizar docs e apresentar evidência concisa do que funciona.
7. Diferencie **observação, hipótese e conclusão** nos relatórios científicos. Evolução genética não implica inteligência geral; sucesso de uma seed não demonstra generalização.
8. Preserve arquivos simples, legíveis e comentados onde o algoritmo não for óbvio; o usuário pretende estudar a implementação posteriormente.
9. Não gastar horas preparando infraestrutura de agentes. A prioridade é entregar um mundo vivo e evolutivo em três dias.

### Primeira tarefa para o Copilot

**Leia `EvoWorld_MASTER_PLAN.md`, inspecione o repositório e prepare a Etapa 0 (ambiente + arquitetura + plano de execução). Não implemente ainda toda a simulação em um único passo.** Apresente a estrutura sugerida, comandos de validação para o ambiente Windows, critérios de aceitação do Dia 1 e eventuais bloqueios. Depois prossiga conforme aprovação do usuário.

## 8. Critérios de aceitação do produto

- [ ] Godot abre o projeto sem erros críticos.
- [ ] Mundo natural 2D legível com água, alimento e criaturas.
- [ ] Ações do usuário alteram recursos/terreno e afetam a sobrevivência.
- [ ] Criaturas têm ciclo de vida completo e descendentes herdáveis com mutação.
- [ ] Rede neural participa de fato das decisões; não apenas existe no código sem ser usada.
- [ ] Pausa, observação lenta e avanço acelerado funcionam sem alterar incorretamente as regras.
- [ ] Simulação determinística sob seed fixa em condições equivalentes, na medida do possível.
- [ ] Métricas e experimento de comparação com baseline disponíveis.
- [ ] Testes relevantes executados e documentados.
- [ ] README e documentação permitem estudar e reproduzir os resultados.

## 9. Riscos e limites honestos

- Três dias são suficientes apenas para um MVP enxuto, não para um ecossistema biologicamente realista.
- Comportamentos emergentes e melhora ao longo das gerações **não são garantidos**; dependem de pressão seletiva, recursos, sensores e parâmetros.
- Acelerar o tempo pode exigir simulação headless/batch; não equivale a aumentar FPS.
- Recursos visuais externos exigem checagem de licença; evitar gastar o prazo com criação de arte complexa.
- Separar métricas de performance (FPS, passos/s) de métricas evolutivas (sobrevivência, eficiência, reprodução).
- O Copilot pode escrever código e testes, mas resultados científicos precisam de validação efetiva.

## 10. Futuro possível

Depois de validar o MVP: predadores, competição, espécies com dietas diferentes, seca e recuperação, mapas maiores, aprendizagem individual por RL, coevolução, ecologia mais sofisticada e experimentos comparativos. Priorizar expansões pelo interesse e evidência, não por hype.
