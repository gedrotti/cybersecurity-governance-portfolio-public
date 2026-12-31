[English](README.md) | **Português (Brasil)**

# Estudos de caso e resultados visuais

Oito demonstrações independentes de governança de segurança, baseadas exclusivamente em registros fictícios. Os gráficos são visualizações derivadas dos JSONs versionados, não capturas de sistemas reais nem novas execuções dos projetos. Cada caso documenta problema, abordagem, resultado e limitação.

[Manifesto de fontes e hashes](visual-manifest.json) · [Gerador reproduzível](build_visuals.py)

## Framework de Governança IAM

**Problema:** Como um grupo industrial fictício pode atribuir acessos de forma consistente sem comprometer o privilégio mínimo?

**Abordagem:** Desenho de papéis, regras de ciclo de vida e segregação de funções; o validador cruza atribuições com situação da identidade, elegibilidade, validade e datas de revisão.

**Resultado sintético:** 10 papéis e 8 achados (2 críticos, 5 altos e 1 médio). Os achados sustentam a priorização da revisão de acessos.

![10 papéis e 8 achados (2 críticos, 5 altos e 1 médio). Os achados sustentam a priorização da revisão de acessos.](visuals/iam.svg)

**Limitação:** O catálogo e os registros são ilustrativos. Os achados não comprovam revogação real ou eficácia de controles.

[Documentação técnica](../../projects/iam-governance-framework/README.pt-BR.md) · [Fonte dos dados](../../projects/iam-governance-framework/reports/validation.json) · [Entregável](../../projects/iam-governance-framework/reports/evidence-register.pt-BR.md)

## Automação de Revisão de Acessos

**Problema:** Como comprovar decisões de revisão e distinguir uma solicitação de revogação do encerramento verificado?

**Abordagem:** Geração de fila a partir de atribuições sintéticas, registro de decisões vinculadas ao snapshot e conciliação da evidência simulada de remoção.

**Resultado sintético:** 15 atribuições: 5 mantidas, 5 para revogação, 4 para investigação e 1 pendente. Três remoções simuladas verificadas; duas revogações pendentes.

![15 atribuições: 5 mantidas, 5 para revogação, 4 para investigação e 1 pendente. Três remoções simuladas verificadas; duas revogações pendentes.](visuals/access-review.svg)

**Limitação:** O ciclo de revisão está incompleto. As evidências são simuladas; nenhuma alteração de diretório foi feita.

[Documentação técnica](../../projects/access-review-automation/README.pt-BR.md) · [Fonte dos dados](../../projects/access-review-automation/reports/sample/summary.json) · [Entregável](../../projects/access-review-automation/reports/sample/review_queue.csv)

## Avaliação de Lacunas ISO 27001

**Problema:** Como um SGSI fictício pode priorizar tratamento quando faltam evidências?

**Abordagem:** Definição do escopo de verificações temáticas selecionadas, distinção entre itens excluídos e desconhecidos, pontuação dos itens avaliados e plano de ação.

**Resultado sintético:** 20 verificações: 17 avaliadas, 2 desconhecidas e 1 excluída; 15 lacunas e 2 solicitações de evidências.

![20 verificações: 17 avaliadas, 2 desconhecidas e 1 excluída; 15 lacunas e 2 solicitações de evidências.](visuals/iso27001.svg)

**Limitação:** O escopo selecionado não é uma auditoria de certificação completa nem uma declaração de conformidade com a ISO/IEC 27001.

[Documentação técnica](../../projects/iso27001-gap-assessment/README.pt-BR.md) · [Fonte dos dados](../../projects/iso27001-gap-assessment/reports/sample/summary.json) · [Entregável](../../projects/iso27001-gap-assessment/reports/sample/remediation.csv)

## Painel de Riscos de Cibersegurança

**Problema:** Como gestores podem compreender prioridades e exposições não resolvidas de um registro sintético de riscos?

**Abordagem:** Aplicação de limites de pontuação documentados e conversão do registro em painel offline filtrável com ações de tratamento.

**Resultado sintético:** 17 hipóteses: 3 críticas, 8 altas, 5 médias e 1 baixa. Todas permanecem abertas; nenhum risco residual foi avaliado.

![17 hipóteses: 3 críticas, 8 altas, 5 médias e 1 baixa. Todas permanecem abertas; nenhum risco residual foi avaliado.](visuals/risk-dashboard.svg)

**Limitação:** As prioridades são ilustrativas, não aceite de riscos operacionais nem exposição medida.

[Documentação técnica](../../projects/cybersecurity-risk-dashboard/README.pt-BR.md) · [Fonte dos dados](../../projects/cybersecurity-risk-dashboard/reports/sample/summary.json) · [Entregável](../../projects/cybersecurity-risk-dashboard/reports/sample/dashboard.pt-BR.html)

