[English](control-design.md) | **Português (Brasil)**

# Desenho operacional e de controles IAM

| ID | Objetivo | Dono | Desenho e meta |
| --- | --- | --- | --- |
| IAM-01 | Identidades únicas e responsabilizáveis | RH / Operações IAM | Um ID por pessoa, vínculo ativo antes do provisionamento |
| IAM-02 | Privilégio mínimo e RBAC | Dono da aplicação | Solicitar papel de catálogo, validar departamento e tipo de vínculo, registrar aprovação |
| IAM-03 | Ciclo de vida tempestivo | Operações IAM | Novo acesso só na data aprovada; corrigir movimentações rotineiras em 2 dias úteis; desabilitar desligados em 4 horas do desligamento efetivo; saídas planejadas no horário efetivo |
| IAM-04 | SoD | Governança SI | Verificar conflito entre sistemas antes de grant e nas revisões; bloquear salvo exceção formal temporária |
| IAM-05 | Recertificação | Dono da aplicação | Revisar por intervalo do catálogo; remover acesso injustificado; guardar decisão assinada e evidência |
| IAM-06 | Privilégios | Governança SI | Conta elevada nominal, MFA, ativação temporária e logs; restringir acesso permanente; revisar a cada 30 dias |
| IAM-07 | Exceções | Dono do risco | Justificativa, controles compensatórios, aprovador, validade e renovação; vencimento não autoriza |
| IAM-08 | Evidência e monitoramento | Governança SI | Registrar evento, decisão, horários, aprovador, concessão, evidência e encerramento; auditoria amostra |

Metas fictícias corporativas, não exigências normativas/legais. Quatro horas corridas; dias úteis conforme calendário da unidade. Desligamento urgente escalado imediatamente.

## Matriz RACI

R executa, A responde, C consultado, I informado; uma responsabilidade final por atividade.

| Atividade | RH | Gestor | Dono app | IAM Ops | Governança SI | Auditoria |
| --- | --- | --- | --- | --- | --- | --- |
| Confirmar evento | A/R | C | I | I | I | I |
| Definir catálogo | I | C | A/R | C | C | I |
| Aprovar necessidade | I | A/R | C | I | I | I |
| Aprovar acesso sensível | I | C | A/R | I | C | I |
| Provisionar/revogar | I | I | C | A/R | C | I |
| Aprovar exceção SoD | I | C | R | I | A | I |
| Certificar acesso | I | R | A | C | C | I |
| Monitorar controles | I | I | C | R | A | C |
| Amostrar evidências | I | I | I | C | C | A/R |

## Ciclo de vida

| Evento | Entradas | Ações | Evidências |
| --- | --- | --- | --- |
| Admissão | RH, início/fim, gestor, departamento e vínculo verificados | Gestor solicita; dono aprova sensíveis; IAM verifica elegibilidade/SoD, provisiona na data ou após, habilita MFA exigido | ID RH, solicitação/aprovação, horário de grant, controle |
| Movimentação | Data efetiva e novas atribuições | Comparar papéis; remover obsoletos antes dos incompatíveis; recertificar retidos; sobreposição temporária via exceção | Diferenças, aprovações, antes/depois, revogação e validade |
| Desligamento | RH ou escalação validada | Desabilitar diretório/sessões; revogar papéis/tokens; transferir responsabilidade; verificar sistemas; terceiros expiram no fim do contrato | Data efetiva, horário de bloqueio, evidências downstream e escalações |
| Readmissão | Novo evento autoritativo, revisar vínculo da identidade | Somente acessos justificados pelo fluxo de admissão, sem restaurar histórico automaticamente | Novas aprovações e verificação |

## Engenharia de papéis

Capacidades por aplicação; papel básico DIR-BASE aprovado para empregados e terceiros ativos; funções específicas solicitadas expressamente. Verificar elegibilidade, dono, risco, frequência e limite. Não conceder administração ampla para solucionar problema operacional. Mudança requer análise de impacto/SoD, identidades afetadas e aprovação do dono.

Privilegios: identidade elevada nominal separada e mecanismo aprovado de duração limitada, quando disponível. DIR-PRIV-ADMIN é elegibilidade/concessão ilustrativa, não sessão real ou ativação validada. Logs e MFA exigem evidências independentes.
