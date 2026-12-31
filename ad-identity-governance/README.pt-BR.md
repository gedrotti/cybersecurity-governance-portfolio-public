# Toolkit de governança de identidades e acessos do Active Directory (AD-IGT)
[English](README.md)

## Visão geral do toolkit

Demonstração PowerShell de governança de identidades e acessos, exclusivamente com dados sintéticos. O orquestrador reúne 21 fontes de auditoria, 1.158 observações e 597 propostas de tratamento, conforme o resumo versionado. Observações não são usuários ou incidentes únicos. Não há acesso a AD real nem afirmação de prontidão para produção.

[Relatório executivo](evidence/executive-report/demo/executive.pt-BR.html) · [Painel de governança](evidence/governance-dashboard/demo/dashboard.pt-BR.html) · [Resumo da orquestração](evidence/orchestrator/summary.json) · [Estudo de caso e gráfico](../docs/case-studies/README.pt-BR.md) · [Orquestrador e instruções](docs/orchestrator.pt-BR.md)

As seções seguintes documentam a evolução dos módulos e respectivos registros históricos; a fundação é apenas uma parte do toolkit atual. A execução nativa Pester registrada é histórica, não reexecutada nesta revisão; não há validação operacional de AD real.

## Fase 11.1 — Fundação (v0.1.0)
Módulo base para auditorias reproduzíveis com dados fictícios. Nesta versão não existe coletor de AD, remediação, varredura de servidores ou tarefa recorrente. Cada módulo futuro exige autorização prévia e aceite individual após testes.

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
[Evidências](evidence/validation.txt), [execução Pester](evidence/pester.log), [parser PowerShell](evidence/parser.log), [exemplo inglês](evidence/demo/report.en.html) e [exemplo português](evidence/demo/report.pt-BR.html). 31 aprovados, zero falhas em Debian 13, PowerShell 7.6.11 e Pester 5.7.1. Sem validação Windows/AD ou garantia de prontidão produtiva. Fase 11.1 homologada pelo proprietário em 29/12/2026.

### Roadmap
[Backlog e critérios](ROADMAP.md). O modelo de camadas do AD DS e o modelo empresarial moderno da Microsoft subsidiam a futura política de contas privilegiadas; ADM0/ADM1/ADM2 são convenções locais, não nomes obrigatórios universais.
- [Modelo de camadas AD DS Microsoft](https://learn.microsoft.com/windows-server/identity/ad-ds/tier-model)
- [Modelo empresarial de acesso Microsoft](https://learn.microsoft.com/en-us/security/privileged-access-workstations/privileged-access-access-model)

## Fase 11.2.1
[Auditoria de contas privilegiadas](docs/privilege.pt-BR.md) — fundação homologada pelo proprietário; módulo homologado pelo proprietário.

## Fase 11.2.2
[Auditoria de grupos aninhados](docs/nested.pt-BR.md) — homologado pelo proprietário.

## Fase 11.2.3
[Auditoria AdminSDHolder](docs/adminsdholder.pt-BR.md) — homologado pelo proprietário.

## Fase 11.2.4
[Auditoria de delegações AD](docs/delegation.pt-BR.md) — homologado pelo proprietário.

## Fase 11.3.1
[Auditoria de contas inativas](docs/inactive.pt-BR.md) — homologado pelo proprietário.

## Fase 11.3.2
[Auditoria de contas órfãs](docs/orphan.pt-BR.md) — homologado pelo proprietário.

## Fase 11.3.3
[Auditoria de acesso residual de contas desabilitadas](docs/disabled-access.pt-BR.md) — homologado pelo proprietário.

## Fase 11.3.4
[Auditoria de contas de serviço](docs/service-accounts.pt-BR.md) — homologado pelo proprietário.

## Fase 11.3.5
[Auditoria do ciclo de vida de identidades](docs/lifecycle.pt-BR.md) — homologado pelo proprietário.

## Fase 11.3.6
[Revisão e recertificação de acessos](docs/access-review.pt-BR.md) — homologado pelo proprietário.

## Fase 11.4.1
[Auditoria de associações entre departamentos](docs/cross-department.pt-BR.md) — homologado pelo proprietário.

## Fase 11.4.2
[Auditoria de segregação de funções](docs/sod.pt-BR.md) — homologado pelo proprietário.

## Fase 11.4.3
[Auditoria de grupos vazios](docs/empty-groups.pt-BR.md) — homologado pelo proprietário.

## Fase 11.4.4
[Auditoria de responsáveis por grupos](docs/group-ownership.pt-BR.md) — homologado pelo proprietário.

## Fase 11.4.5
[Auditoria de classificação em OUs](docs/ou-compliance.pt-BR.md) — homologado pelo proprietário.

## Fase 11.4.6
[Auditoria de permissões NTFS](docs/ntfs.pt-BR.md) — homologado pelo proprietário.

## Fase 11.4.7
[Auditoria de permissões SMB](docs/share-permissions.pt-BR.md) — homologado pelo proprietário.

## Fase 11.5.1
[Auditoria de políticas de senha AD](docs/password-compliance.pt-BR.md) — homologado pelo proprietário.

## Fase 11.5.2
[Auditoria de governança de GPOs](docs/gpo-audit.pt-BR.md) — homologado pelo proprietário.

## Fase 11.5.3
[Auditoria de conformidade de computadores AD](docs/computer-compliance.pt-BR.md) — homologado pelo proprietário.

## Fase 11.5.4
[Diagnóstico de controladores de domínio](docs/dc-health.pt-BR.md) — homologado pelo proprietário.

## Fase 11.6.1
[Pontuação e priorização de riscos AD](docs/risk-score.pt-BR.md) — homologado pelo proprietário.

## Fase 11.6.2
[Mapeamento de evidências e controles](docs/compliance-mapping.pt-BR.md) — homologado pelo proprietário.

## Fase 11.6.3
[Proposta de tratamento](docs/remediation-plan.pt-BR.md) — homologado pelo proprietário em 31/12/2026 após validação executável e visual (1.888/1.888 testes de regressão; apenas dados fictícios).

## Fase 11.6.4
[Relatório executivo](docs/executive-report.pt-BR.md) — homologado pelo proprietário em 31/12/2026 (1.907/1.907 testes de regressão; apenas dados fictícios).

## Fase 11.6.5
[Painel de governança bilíngue](docs/governance-dashboard.pt-BR.md) — homologado pelo proprietário em 31/12/2026 (1.926/1.926 testes de regressão).

## Fase 11.6.6
[Comparação histórica de auditorias](docs/snapshot-comparison.pt-BR.md) — homologado pelo proprietário em 31/12/2026 (1.946/1.946 testes de regressão).

## Fase 11.6.7
[Exportação e verificação de evidências](docs/evidence-export.pt-BR.md) — homologada pelo proprietário em 31/12/2026 (1.968/1.968 testes de regressão).

## Fase 11.6.8
[Orquestrador de auditoria fictícia](docs/orchestrator.pt-BR.md) — implementado; homologação pendente.
