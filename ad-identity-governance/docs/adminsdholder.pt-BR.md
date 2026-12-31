# Auditoria AdminSDHolder v0.4.0 — Fase 11.2.3
[English](adminsdholder.md)

## Objetivo
AdminSDHolder e SDProp protegem um conjunto definido de contas e grupos. A Microsoft descreve herança desabilitada nos objetos protegidos, SDProp periódico no emulador PDC e adminCount=1 residual após remoção dos grupos protegidos; o atributo isolado não comprova privilégio atual. Ao contrário da análise do token de acesso, a proteção pode decorrer de associação transitiva por grupos de distribuição. Fontes: [Contas e grupos protegidos](https://learn.microsoft.com/pt-br/windows-server/identity/ad-ds/plan/security-best-practices/appendix-c--protected-accounts-and-groups-in-active-directory), [Redução da superfície de ataque do AD](https://learn.microsoft.com/pt-br/windows-server/identity/ad-ds/plan/security-best-practices/reducing-the-active-directory-attack-surface).

## Reproduzir
PowerShell 7.4+ na pasta ad-identity-governance:
```powershell
pwsh -NoProfile -File ./Get-ADAdminSDHolderAudit.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0){throw 'Falha nos testes'}
```
Pasta de saída nova, pai existente. Oito grupos, 16 objetos fictícios (usuários, grupo e computador) e o modelo. HTML EN/PT-BR, CSV, JSON e JSONL de conclusão. Catálogo e hashes repetidos da amostra são fictícios, não linhas de base padrão da Microsoft. Nunca registrar descritores reais no Git.

## Regras
Política indica SIDs de grupos e contas protegidas, impressão digital DACL aprovada e proprietários aprovados do modelo. O catálogo deve ser validado independentemente para domínio, versão e configuração de proteção exatos, incluindo exclusões aplicáveis, papéis de domínio/floresta e objetos especiais. Grafo limitado percorre grupos de segurança e distribuição; falta de catálogo, vínculos não vistos e evidências incompletas impedem negar associação protegida. Um achado priorizado por objeto e modelo, podendo combinar divergências observadas.

| Regra | Interpretação |
|---|---|
| TEMPLATE_HASH_DRIFT / TEMPLATE_OWNER_DRIFT / TEMPLATE_INHERITS | Desvio do modelo para revisão de alta prioridade |
| PROTECTED_FLAG_NOT_1 / PROTECTED_INHERITS / PROTECTED_DACL_DRIFT | Desvio de objeto protegido; verificar tempo de SDProp/replicação e mudanças aprovadas |
| POSSIBLE_RESIDUAL_PROTECTION / POSSIBLE_RESIDUAL_ADMINCOUNT | Indício residual, somente quando associação completa fictícia exclui raízes protegidas |
| BLOCKED_INHERITANCE_REVIEW | Desconhecido; bloqueio independente pode ser intencional |
| EVIDENCE_INCOMPLETE / TEMPLATE_UNVERIFIED | Desconhecido, não conforme nem aprovado |
| PROTECTED_BASELINE_MATCH | Correspondência restrita a indicadores fictícios completos, não prova segurança |
| NO_PROTECTED_INDICATOR | Não aplicável na amostra completa; não prova ausência de privilégios |

Impressão DACL: SHA-256 da seção de acesso SDDL exata, não comparação semântica de ACL, acesso efetivo ou evidência de comprometimento. Diferenças exigem revisão; catálogo de proprietários e hash devem vir de evidência independente e controlada (não aprovar automaticamente o modelo observado). Descritor/proprietário/atributo não legível é desconhecido; adminCount ausente mas legível na amostra completa difere de não legível. Sem remediação automática, limpeza de adminCount, habilitação de herança ou disparo de SDProp.

## Adaptador opcional de laboratório autorizado
Implementado; Windows/RSAT real pendente. Exige autorização específica, Windows RSAT, política privada AuthorizedLab, FQDN explícito do DC, OU, AuthorizeLabRead e identidade de menor privilégio de leitura. Verifica domínio retornado, lê modelo AdminSDHolder exato, inventaria usuários/grupos/computadores da subárvore OU e consulta adicionalmente apenas SIDs de grupos protegidos configurados. Considera grupo primário e associações segurança/distribuição no escopo capturado. Associação fora do escopo, visibilidade, exclusões e replicação não são comprovadas; todos os dados do laboratório permanecem incompletos. adminCount preenchido pode ser observado; atributo ausente no laboratório é desconhecido. Nenhum aprovado em laboratório real. Limites: 5.000 grupos, 20.000 objetos e 20.000 passos no grafo por objeto por padrão. Sem percurso entre domínios. Extração de descritor indisponível resulta em desconhecido. Sem credenciais ou escrita. Relatórios reais privados e locais.

Testes sintéticos e coleta mockada em Debian; sem conexão real, sem validação Windows do descritor ou revisão visual do HTML. Homologado pelo proprietário em 29/12/2026.
