# Auditoria de delegações AD v0.5.0 — Fase 11.2.4
[English](delegation.md)

## Objetivo e método
A Microsoft permite delegar administração granular por OUs e herança. Referências: [Delegação via OU](https://learn.microsoft.com/windows-server/identity/ad-ds/plan/delegating-administration-by-using-ou-objects), [ActiveDirectoryRights](https://learn.microsoft.com/dotnet/api/system.directoryservices.activedirectoryrights) e [MS-ADTS](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-adts/990fb975-ab31-4bc1-8b75-5da132cd4584). O módulo compara ACEs (entradas de controle de acesso) observadas com uma linha de base aprovada por mudança, para objetos explicitamente configurados. Não calcula acesso efetivo nem inventaria todas as delegações do domínio.

Política: DN, tier de risco local, SIDs de proprietários autorizados, proteção da herança esperada e tuplas exatas obrigatórias/permitidas (SID do titular, Allow/Deny, máscara numérica, GUID do objeto e do objeto herdado, flags de herança/propagação e indicação de ACE herdada). A linha de base não é um padrão Microsoft; SIDs e GUIDs são fictícios. Não aprovar automaticamente permissões observadas. ACE herdada difere de explícita; o relatório não identifica seu contêiner pai de origem.

| Regra | Significado |
|---|---|
| EXACT_POLICY_MATCH | Tupla exata conforme na amostra completa; não acesso efetivo |
| UNAPPROVED_CONTROL_ACE | Allow não aprovado de WriteDacl/WriteOwner; alta prioridade, crítica em Tier0 |
| UNAPPROVED_MUTATION_ACE | Allow não aprovado para escrita, escrita validada, direito estendido, criação/exclusão de filhos ou exclusão |
| UNAPPROVED_DENY_REVIEW / DUPLICATE_ACE_REVIEW / UNSUPPORTED_MASK | Desconhecido; revisar sem presumir cancelamento de Allows ou interpretar máscaras desconhecidas |
| NON_MUTATING_ALLOW | Não aplicável ao escopo de alteração; não significa leitura segura |
| OWNER_DRIFT / INHERITANCE_DRIFT / BASELINE_ACE_MISSING | Desvio; ausência de ACE da linha de base somente na amostra completa |
| NULL_DACL_REVIEW | Indicador de DACL nula, revisão crítica; não confundir com DACL vazia |
| TARGET_MISSING / TARGET_EVIDENCE_INCOMPLETE / MATCH_INCOMPLETE | Desconhecido, não conformidade comprovada |

Uma linha por ACE observada e uma por objeto configurado. Métricas contam avaliações, não ativos distintos ou vulnerabilidades únicas: desvios de ACE podem influenciar a linha do objeto. Pass indica correspondência no escopo; DACL presente e vazia pode corresponder à política vazia sem comprovar disponibilidade. Leitura fora da política não é avaliada como mutação. GUIDs não são resolvidos contra o esquema; existência de SIDs, grupos, trusts, ordem das ACEs, ACEs condicionais, simulação de herança, conjuntos de propriedades e direitos efetivos não são calculados. Somente recomendações de revisão humana, sem alterações de ACL, proprietário ou grupos.

## Reprodução
PowerShell 7.4+, diretório de saída novo com pai existente:
```powershell
pwsh -NoProfile -File ./Get-ADDelegationAudit.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0){throw 'Test gate failed'}
```
Nove objetos fictícios configurados, oito observados, 16 ACEs. HTML EN/PT, CSV, JSON e log JSONL. [Validação](../evidence/delegation/validation.txt), [Pester](../evidence/delegation/pester.log), [parser](../evidence/delegation/parser.log), [HTML inglês](../evidence/delegation/demo/report.en.html), [HTML português](../evidence/delegation/demo/report.pt-BR.html).

## Coletor opcional de laboratório
Exige autorização separada, Windows/RSAT, identidade de leitura, política privada AuthorizedLab, FQDN do DC, OU explícita e AuthorizeLabRead. Lê domínio e DNs exatos configurados dentro da OU; não faz varredura recursiva ou da raiz. DNs simples não escapados; até 1.000 objetos e 1.000 ACEs gerenciadas por objeto. Falhas de leitura são desconhecidas. Toda evidência de laboratório permanece incompleta: visibilidade e representação dos descritores não foram comprovadas. Desvios observados podem ser reportados, nenhum Pass de laboratório. Representações não suportadas podem ficar desconhecidas; DACL nula só é indicada quando flag de presença explícita e DACL bruta nula. Extração Windows RawSecurityDescriptor/GetAccessRules ainda não validada em Windows. Dados reais privados, nunca no portfólio. Sem garantia de prontidão operacional.

11.2.3 e 11.2.4 homologadas (30/12/2026).
