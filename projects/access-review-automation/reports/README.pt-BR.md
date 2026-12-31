[English](README.md) | **Português (Brasil)**

# Evidências de revisão

Artefatos gerados offline com dados Governança IAM e decisões inventadas; rastreabilidade do processo, não acessos ou tratamento reais.

* review_queue.csv: uma linha por ativo, revisor, prioridade, prazo e flags.
* action_register.csv: decisão e status de verificação sintética por concessão.
* open_actions.csv: revisão pendente, investigação e revogação não verificada.
* summary.json: cobertura de decisões, proporção de remoções simuladas verificadas; decisões incluem investigação e revogação, não são encerramento.

Hash vincula integridade, não assinatura ou log imutável. Operador e verificador distintos não provam identidade ou remoção real.

Execuções locais: fila, avaliação, segunda execução byte a byte idêntica e 16 testes sem falhas. Data fictícia de avaliação. 15 tarefas, 9 concessões sinalizadas por 8 achados; 5 manter, 5 revogar, 4 investigar, 1 pendente. Cobertura 14/15 = 93,33%; verificação simulada 3/5 = 60%; 2 revogações pendentes. 7 ações abertas (4 investigações, 2 revogações, 1 revisão). Ciclo não concluído.
