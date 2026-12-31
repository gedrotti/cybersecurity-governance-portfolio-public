# Toolkit de governança de identidades e acessos do Active Directory (AD-IGT)
[English](README.md)

## Visão geral do toolkit

Demonstração PowerShell de governança de identidades e acessos, exclusivamente com dados sintéticos. O orquestrador reúne 21 fontes de auditoria, 1.158 observações e 597 propostas de tratamento, conforme o resumo versionado. Observações não são usuários ou incidentes únicos. Não há acesso a AD real nem afirmação de prontidão para produção.

[Relatório executivo](evidence/executive-report/demo/executive.pt-BR.html) · [Painel de governança](evidence/governance-dashboard/demo/dashboard.pt-BR.html) · [Resumo da orquestração](evidence/orchestrator/summary.json) · [Estudo de caso e gráfico](../docs/case-studies/README.pt-BR.md) · [Orquestrador e instruções](docs/orchestrator.pt-BR.md)

Os módulos abaixo integram o toolkit atual. Consulte a [validação da edição pública](../docs/public-release/README.pt-BR.md) para os testes Pester nativos; a eficácia operacional de AD real não foi validada.

## Fundação (v0.1.0)
Módulo base para auditorias reproduzíveis com dados fictícios. Este componente não coleta AD, executa remediações ou varreduras.

### Executar localmente
Requer PowerShell 7.4+ e Pester 5.7.1 para testes. RSAT não é necessário para esta demonstração. Execute nesta pasta:
```powershell
pwsh -NoProfile -File ./Invoke-FoundationDemo.ps1 -OutputDirectory ./demo-output
Import-Module Pester -RequiredVersion 5.7.1
$r = Invoke-Pester -Path ./tests/Foundation.Tests.ps1 -PassThru -Output Detailed
if ($r.FailedCount -or $r.TotalCount -eq 0) { throw 'Falha nos testes' }
```
A pasta de saída deve ser nova e ter diretório pai existente. Saídas: HTML independente em dois idiomas, CSV, JSON e log JSONL de conclusão. Falha de escrita pode deixar saída parcial; não considere concluída sem o log de conclusão. Sem remediação automática.

### Escopo e contrato
O CLI aceita apenas modo Fixture e corp.example.com. IDs DEMO-numérico e objetos LAB-*; cada achado possui evidência e recomendação bilíngues, status (Pass, Fail, Unknown, NotApplicable), criticidade e módulo. Não inserir dados reais no conteúdo fictício; os identificadores não comprovam anonimização. Cobertura = decididos / aplicáveis; aprovação entre decididos = aprovados / decididos. Denominador zero retorna N/A. Não são índices de conformidade. Pesos de criticidade são validados, mas reservados ao futuro motor de riscos; idioma é reservado para preferências futuras (ambos relatórios são gerados). CSV mitiga prefixos comuns de fórmulas e o HTML codifica texto; JSON preserva evidências originais.

### Validação
[Evidências](evidence/validation.txt), [CI de referência](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53039201275), [exemplo inglês](evidence/demo/report.en.html) e [exemplo português](evidence/demo/report.pt-BR.html). 31 aprovados, zero falhas em Debian 13, PowerShell 7.6.11 e Pester 5.7.1. Sem validação Windows/AD ou garantia de prontidão produtiva.

### Roadmap
[Catálogo de módulos](ROADMAP.md). O modelo de camadas do AD DS e o modelo empresarial moderno da Microsoft subsidiam a política de contas privilegiadas; ADM0/ADM1/ADM2 são convenções locais, não nomes obrigatórios universais.
- [Modelo de camadas AD DS Microsoft](https://learn.microsoft.com/windows-server/identity/ad-ds/tier-model)
- [Modelo empresarial de acesso Microsoft](https://learn.microsoft.com/en-us/security/privileged-access-workstations/privileged-access-access-model)

## Exemplos selecionados

* [Contas privilegiadas](evidence/privilege/demo/report.pt-BR.html) · [CSV](evidence/privilege/demo/findings.csv)
* [Revisões de acesso](evidence/access-review/demo/report.pt-BR.html) · [CSV](evidence/access-review/demo/findings.csv)
* [Segregação de funções](evidence/sod/demo/report.pt-BR.html) · [CSV](evidence/sod/demo/findings.csv)
* [Permissões NTFS](evidence/ntfs/demo/report.pt-BR.html) · [CSV](evidence/ntfs/demo/findings.csv)
* [Saúde de controladores de domínio](evidence/dc-health/demo/report.pt-BR.html) · [CSV](evidence/dc-health/demo/findings.csv)
* [Contas de serviço](evidence/service-accounts/demo/report.pt-BR.html) · [CSV](evidence/service-accounts/demo/findings.csv)
* [Políticas de grupo](evidence/gpo-audit/demo/report.pt-BR.html) · [CSV](evidence/gpo-audit/demo/findings.csv)

Todos os demais relatórios são regeneráveis a partir dos comandos da documentação de cada módulo. [Inventário de evidências](../docs/deliverables-inventory.pt-BR.md).

## Catálogo de módulos

* [Auditoria de contas privilegiadas](docs/privilege.pt-BR.md)
* [Auditoria de grupos aninhados](docs/nested.pt-BR.md)
* [Auditoria AdminSDHolder](docs/adminsdholder.pt-BR.md)
* [Auditoria de delegações AD](docs/delegation.pt-BR.md)
* [Auditoria de contas inativas](docs/inactive.pt-BR.md)
* [Auditoria de contas órfãs](docs/orphan.pt-BR.md)
* [Auditoria de acesso residual de contas desabilitadas](docs/disabled-access.pt-BR.md)
* [Auditoria de contas de serviço](docs/service-accounts.pt-BR.md)
* [Auditoria do ciclo de vida de identidades](docs/lifecycle.pt-BR.md)
* [Revisão e recertificação de acessos](docs/access-review.pt-BR.md)
* [Auditoria de associações entre departamentos](docs/cross-department.pt-BR.md)
* [Auditoria de segregação de funções](docs/sod.pt-BR.md)
* [Auditoria de grupos vazios](docs/empty-groups.pt-BR.md)
* [Auditoria de responsáveis por grupos](docs/group-ownership.pt-BR.md)
* [Auditoria de classificação em OUs](docs/ou-compliance.pt-BR.md)
* [Auditoria de permissões NTFS](docs/ntfs.pt-BR.md)
* [Auditoria de permissões SMB](docs/share-permissions.pt-BR.md)
* [Auditoria de políticas de senha AD](docs/password-compliance.pt-BR.md)
* [Auditoria de governança de GPOs](docs/gpo-audit.pt-BR.md)
* [Auditoria de conformidade de computadores AD](docs/computer-compliance.pt-BR.md)
* [Diagnóstico de controladores de domínio](docs/dc-health.pt-BR.md)
* [Pontuação e priorização de riscos AD](docs/risk-score.pt-BR.md)
* [Mapeamento de evidências e controles](docs/compliance-mapping.pt-BR.md)
* [Proposta de tratamento](docs/remediation-plan.pt-BR.md)
* [Relatório executivo](docs/executive-report.pt-BR.md)
* [Painel de governança bilíngue](docs/governance-dashboard.pt-BR.md)
* [Comparação histórica de auditorias](docs/snapshot-comparison.pt-BR.md)
* [Exportação e verificação de evidências](docs/evidence-export.pt-BR.md)
* [Orquestrador de auditoria fictícia](docs/orchestrator.pt-BR.md)
