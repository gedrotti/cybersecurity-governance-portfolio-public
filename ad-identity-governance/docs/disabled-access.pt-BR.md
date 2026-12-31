# Fase 11.3.3 | Auditoria de acesso residual de contas desabilitadas

Objetivo: identificar associações e concessões residuais em usuários AD desabilitados, sem comprovar autenticação ou acesso efetivo. Versão 0.8.0.

## Regras de decisão

* Avaliar grupos de segurança diretos, grupo primário (SID do domínio + primaryGroupID) e grupos superiores por busca em largura. Um caminho observado mais curto por SID; ciclos deduplicados, grupos de distribuição ignorados. Grupos baseline também têm seus ancestrais avaliados.
* Classificar por SID conforme política: Baseline, Média, Alta ou Crítica; grupo de segurança sem classificação recebe Média. Retenção aprovada exige conta e grupo específicos, responsável, justificativa e validade UTC (expira à meia-noite); não abrange ancestrais nem ACLs.
* Concessões Allow diretas ao SID do usuário, normalizadas e fictícias, recebem risco do catálogo de recursos. Deny é contabilizado, sem cancelar Allow neste inventário de governança. Não calcula permissão efetiva. Maior risco residual define criticidade.
* Amostra: evidência positiva = Fail mesmo se incompleta; ausência de achado com evidência incompleta = Unknown; apenas baseline em escopo completo = Pass; somente retenção aprovada = NotApplicable com revisão; conta habilitada = N/A; estado desconhecido = Unknown. Laboratório: toda conta desabilitada permanece Unknown, inclusive com indicadores positivos.
* Limites: 5.000 grupos, 20.000 usuários, profundidade 16 e 20.000 passos por conta por padrão. Exibe até 12 achados prioritários e 12 retenções com respectivos totais. Limite atingido ou lacuna não permitem Pass.

## Executar e consultar

Na pasta ad-identity-governance, PowerShell 7.4+:
```powershell
pwsh -NoProfile -File ./Get-ADDisabledAccountAccess.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0 -or $r.SkippedCount -or $r.InconclusiveCount){throw 'Test gate failed'}
```
26 contas, 14 grupos e 4 registros de concessão fictícios. [Validação](../evidence/disabled-access/validation.txt), [Pester](../evidence/disabled-access/pester.log), [parser](../evidence/disabled-access/parser.log), [HTML EN](../evidence/disabled-access/demo/report.en.html), [HTML PT](../evidence/disabled-access/demo/report.pt-BR.html). Também exporta CSV, JSON e JSONL.

## Laboratório e limitações

Exige autorização separada, Windows RSAT, identidade de leitura com privilégio mínimo, política privada AuthorizedLab, FQDN de um DC e DN explícito de OU. Enumera usuários e grupos no escopo e consulta SIDs exatos do catálogo no domínio autorizado. Não infere DNs não resolvidos; cobertura real sempre incompleta. Não coleta ACL real, tokens, tickets, sessões, SIDHistory, relações de confiança ou permissões efetivas. Não divulgar dados reais. Não revoga permissões; validar com responsável, dependências e aprovação antes de qualquer tratamento. Não há homologação de produção.

Microsoft: [memberOf](https://learn.microsoft.com/en-us/windows/win32/adschema/a-memberof), [primaryGroupID](https://learn.microsoft.com/en-us/windows/win32/adschema/a-primarygroupid), [Get-ADPrincipalGroupMembership](https://learn.microsoft.com/en-us/powershell/module/activedirectory/get-adprincipalgroupmembership).

11.3.2 e 11.3.3 homologadas (30/12/2026).
