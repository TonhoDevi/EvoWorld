# Estrategia de agentes e skills

## Estado atual observado

- VS Code identificado: versao `1.151.1`.
- Nenhuma extensao relevante de Copilot, Godot ou GDScript foi encontrada na lista de extensoes instalada.
- Portanto, nao foi confirmado que GitHub Copilot Agent ou recursos de Custom Agents estejam ativos neste ambiente.
- A ausencia de extensao nao impede manter instrucoes nativas em `.github/copilot-instructions.md`.

## Recomendacao principal

Usar uma unica instrucao permanente em `.github/copilot-instructions.md` e o Copilot Agent nativo do VS Code. Nao adicionar ECC, plugins ou dezenas de skills nesta etapa.

## Custom Agents

Criar custom agents somente depois que o suporte estiver confirmado pela extensao/versao ativa.

Se forem necessarios, o conjunto minimo deve ser:

1. `evoworld-implementer.agent.md`: implementa marcos pequenos no nucleo e na UI.
2. `evoworld-scientific-reviewer.agent.md`: revisa simulacao, parametros, metricas e linguagem cientifica.
3. `evoworld-quality-reviewer.agent.md`: revisa testes, determinismo, desempenho e regressoes.

Nao criar agentes separados para cada camada. Isso duplicaria instrucoes e aumentaria o risco de conflito.

## Agent Skills

Nao criar skill local inicialmente. Skills externas podem ser avaliadas apenas depois de haver uma tarefa recorrente que seja realmente atendida por uma delas.

Quando uma skill for considerada:

- auditar o arquivo `SKILL.md` e todos os scripts chamados;
- confirmar que nao baixa dependencias nem envia dados;
- verificar utilidade concreta no projeto;
- evitar wrappers de instrucoes ja presentes no copilot-instructions;
- remover quando deixar de ser necessaria.

## ECC

ECC sera desativado nesta etapa. O projeto nao precisa de um framework amplo de agentes para atingir o MVP. Recursos nativos e um conjunto pequeno de instrucoes sao mais simples e auditaveis.

ECC pode ser reconsiderado apenas para uma necessidade demonstrada, como um workflow de validacao que nao seja duplicado pelas ferramentas nativas.

## Operacao recomendada

1. Copilot implementa um marco pequeno por vez.
2. Qualquer agente especializado recebe o marco, arquivos relevantes e criterio de aceitacao.
3. O agente nao altera arquivos fora do marco sem justificativa.
4. Testes e resultados reais sao apresentados ao usuario antes do marco seguinte.
5. Commits, push e GitHub ficam fora da operacao automatizada sem autorizacao.
