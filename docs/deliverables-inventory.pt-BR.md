[English](deliverables-inventory.md) | **Português (Brasil)**

# Inventário e validação dos entregáveis

Inventário do snapshot sintético reproduzível. Todos os casos utilizam dados fictícios; não representam resultados de empregadores, eficácia operacional, certificação ou conformidade jurídica. O [manifesto legível por máquina](deliverables-manifest.json) registra caminhos, tamanhos e hashes Git da edição pública (exceto o próprio manifesto), além das contagens históricas de validação.

## Sete estudos de caso de governança

| Projeto | Documentação | Resultado de amostra | Testes Python reexecutados |
| --- | --- | --- | ---: |
| Framework de Governança IAM | [Documentação](../projects/iam-governance-framework/README.pt-BR.md) | [Amostra](../projects/iam-governance-framework/reports/validation.json) | 8/8 |
| Automação de revisão de acessos | [Documentação](../projects/access-review-automation/README.pt-BR.md) | [Amostra](../projects/access-review-automation/reports/sample/summary.json) | 16/16 |
| Avaliação de lacunas ISO 27001 | [Documentação](../projects/iso27001-gap-assessment/README.pt-BR.md) | [Amostra](../projects/iso27001-gap-assessment/reports/sample/summary.json) | 14/14 |
| Painel de riscos de cibersegurança | [Documentação](../projects/cybersecurity-risk-dashboard/README.pt-BR.md) | [Amostra](../projects/cybersecurity-risk-dashboard/reports/sample/dashboard.pt-BR.html) | 16/16 |
| Avaliação de riscos de terceiros | [Documentação](../projects/third-party-risk-assessment/README.pt-BR.md) | [Amostra](../projects/third-party-risk-assessment/reports/sample/summary.json) | 19/19 |
| Avaliação de prontidão NIS2 | [Documentação](../projects/nis2-compliance-assessment/README.pt-BR.md) | [Amostra](../projects/nis2-compliance-assessment/reports/sample/summary.json) | 21/21 |
| Framework de prontidão DORA | [Documentação](../projects/dora-compliance-framework/README.pt-BR.md) | [Amostra](../projects/dora-compliance-framework/reports/sample/summary.json) | 24/24 |

118/118 testes unitários aprovados em Python 3.12.16. Os sete CLIs documentados concluíram; 24 comparações de bytes com saídas versionadas coincidiram (incluindo fila gerada por dois comandos), e o JSON IAM coincidiu semanticamente. O modelo de decisões de revisão de acessos é gerado sob demanda; não está versionado como amostra.

## Evidências selecionadas

Sete temas do AD mantêm exemplos HTML bilíngues e CSV: privilégios, revisão de acessos, segregação de funções, NTFS, saúde de controladores de domínio, contas de serviço e GPO. Todos os 21 pares de evidência JSON e marcador JSONL, resumos derivados e dados necessários à reprodução permanecem intactos. Os demais relatórios podem ser regenerados localmente pelos comandos de cada módulo. Consulte o [CI de referência](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53039201275) e, se necessário, o [arquivo histórico](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/tree/cba3aea391ff003919e0d486507c92e2dbef79bb/ad-identity-governance/evidence).

## AD Identity & Access Governance Toolkit

[Documentação do toolkit](../ad-identity-governance/README.pt-BR.md) | [Relatório base](../ad-identity-governance/evidence/demo/report.pt-BR.html) | [Evidência de execução sintética](../ad-identity-governance/evidence/orchestrator/validation.txt)

O snapshot contém 30 scripts de entrada PowerShell, 30 módulos, 30 suítes Pester e 21 fontes de auditoria. Os relatórios a seguir existem no repositório; os números representam observações sintéticas, não pessoas ou incidentes únicos.

| Fonte | Observações | Entregáveis versionados |
| --- | ---: | --- |
| access-review | 30 | [JSON](../ad-identity-governance/evidence/access-review/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/access-review/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/access-review/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/access-review/demo/report.pt-BR.html) |
| adminsdholder-audit | 17 | [JSON](../ad-identity-governance/evidence/adminsdholder/demo/evidence.json) |
| computer-compliance | 128 | [JSON](../ad-identity-governance/evidence/computer-compliance/demo/evidence.json) |
| cross-department | 26 | [JSON](../ad-identity-governance/evidence/cross-department/demo/evidence.json) |
| dc-health | 164 | [JSON](../ad-identity-governance/evidence/dc-health/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/dc-health/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/dc-health/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/dc-health/demo/report.pt-BR.html) |
| delegation-audit | 25 | [JSON](../ad-identity-governance/evidence/delegation/demo/evidence.json) |
| disabled-account-access | 26 | [JSON](../ad-identity-governance/evidence/disabled-access/demo/evidence.json) |
| empty-groups | 30 | [JSON](../ad-identity-governance/evidence/empty-groups/demo/evidence.json) |
| gpo-audit | 138 | [JSON](../ad-identity-governance/evidence/gpo-audit/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/gpo-audit/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/gpo-audit/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/gpo-audit/demo/report.pt-BR.html) |
| group-ownership | 28 | [JSON](../ad-identity-governance/evidence/group-ownership/demo/evidence.json) |
| inactive-accounts | 22 | [JSON](../ad-identity-governance/evidence/inactive/demo/evidence.json) |
| identity-lifecycle | 36 | [JSON](../ad-identity-governance/evidence/lifecycle/demo/evidence.json) |
| nested-group-audit | 15 | [JSON](../ad-identity-governance/evidence/nested/demo/evidence.json) |
| ntfs-audit | 58 | [JSON](../ad-identity-governance/evidence/ntfs/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/ntfs/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/ntfs/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/ntfs/demo/report.pt-BR.html) |
| orphan-accounts | 28 | [JSON](../ad-identity-governance/evidence/orphan/demo/evidence.json) |
| ou-compliance | 41 | [JSON](../ad-identity-governance/evidence/ou-compliance/demo/evidence.json) |
| password-compliance | 176 | [JSON](../ad-identity-governance/evidence/password-compliance/demo/evidence.json) |
| privileged-account-audit | 12 | [JSON](../ad-identity-governance/evidence/privilege/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/privilege/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/privilege/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/privilege/demo/report.pt-BR.html) |
| service-account | 32 | [JSON](../ad-identity-governance/evidence/service-accounts/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/service-accounts/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/service-accounts/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/service-accounts/demo/report.pt-BR.html) |
| share-permissions | 95 | [JSON](../ad-identity-governance/evidence/share-permissions/demo/evidence.json) |
| sod | 31 | [JSON](../ad-identity-governance/evidence/sod/demo/evidence.json) · [CSV](../ad-identity-governance/evidence/sod/demo/findings.csv) · [HTML EN](../ad-identity-governance/evidence/sod/demo/report.en.html) · [HTML PT-BR](../ad-identity-governance/evidence/sod/demo/report.pt-BR.html) |
| Total | 1.158 | 493 Pass, 302 Fail, 295 Unknown, 68 NotApplicable |

