# Fase 11.3.4 | Auditoria de contas de serviço

Versão 0.9.0. Revisão de governança de identidades de serviço no AD, sem descobrir serviços em execução, testar autenticação ou inspecionar credenciais.

## Regras de decisão

* Confirmar a identidade de serviço pelo cadastro independente vinculado ao GUID ou pelas classes nativas gMSA, sMSA e dMSA. Quantidade de SPNs e prefixos são indícios, não confirmação. Humano cadastrado sem indícios e não candidato em amostra completa são N/A, não prova de ausência de uso; classes não suportadas e desabilitadas saem do escopo (inconsistências exigem revisão).
* Revisar responsável, método de rotação declarado e evidência de privilégios. Responsável ausente ou desabilitado = Alta; desconhecido = Unknown. adminCount=1 exige revisão, não comprova privilégio atual.
* Contas de usuário convencionais: sinalizar senha sem expiração e idade superior ao limite local configurável de 90 dias (não exigência universal Microsoft). Data futura ou ausente = Unknown. Declaração de cofre não comprova rotação nem isenta achados.
* Contas gerenciadas não recebem regras de idade/expiração convencionais. Escopo de recuperação gMSA é evidência normalizada fictícia: aprovado, excessivo ou desconhecido. Não há avaliação de ACL real. dMSA permanece não validado. Recomendar avaliação de migração para gMSA somente se compatibilidade declarada; confirmar requisitos e dependências em laboratório. Microsoft documenta gerenciamento automático de senha em sMSA/gMSA e suporte a múltiplos servidores em gMSA.
* Amostra: conta de serviço confirmada e habilitada com desvio positivo = Fail, mesmo com lacunas; maior criticidade prevalece. Sem desvio e com lacuna = Unknown. Pass apenas no escopo sintético. N/A exclui desabilitadas e não candidatas. Em laboratório, nenhuma conta de serviço ativa confirmada recebe Pass; indicadores permanecem Unknown com criticidade por cobertura incompleta.

## Executar e consultar

Na pasta ad-identity-governance, PowerShell 7.5+ (interpretação estrita de data JSON com DateKind String):
```powershell
pwsh -NoProfile -File ./Get-ADServiceAccountAudit.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0 -or $r.SkippedCount -or $r.InconclusiveCount){throw 'Test gate failed'}
```
[Validação](../evidence/service-accounts/validation.txt), [Pester](../evidence/service-accounts/pester.log), [parser](../evidence/service-accounts/parser.log), [HTML EN](../evidence/service-accounts/demo/report.en.html), [HTML PT](../evidence/service-accounts/demo/report.pt-BR.html). Também exporta CSV, JSON e JSONL.

## Laboratório e limitações

Autorização separada, Windows RSAT, identidade de leitura com privilégio mínimo, política privada AuthorizedLab, FQDN de um DC e DN explícito de OU. Enumera usuários e contas gerenciadas delimitados (20.000 combinados; excedente rejeitado). Consulta exatamente os SIDs Domain Admins e Administrators do domínio verificado, possivelmente fora da OU. Observa memberOf direto e grupo primário Domain Admins apenas. Não conclui ausência de privilégio, não inspeciona grupos aninhados, SIDHistory, privilégios locais, serviços em execução, ACL real de recuperação gMSA, senhas ou cofre. Não solicita segredos nem altera AD. Cobertura não comprovada, dMSA depende de suporte RSAT/servidor. Não publicar dados reais. Validar com responsável e testar dependências antes de propor mudanças. Sem certificação de produção.
Referências: [Microsoft, contas gerenciadas](https://learn.microsoft.com/en-us/windows-server/security/group-managed-service-accounts/group-managed-service-accounts-overview), [Gerenciar gMSA](https://learn.microsoft.com/en-us/windows-server/security/group-managed-service-accounts/getting-started-with-group-managed-service-accounts).
11.3.3 e 11.3.4 homologadas (30/12/2026).
