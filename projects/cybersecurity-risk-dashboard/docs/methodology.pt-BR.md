[English](methodology.md) | **Português (Brasil)**

# Metodologia de avaliação e relatório de riscos

## Escopo e proveniência

risk_seeds.csv e remediation.csv da Avaliação ISO 27001 unidos 1:1 por ID; divergências de IDs, donos, notas, status ou tratamentos reprovam validação. Somente ações abertas; mudança de status demanda revisão intencional do modelo. Hipóteses, não incidentes; donos e prazos herdados sem aprovação. Probabilidade e impacto 1–5 ordinais assumidos; multiplicação para priorização, não probabilidade ou estimativa financeira.

| Nota | Prioridade | Decisão proposta |
| --- | --- | --- |
| 20–25 | Crítica | Escalar à liderança de riscos; validar urgentemente |
| 15–19 | Alta | Priorizar validação e tratamento |
| 8–14 | Média | Revisar e programar com dono |
| 1–7 | Baixa | Monitorar proporcionalmente |

Faixas do projeto, não exigências NIST/ISO. Probabilidade 1 menos plausível e 5 mais plausível; impacto 1 limitado, 5 severo; não medidos.

| Indicador | Cálculo/interpretação |
| --- | --- |
| Hipóteses abertas | Contagem das ações, carga de trabalho, não população confirmada |
| Concentração alta/crítica | (Críticas + altas)/total × 100; KRI proposto |
| Atrasos | Prazo aberto estritamente anterior à data; KPI proposto, zero não comprova eficácia |
| Pedidos de evidência | Ações Collect evidence, indicador de incerteza |
| Residual avaliado | 0, sem aceitação |

Células do heatmap agrupadas por probabilidade/impacto; cor indica faixa inclusive se vazia. Filtros não mudam métricas globais.

## Decisão

Governança registra hipótese; dono valida cenário/evidência; líder desafia premissas; gestão autorizada escolhe mitigar, evitar, transferir/compartilhar ou aceitar; dono executa; revisor independente verifica encerramento/eficácia; dono autorizado avalia e aceita explicitamente ou escala residual. Proposto, sem executar decisões ou modificar diretório.

Fontes [NIST SP 800-30 Rev. 1](https://csrc.nist.gov/pubs/sp/800/30/r1/final) e [glossário NIST: risk register](https://csrc.nist.gov/glossary/term/risk_register); pontuação e escalação são adaptações, não conformidade.