## Avaliação de Riscos de Terceiros

**Problema:** Como decisões de contratação podem considerar evidências de segurança ausentes e critérios obrigatórios?

**Abordagem:** Classificação de fornecedores fictícios, avaliação de due diligence, aplicação de critérios de evidência e recomendações de tratamento.

**Resultado sintético:** Seis fornecedores: 2 em revisão condicional, 3 para retenção/escalonamento e 1 elegível à revisão de aprovação. Nenhum aprovado.

![Seis fornecedores: 2 em revisão condicional, 3 para retenção/escalonamento e 1 elegível à revisão de aprovação. Nenhum aprovado.](visuals/third-party.svg)

**Limitação:** Recomendações não são decisões de compra, aprovações reais ou garantia externa.

[Documentação técnica](../../projects/third-party-risk-assessment/README.pt-BR.md) · [Fonte dos dados](../../projects/third-party-risk-assessment/reports/sample/summary.json) · [Entregável](../../projects/third-party-risk-assessment/reports/sample/treatment_actions.csv)

## Avaliação de Prontidão NIS2

**Problema:** Como uma entidade fictícia pode mapear obrigações selecionadas e identificar lacunas de evidências e preparo para notificações?

**Abordagem:** Mapeamento de verificações selecionadas da diretiva, classificação do suporte e simulação de prazos de incidentes e ações de tratamento.

**Resultado sintético:** 15 verificações: 2 sustentadas, 8 parciais, 3 lacunas e 2 desconhecidas; 13 ações abertas e 3 cenários de incidentes.

![15 verificações: 2 sustentadas, 8 parciais, 3 lacunas e 2 desconhecidas; 13 ações abertas e 3 cenários de incidentes.](visuals/nis2.svg)

**Limitação:** Aplicabilidade nacional não verificada; nenhuma notificação real enviada e sem alegação de conformidade jurídica.

[Documentação técnica](../../projects/nis2-compliance-assessment/README.pt-BR.md) · [Fonte dos dados](../../projects/nis2-compliance-assessment/reports/sample/summary.json) · [Entregável](../../projects/nis2-compliance-assessment/reports/sample/readiness_matrix.csv)

## Framework de Prontidão DORA

**Problema:** Como uma entidade financeira fictícia pode priorizar obrigações selecionadas de resiliência de TIC e dependências de fornecedores?

**Abordagem:** Avaliação de verificações selecionadas, contratos de TIC, riscos de concentração e cenários de resiliência planejados; manutenção de registro de tratamento.

**Resultado sintético:** 16 verificações: 1 sustentada, 9 parciais, 3 lacunas e 3 desconhecidas; 15 ações abertas e 4 testes de resiliência planejados.

![16 verificações: 1 sustentada, 9 parciais, 3 lacunas e 3 desconhecidas; 15 ações abertas e 4 testes de resiliência planejados.](visuals/dora.svg)

**Limitação:** Nenhum teste de resiliência executado na amostra; registro oficial não validado e sem alegação de conformidade jurídica.

[Documentação técnica](../../projects/dora-compliance-framework/README.pt-BR.md) · [Fonte dos dados](../../projects/dora-compliance-framework/reports/sample/summary.json) · [Entregável](../../projects/dora-compliance-framework/reports/sample/remediation.csv)

## AD Identity & Access Governance Toolkit

**Problema:** Como a governança de segurança pode consolidar múltiplas fontes de auditoria de diretório em relatórios executivos rastreáveis?

**Abordagem:** Uso de módulos PowerShell e evidências sintéticas para conciliar cobertura de fontes, classificar riscos, propor tratamento e produzir relatórios executivos e manifestos.

**Resultado sintético:** 21 fontes, 1.158 observações (493 aprovadas, 302 falhas, 295 desconhecidas e 68 não aplicáveis) e 597 propostas de tratamento.

![21 fontes, 1.158 observações (493 aprovadas, 302 falhas, 295 desconhecidas e 68 não aplicáveis) e 597 propostas de tratamento.](visuals/ad-toolkit.svg)

**Limitação:** Observações não são pessoas ou incidentes únicos. Sem acesso a AD real; os testes Pester nativos foram verificados no workflow da edição pública.

[Documentação técnica](../../ad-identity-governance/README.pt-BR.md) · [Fonte dos dados](../../ad-identity-governance/evidence/orchestrator/summary.json) · [Entregável](../../ad-identity-governance/evidence/executive-report/demo/executive.pt-BR.html)

## Reproduzir as visualizações

Com Python e Matplotlib instalados, execute na raiz:

```sh
python docs/case-studies/build_visuals.py
python docs/case-studies/check_visuals.py
```

O manifesto registra contagens, seletores JSON, fontes e SHA-256. Para painéis HTML, baixe o arquivo e abra localmente no navegador.
