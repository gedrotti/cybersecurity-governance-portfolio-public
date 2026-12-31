# Fase 11.5.2 | Auditoria de governança de GPOs
O `Get-ADGPOAudit.ps1` compara metadados observados com linha de base aprovada por GUID. Auditoria somente leitura; não calcula política efetiva nem conformidade do endpoint.

## Executar cenário fictício
PowerShell 7.5+, na pasta ad-identity-governance:
```powershell
pwsh -NoProfile -File ./Get-ADGPOAudit.ps1 -OutputDirectory ./gpo-output
```
A saída deve ser nova. Política e snapshot padrão são fictícios; a data fixa de referência é 30/12/2026. Gera findings.csv, evidence.json, report.en.html, report.pt-BR.html e audit.jsonl, com identificadores, observado, referência, severidade, situação e tratamento. Cobertura é a proporção de decisões Pass/Fail entre linhas aplicáveis, não índice corporativo de conformidade.

## Controles
* Catálogo: GPOs aprovadas, ausentes ou fora da referência.
* Atividade: sem vínculo ativo, desabilitadas ou parcialmente desabilitadas, exceções de preparação. Ausência global exige cobertura atestada de domínio, sites e todos os vínculos.
* Conteúdo e revisão: contagem independente, registro de revisão, revisão vencida, ausente ou anterior à alteração. Data de alteração não equivale a revisão.
* Vínculos diretos: obrigatórios ausentes, desabilitados, inesperados, ordem, enforced e bloqueio de herança. Ordem ambígua fica indeterminada. Não calcula herança efetiva nem RSoP.
* Delegação: SIDs de edição e aplicação aprovados, edição ampla, aplicação inesperada, permissões customizadas ou não resolvidas indeterminadas. Resumo de permissões não determina ACL bruta, negações, membros de grupos ou acesso efetivo.
* WMI: presença e autorização, sem interpretar ou executar filtros.
* Linha de base de registro: somente DWORD EnableFirewall dos perfis Domain, Private e Public. Ausência exige evidência positiva. Não confirma estado efetivo de firewall.

## Limites de laboratório
O coletor opcional requer autorização separada, servidor de laboratório explicitamente correspondente, Windows RSAT GroupPolicy/ActiveDirectory e política AuthorizedLab com domínio e OUs LAB explícitas. Usa Get-ADDomain, Get-GPO, Get-GPInheritance, Get-GPPermission e Get-GPRegistryValue; detalhes apenas de GUIDs aprovados e três valores permitidos. Não estabelece cobertura de sites, conteúdo completo, revisão independente, ACL bruta nem cobertura global. Por precaução, **todas** as decisões de conformidade em laboratório permanecem Unknown até validar a coleta; mantém metadados observados. Nenhum AD ou endpoint real acessado. Sem XML bruto, scripts de GPO, segredos, alterações, correções automáticas ou automação recorrente. Validar separadamente em laboratório Windows autorizado.

Referências Microsoft: [Get-GPO](https://learn.microsoft.com/powershell/module/grouppolicy/get-gpo), [Get-GPInheritance](https://learn.microsoft.com/powershell/module/grouppolicy/get-gpinheritance), [Get-GPPermission](https://learn.microsoft.com/powershell/module/grouppolicy/get-gppermission), [Get-GPRegistryValue](https://learn.microsoft.com/powershell/module/grouppolicy/get-gpregistryvalue).
