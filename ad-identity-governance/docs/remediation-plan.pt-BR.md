# Proposta de tratamento de riscos

[English](remediation-plan.md)

**Validação:** execução isolada e correção visual, com 28/28 testes específicos e 1.888/1.888 em regressão. Apenas evidências fictícias.

## Objetivo

Reutilizar o mapeamento validado da módulo de mapeamento de controles a partir das evidências fictícias originais e dos marcadores de conclusão, sem confiar em um resumo editável. Gerar uma proposta por achado Fail, uma investigação por Unknown e uma coleta por módulo esperado ausente. Achados Pass e NotApplicable não geram tarefas. Três associações temáticas não viram três tarefas. Não inferir conformidade nem cobertura real.

| Estado da fonte | Fila | Crítica | Alta | Média | Baixa |
|---|---|---:|---:|---:|---:|
| Fail | Tratar | 1 | 7 | 30 | 90 |
| Unknown | Investigar | 1 | 3 | 7 | 14 |
| Fonte ausente | Coletar | 7 dias sem criticidade | | | |

Os prazos são **dias corridos propostos** a partir da data-base, não SLAs organizacionais aprovados, requisitos normativos ou garantias de correção. Ausências não têm criticidade, prioridade, controles, hash de fonte ou ID de achado. O papel sugerido (IAM Governance, PAM, Directory Services, responsável de negócio/dados etc.) não é uma atribuição real; assignedOwner permanece nulo. O identificador determinístico usa SHA-256 de tipo, módulo e ID de achado separados por NUL; mudança de fila muda o ID. O snapshot não substitui gestão de chamados ou histórico. Ordenação por prazo, observações conhecidas antes de ausências no empate, prioridade original decrescente, módulo, ID de achado e tarefa.

Toda proposta exige aprovação humana. Recomendações incluem confirmar impacto e necessidade de negócio, aprovar a mudança separadamente, testar em laboratório, verificar acessos e impactos, anexar evidências e aprovar encerramento ou documentar exceção. Unknown exige coleta, e não mudança baseada em incerteza. Não gera comandos de mudança, acessa AD, registra chamados, aplica correções ou configura automações.

## Reprodução fictícia

PowerShell 7.5+; executar na pasta ad-identity-governance. O diretório de saída deve ser novo, com pai local existente. Dispensados RSAT e rede.

```powershell
pwsh -NoProfile -File ./Get-ADRemediationPlan.ps1 -PlanDate 2026-12-31 -OutputDirectory ./remediation-output
```

Subconjunto explícito:

```powershell
./Get-ADRemediationPlan.ps1 -PlanDate 2026-12-31 -EvidencePath ./evidence/dc-health/demo/evidence.json -OutputDirectory ./remediation-dc-only
```

A data-base padrão é a data UTC. Somente Fixture e corp.example.com são aceitos pelo leitor anterior. Rótulos fictícios não provam anonimização; não fornecer dados reais. O módulo relê evidências originais, marcadores, hashes, escopo e catálogo anterior.

## Saídas previstas

remediation.json (rastreabilidade, hashes, versão do catálogo); remediation.csv (proteção contra prefixos de fórmulas); remediation.en.html e remediation.pt-BR.html (texto codificado, links locais, filas); audit.jsonl (marcador final). Diretório novo e criação exclusiva dos arquivos evitam sobrescrita; falhas podem deixar saídas parciais, então exigir o marcador. Relatórios devem permanecer privados. Nenhuma execução, atribuição real ou conclusão de conformidade.

## Evidências e pendências

10 testes de referência Python passaram; 43 comparações SHA-256 (42 fontes/marcadores e catálogo) conferem com a evidência validada. Saída esperada: 597 propostas (302 de tratamento, 295 investigações), a partir de 1.158 observações. Subconjunto DC: 32 tratamentos, 47 investigações e 20 coletas; 99 propostas. São números do modelo independente, não execução PowerShell.

Para reproduzir a validação, executar parser PowerShell, suíte específica e regressão, rodar CLI completa e parcial em ambiente isolado, comparar arquivos JSON/CSV e conferir visualmente HTML. Comandos estão na [versão inglesa](remediation-plan.md#validation-and-gate). Ver [CI de referência](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53039201275), [resumo](../evidence/remediation-plan/reference-summary.json) e [status](../evidence/remediation-plan/validation.txt). A validação do módulo foi concluída posteriormente (28/28 e 1.888/1.888). O registro de validação parcial abaixo é histórico.
