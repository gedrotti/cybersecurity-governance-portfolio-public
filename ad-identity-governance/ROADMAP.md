# AD-IGT — Approval gates / Gates de aprovação

11.1 Foundation / Fundação: owner accepted on 2026-12-29.
11.2.1 Privileged account audit / Auditoria de contas privilegiadas: owner accepted on 2026-12-29; no live AD validation.
11.2.2 Nested group audit / Auditoria de grupos aninhados: owner accepted on 2026-12-29; no live AD validation.
11.2.3 AdminSDHolder audit / Auditoria AdminSDHolder: owner accepted on 2026-12-29; no live AD validation.
11.2.4 Delegation audit / Auditoria de delegações: owner accepted on 2026-12-30; no live AD validation.
11.3.1 Inactive account audit / Auditoria de contas inativas: owner accepted on 2026-12-30; no live AD validation.
11.3.2 Orphan account audit / Auditoria de contas órfãs: owner accepted on 2026-12-30; no live AD validation.
11.3.3 Disabled account residual access / Acesso residual de contas desabilitadas: owner accepted on 2026-12-30; no live AD validation.
11.3.4 Service account audit / Auditoria de contas de serviço: owner accepted on 2026-12-30; no live AD validation.
11.3.5 Identity lifecycle audit / Auditoria do ciclo de vida: owner accepted on 2026-12-30; no live AD validation.
11.3.6 Access review / Revisão de acessos: owner accepted on 2026-12-30; no live AD validation.
11.4.1 Cross-department access / Acesso entre departamentos: owner accepted on 2026-12-30; no live AD validation.
11.4.2 Segregation of duties / Segregação de funções: owner accepted on 2026-12-30; no live AD validation.
11.4.3 Empty groups / Grupos vazios: owner accepted on 2026-12-30; no live AD validation.
11.4.4 Group ownership / Responsáveis por grupos: owner accepted on 2026-12-30; no live AD validation.
11.4.5 OU placement / Classificação em OUs: owner accepted on 2026-12-30; no live AD validation.
11.4.6 NTFS permissions / Permissões NTFS: owner accepted on 2026-12-30; no live Windows/AD validation.
11.4.7 SMB shares / Compartilhamentos SMB: owner accepted on 2026-12-30; no live Windows/SMB/AD validation.
11.5.1 Password policies / Políticas de senha: owner accepted; synthetic and mocked validation only.
11.5.2 Group Policy governance / Governança de GPOs: owner accepted; synthetic and mocked validation only.
11.5.3 Computer compliance / Conformidade de computadores: owner accepted; synthetic and mocked validation only.
11.5.4 Domain controller health / Diagnóstico de DCs: owner accepted; fixtures and mocked read-only collector only. No live Windows/AD validation.
11.6.1 AD risk scoring / Priorização de riscos AD: owner accepted; synthetic evidence only.
11.6.2 Evidence and compliance mapping / Mapeamento de evidências e controles: owner accepted; synthetic evidence only.
11.6.3 Remediation proposal / Proposta de tratamento: owner accepted on 2026-12-31 after executable and visual validation. Synthetic evidence only.
11.6.4 Executive reporting / Relatório executivo: owner accepted on 2026-12-31.
11.6.5 Bilingual governance dashboard / Painel de governança bilíngue: owner accepted on 2026-12-31.
11.6.6 Audit snapshot comparison / Comparação histórica: owner accepted on 2026-12-31.
11.6.7 Evidence export / Exportação de evidências: owner accepted on 2026-12-31.
11.6.8 Audit orchestrator / Orquestrador de auditoria: implemented; owner acceptance pending.
The following table tracks the 29 proposed modules; the first twenty-eight are owner-accepted; the twenty-ninth awaits owner acceptance. Each requires an explicit separate authorization, executable tests and owner acceptance before progressing. Real AD tests require an authorized lab, read-only identity, explicit target scope and separate approval; no production access or recurring automation. No merge or publication without explicit approval.

