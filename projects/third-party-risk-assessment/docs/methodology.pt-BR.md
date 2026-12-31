[English](methodology.md) | **Português (Brasil)**

# Metodologia de garantia de fornecedores

Crítico: serviço essencial ou acesso privilegiado; alto: tratamento de dados pessoais sem condição crítica; padrão: nenhuma destas condições. Premissas, não classificação regulatória. Compras recebe, dono valida dependência, SI revisa evidência técnica, privacidade/jurídico avaliam papéis/contrato, dono de risco aprova ou rejeita.

Dez questões originais: governança, IAM, incidentes, continuidade, vulnerabilidades, privacidade, contrato, subfornecedores, saída e garantia. Aplicabilidade por flags; desconhecido nunca N/A. Pass=1, Partial=0,5, Fail=0; Unknown sem nota, N/A excluído. Pesos 1–3 ilustrativos. Cobertura ponderada = peso avaliado aplicável/peso aplicável × 100; nota = pontos/peso avaliado × 100. Sem nota se nenhuma evidência; não risco residual.

## Decisão em ordem

1. Bloquear/escalar se qualquer critério obrigatório aplicável não for Pass, cobertura abaixo de 80%, nota ausente ou abaixo de 70%. Critérios: MFA/restrição privilegiada, objetivo de recuperação/teste de restauração crítico, contrato presumido de operador, escalação de incidentes para crítico.
2. Revisão condicional se cobertura ou nota abaixo de 100% sem bloqueio; analisar ações e autoridade para aceitar antes de onboarding.
3. Elegível à análise de aprovação somente com cobertura e nota completas, não contratação/conexão/tratamento/aprovação.

Limites sobre valores não arredondados, flags desconhecidas e falhas separadas. Toda resposta não Pass gera ação, dono, evidência de encerramento. Revisão crítica 90 dias, alta 180, padrão 365 e após mudanças materiais, incidentes, subcontratados ou dados. Sem agendamento.

R-G15 da Painel de Riscos é hipótese não validada, permanece aberta. NIS2/DORA podem reutilizar metodologia/evidências com avaliação legal separada. [NIST SP 800-161 Rev. 1 Update 1](https://csrc.nist.gov/pubs/sp/800/161/r1/upd1/final), [NIST SP 1326](https://csrc.nist.gov/pubs/sp/1326/final); pesos, limites e perguntas são próprios.