| Capacidade derivada | Script | Amostra ou evidência versionada |
| --- | --- | --- |
| Pontuação de riscos | [Get-ADRiskScore.ps1](../ad-identity-governance/Get-ADRiskScore.ps1) | [Exemplo ou evidência](../ad-identity-governance/evidence/risk-score/summary.json) |
| Mapeamento de controles | [Get-ADComplianceMapping.ps1](../ad-identity-governance/Get-ADComplianceMapping.ps1) | [Exemplo ou evidência](../ad-identity-governance/evidence/compliance-mapping/summary.json) |
| Propostas de tratamento | [Get-ADRemediationPlan.ps1](../ad-identity-governance/Get-ADRemediationPlan.ps1) | [Exemplo ou evidência](../ad-identity-governance/evidence/remediation-plan/reference-summary.json) |
| Relatório executivo | [Get-ADExecutiveReport.ps1](../ad-identity-governance/Get-ADExecutiveReport.ps1) | [Exemplo ou evidência](../ad-identity-governance/evidence/executive-report/demo/executive.en.html) |
| Painel de governança | [Get-ADGovernanceDashboard.ps1](../ad-identity-governance/Get-ADGovernanceDashboard.ps1) | [Exemplo ou evidência](../ad-identity-governance/evidence/governance-dashboard/demo/dashboard.en.html) |
| Comparação de snapshots | [Compare-ADAuditSnapshots.ps1](../ad-identity-governance/Compare-ADAuditSnapshots.ps1) | [Exemplo ou evidência](../ad-identity-governance/evidence/snapshot-comparison/summary.json) |
| Arquivo de evidências | [Export-ADAuditEvidence.ps1](../ad-identity-governance/Export-ADAuditEvidence.ps1) | [Exemplo ou evidência](../ad-identity-governance/evidence/evidence-export/full-manifest.json) |
| Orquestração de auditoria sintética | [Invoke-ADGovernanceAudit.ps1](../ad-identity-governance/Invoke-ADGovernanceAudit.ps1) | [Exemplo ou evidência](../ad-identity-governance/evidence/orchestrator/summary.json) |

Os 21 pares de evidência/marcador, fingerprints e agregados foram reconciliados independentemente. Os manifestos dos arquivos completo e parcial coincidiram com 43 e 3 arquivos de origem. O verificador Python independente de tratamento aprovou 10/10 testes; não equivale à execução PowerShell. O registro do orquestrador documenta 1.988/1.988 testes Pester em 30 suítes, mas o PowerShell/Pester não estava disponível para uma nova execução nativa. Registros anteriores são evidências de execução sintética, não novos resultados. A saída completa da orquestração e o ZIP não estão versionados; o resumo e manifesto estão. Aprovação humana, validação AD real e operação em produção não estão comprovadas.

## Artefatos de apresentação

- [Prévia bilíngue do site](../website/index.html) e [instruções](../website/README.pt-BR.md).
- [Apresentação](../presentation/README.pt-BR.md) e [índice de evidências](../career/README.pt-BR.md).
- [Painel de riscos EN](../projects/cybersecurity-risk-dashboard/reports/sample/dashboard.html) e [PT-BR](../projects/cybersecurity-risk-dashboard/reports/sample/dashboard.pt-BR.html).

## Verificação histórica em 31/12/2026

| Controle | Resultado |
| --- | --- |
| Snapshot principal | 562/562 arquivos com SHA Git e tamanho coincidentes antes e depois da execução |
| Índice de evidências | 7/7 SHA-256 das evidências coincidentes |
| Formatos | 94 JSON, 52 CSV, 53 HTML sem erros de leitura (estrutura, não visual) |
| Links Markdown relativos | 431 verificados, zero ausentes |
| Links GitHub do site e índice | 37 verificados, zero ausentes; 35 hashes dos arquivos fixados coincidem com a fonte atual |
| JavaScript offline | Site 13/13; filtros do painel EN e PT-BR aprovados |
| Validação visual em navegador (snapshot histórico) | Não reexecutada naquele momento; binário Chromium indisponível |

Consulte a [validação da edição pública](public-release/README.pt-BR.md) para a execução posterior bem-sucedida de Chromium e Pester nativos.

As verificações históricas preservaram os artefatos. Esta edição pública remove prefixos internos dos logs e atualiza a navegação; os originais são preservados separadamente. Saídas geradas apenas em tempo de execução não são apresentadas como entregáveis versionados.
