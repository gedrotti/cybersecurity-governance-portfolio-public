# Auditoria de contas privilegiadas v0.2.0 — Fase 11.2.1
[English](privilege.md)

## Objetivo e política
O modelo AD DS separa controle de identidade (Tier 0), administração de servidores e workloads (Tier 1) e administração de dispositivos/usuários (Tier 2). O modelo empresarial moderno da Microsoft amplia esses conceitos para planos de controle, gestão, dados/workloads e acesso de usuários/aplicações. ADM0/ADM1/ADM2 são convenções configuráveis locais, não prefixos obrigatórios pela Microsoft. A política associa SIDs aprovados de grupos de segurança às camadas; nomes isolados não comprovam privilégios. Utilize identidades administrativas distintas, estações privilegiadas apropriadas à camada e menor privilégio; estes controles operacionais não foram testados neste módulo.

Fontes: [Modelo AD DS Microsoft](https://learn.microsoft.com/windows-server/identity/ad-ds/tier-model); [modelo empresarial de acesso](https://learn.microsoft.com/en-us/security/compass/privileged-access-access-model).

## Execução offline validada
Na pasta ad-identity-governance, use PowerShell 7.4+:
```powershell
pwsh -NoProfile -File ./Get-ADPrivilegeAudit.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r = Invoke-Pester -Path ./tests -PassThru -Output Detailed
if ($r.FailedCount -or $r.TotalCount -eq 0) { throw 'Falha nos testes' }
```
A configuração de exemplo utiliza exclusivamente SIDs e contas fictícios. A saída deve ser uma pasta nova com diretório pai existente. HTML EN/PT-BR, CSV, JSON e JSONL de conclusão. Nunca registrar evidências de contas reais no Git; usar diretório protegido fora do repositório.

| Regra | Status | Tratamento |
|---|---|---|
| TIER_MISMATCH | Falha; crítica se ADM0 incompatível, senão alta | Revisar autorização e gestão de mudanças |
| DISABLED_PRIVILEGE | Falha; crítica para ADM0, senão alta | Revisar acesso residual |
| NAMED_WITHOUT_GROUP | Falha média; amostra completa somente | Revisar função; não conceder automaticamente |
| DIRECT_TIER_MATCH | Aprovado; amostra completa somente | Avaliar controles operacionais separadamente |
| EVIDENCE_INCOMPLETE | Desconhecido | Coletar e validar evidências |
| NO_MAPPED_PRIVILEGE | Não aplicável; conta comum em amostra completa | Não comprova ausência de acesso efetivo |

Um achado priorizado por conta, não a totalidade de violações independentes. Incompatibilidade observada tem prioridade sobre condição desabilitada; violação observada permanece mesmo com outras evidências incompletas. Evidências incluem objeto, camadas esperada/observada, SIDs observados, estado da conta, completude e tratamento. Cobertura refere-se aos achados avaliados, não à completude de todo o diretório.

## Adaptador de laboratório (implementado, sem validação Windows)
Autorização separada é obrigatória antes de qualquer execução no AD. O caminho padrão utiliza apenas dados fictícios. O operador deverá preparar cópia privada da política com modo AuthorizedLab, domínio do laboratório, SIDs aprovados e prefixos; usar Windows com RSAT e conta dedicada de menor privilégio de leitura. Informar FQDN explícito do DC no domínio, OU SearchBase e AuthorizeLabRead. Nenhuma credencial é aceita ou armazenada. O adaptador verifica o domínio retornado, consulta grupos de segurança configurados e enumera usuários somente na subárvore OU; avalia memberOf direto e primaryGroupID. Os comandos são somente leitura. O parâmetro é confirmação do operador, não comprovação de autorização externa. Não apontar para produção nem usar credenciais privilegiadas. Evidência coletada permanece incompleta pois visibilidade de atributos, replicação, grupos aninhados, SIDHistory, ACLs, administração local, logons e delegações não são comprovados. Falha de leitura interrompe a coleta; não implica relatório completo. OU vazia não comprova conformidade.

Os testes simulados cobrem bloqueios de domínio/escopo, associação direta e grupo primário e categoria inválida. Nenhuma execução RSAT/Windows, conexão de rede ao AD, alteração de privilégio, validação de PAW ou execução recorrente ocorreu. Grupos aninhados serão objeto de autorização separada.