| Stage / Etapa | Module / Módulo | Purpose / Finalidade |
|---|---|---|
|11.2|Get-ADPrivilegeAudit.ps1|Tier policy / Contas privilegiadas (owner accepted / homologado pelo proprietário)|
|11.2|Get-ADNestedGroupAudit.ps1|Indirect access / Acessos indiretos (owner accepted / homologado pelo proprietário)|
|11.2|Get-ADAdminSDHolderAudit.ps1|Protected objects / Objetos protegidos (owner accepted / homologado pelo proprietário)|
|11.2|Get-ADDelegationAudit.ps1|Delegations / Delegações (owner accepted / homologado pelo proprietário)|
|11.3|Get-ADInactiveAccounts.ps1|Inactivity / Inatividade (owner accepted / homologado pelo proprietário)|
|11.3|Get-ADOrphanAccounts.ps1|Ownership / Responsável (owner accepted / homologado pelo proprietário)|
|11.3|Get-ADDisabledAccountAccess.ps1|Residual access / Acesso residual (owner accepted / homologado pelo proprietário)|
|11.3|Get-ADServiceAccountAudit.ps1|Service identities / Contas de serviço (owner accepted / homologado pelo proprietário)|
|11.3|Get-ADIdentityLifecycleAudit.ps1|Joiner-mover-leaver / Ciclo de vida (owner accepted / homologado pelo proprietário)|
|11.3|Get-ADAccessReview.ps1|Review proposals / Propostas de revisão (owner accepted / homologado pelo proprietário)|
|11.4|Get-ADCrossDepartmentAccess.ps1|Policy deviations / Desvios de política (owner accepted / homologado pelo proprietário)|
|11.4|Get-ADSoDViolations.ps1|Duty conflicts / Conflitos de funções (owner accepted / homologado pelo proprietário)|
|11.4|Get-ADEmptyGroups.ps1|Empty groups / Grupos vazios (owner accepted / homologado pelo proprietário)|
|11.4|Get-ADGroupOwnership.ps1|Group ownership / Responsáveis por grupos (owner accepted / homologado pelo proprietário)|
|11.4|Get-ADOUCompliance.ps1|OU placement / Classificação em OUs (owner accepted / homologado pelo proprietário)|
|11.4|Get-ADNTFSAudit.ps1|Authorized ACL evidence / Evidências ACL autorizadas (owner accepted / homologado pelo proprietário)|
|11.4|Get-ADSharePermissions.ps1|Share permissions / Compartilhamentos (owner accepted / homologado pelo proprietário)|
|11.5|Get-ADPasswordCompliance.ps1|Password policy / Política de senhas (owner accepted / homologado pelo proprietário)|
|11.5|Get-ADGPOAudit.ps1|GPO baseline / Linha de base GPO (owner accepted / homologado pelo proprietário)|
|11.5|Get-ADComputerCompliance.ps1|Computer inventory / Inventário (owner accepted / homologado pelo proprietário)|
|11.5|Get-ADDomainControllerHealthAudit.ps1|DC health, IP, DNS, replication and HTML / Saúde de DCs, IP, DNS, replicação e HTML (owner accepted / homologado pelo proprietário)|
|11.6|Get-ADRiskScore.ps1|Risk prioritization / Priorização (owner accepted / homologado pelo proprietário)|
|11.6|Get-ADComplianceMapping.ps1|Control mapping / Mapeamento de controles (owner accepted / homologado pelo proprietário)|
|11.6|Get-ADRemediationPlan.ps1|Treatment proposals / Propostas de tratamento (owner accepted / homologado pelo proprietário)|
|11.6|Get-ADExecutiveReport.ps1|Executive reporting / Relatório executivo (owner accepted / homologado pelo proprietário)|
|11.6|Get-ADGovernanceDashboard.ps1|Bilingual HTML dashboard / Painel bilíngue (owner accepted / homologado pelo proprietário)|
|11.6|Compare-ADAuditSnapshots.ps1|Change tracking / Histórico (owner accepted / homologado pelo proprietário)|
|11.6|Export-ADAuditEvidence.ps1|Evidence export / Exportação (owner accepted / homologado pelo proprietário)|
|11.6|Invoke-ADGovernanceAudit.ps1|Orchestrator / Orquestração (owner acceptance pending / homologação pendente)|

11.7 Integrated acceptance / Homologação integrada: planned.

Gates: approved scope and sources, synthetic happy and negative paths, explicit Unknown results for unavailable evidence, actual executed test results, least privilege, bilingual docs, privacy checks, verified commit and owner acceptance. No operational certification is implied.

## 11.8 Desktop launcher / Interface gráfica (planned only)

Owner requested a bilingual, friendly Windows launcher after integrated acceptance. Proposed Python/PySide6; no implementation authorized.

1. 11.8.1 Architecture and interface / Arquitetura e interface.
2. 11.8.2 Script catalogue and individual prerequisites / Catálogo e requisitos individuais.
3. 11.8.3 Safe PowerShell integration and explicit lab opt-in / Integração segura e autorização explícita.
4. 11.8.4 Execution progress, history and evidence viewer / Progresso, histórico e evidências.
5. 11.8.5 Windows package / Empacotamento Windows.
6. 11.8.6 Individual and integrated GUI acceptance / Homologação individual e integrada.

Each subphase requires separate authorization; no real AD access, automatic remediation or recurring tasks.
