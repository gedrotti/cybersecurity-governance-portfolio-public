[English](access-review.md) | **Português (Brasil)**

# Procedimento de certificação e exceções de acesso

1. Operações IAM exporta inventários datados, reconcilia contagens e donos; escala metadados ausentes.
2. Governança verifica elegibilidade, vínculo, validade, SoD e idade de revisão; sinaliza exceções e alto risco.
3. Gestores confirmam necessidade; donos decidem manter, revogar ou investigar. Revisor autorizado distinto certifica acesso próprio; Governança revisa privilégios/SoD e controles compensatórios.
4. Resposta em 10 dias úteis; atrasos escalados ao dono e Governança; silêncio não é aprovação.
5. Operações IAM revoga conforme prazo de ciclo de vida ou tratamento aprovado; confirma remoção no inventário autoritativo.
6. Governança concilia decisões e ações, acompanha pendências e encerra; só contabilizar revogação após verificação.

Periodicidade: privilégios 30 dias, alto risco 90, médio/baixo 180, salvo intervalo menor no catálogo. Transferências, desligamentos, alterações e incidentes antecipam revisão. Dias corridos; vencimento na data limite, atraso no dia seguinte.

| Campo de revisão | Valor obrigatório |
| --- | --- |
| ID/ciclo | Identificador único e data do snapshot |
| Identidade/papel | IDs estáveis e aplicação |
| Revisor | Nome, responsabilidade e independência |
| Decisão | Manter, revogar ou investigar |
| Justificativa | Evidência de necessidade ou risco |
| Prazo | Meta de tratamento |
| Encerramento | Evidência de concessão/remoção, horário, verificador |

## Exceções

ID, concessões, conflito/controle, risco, justificativa, controle compensatório, dono do risco, aprovação e validade. Segundo aprovador independente para alto risco e máximo 90 dias; renovação exige nova justificativa. Nenhuma exceção ativa na amostra; ausência/expiração não autoriza.

| Prioridade | Exemplo | Resposta proposta |
| --- | --- | --- |
| Crítica | Desligado ativo ou privilégio expirado | Escalação imediata; verificar revogação |
| Alta | SoD, papel inelegível ou concessão órfã | Investigar; corrigir ou aprovar tratamento em 2 dias úteis |
| Média | Recertificação atrasada | Decidir ou escalar; meta 10 dias úteis |

Achados são observações, não incidentes comprovados; priorizar por criticidade e evidência. Contar identidades únicas separadamente.
