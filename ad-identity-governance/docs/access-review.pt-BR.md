# Fase 11.3.6 | Revisão e recertificação de acessos

Versão 0.11.0. Revisão de associações diretas a grupos de segurança AD delimitados, com cadastro independente de identidades e revisores e arquivo separado de decisões fictícias. O modelo conceitual usa orientação Microsoft Entra, sem APIs Entra nem decisões automáticas.

## Modelo e controles

* Campanha com identificador, abertura/prazo UTC e validade da captura configurável (48h na amostra). Item = GUID da conta + SID de grupo do catálogo. Associações diretas, sem acesso efetivo, grupo primário ou aninhado. Grupos fora do catálogo não entram na campanha. Decisão sem item observado = Unknown para conciliação. Ordena por criticidade do catálogo; máximo 50.000 itens (excedente rejeitado), 100 grupos, 20.000 usuários e 50 revisores por grupo.
* Uma decisão final por item; duplicatas/conflitos rejeitados. Justificativa e referência de evidência obrigatórias. Keep, Revoke e Unsure contêm ID, GUID revisor, campanha, captura e data. Confere IDs exatos, data após captura e abertura (inclusive), até prazo e horário atual. Captura futura/desatualizada, vínculo ou data inválida = Unknown. Não verifica assinatura nem existência do ticket.
* Revisor designado precisa ser humano ativo no cadastro. Bloqueia autoaprovação pelo mesmo GUID ou pela mesma pessoa em outra conta; revisor inativo, não humano, não autorizado ou observado sem habilitação. Se não capturado, estado da conta do revisor não é verificado: usa cadastro declarado. Identidade do titular desconhecida impede validar decisão. Ausência de responsável, silêncio ou prazo vencido exigem revisão/escalonamento, nunca autorizam manutenção ou remoção automática.
* Amostra: Keep válido com evidência completa e atual e titular ativo/habilitado = Pass/RetainProposed; Revoke válido = Fail/ProposeRevocation (resultado da revisão que exige tratamento, não prova de acesso mantido após decisão). Titular desabilitado/desligado prevalece sobre Keep. Autoaprovação/revisor inelegível ou revisão vencida = Fail somente com evidência completa. Unsure, lacuna, captura antiga e decisão sem item = Unknown; escopo completo vazio = N/A. Criticidade vem do grupo, inclusive quando Pass, para priorização. Laboratório não recebe Pass/Fail devido cobertura não comprovada.
* HTML bilíngue e CSV/JSON com campanha, captura, GUID, SID, decisão submetida, ID, revisor, data UTC, justificativa, referência e proposta. Proposta não é aprovação nem execução. Confirmar associação atual e dependências antes de mudança autorizada. Sem envio de e-mails ou automação recorrente.

## Executar e consultar

Na pasta ad-identity-governance, PowerShell 7.5+ (datas JSON estritas):
```powershell
pwsh -NoProfile -File ./Get-ADAccessReview.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0 -or $r.SkippedCount -or $r.InconclusiveCount){throw 'Test gate failed'}
```
[Validação](../evidence/access-review/validation.txt), [Pester](../evidence/access-review/pester.log), [parser](../evidence/access-review/parser.log), [HTML EN](../evidence/access-review/demo/report.en.html), [HTML PT](../evidence/access-review/demo/report.pt-BR.html). CSV, JSON e JSONL disponíveis.

## Laboratório e limitações

Autorização separada, Windows RSAT, identidade de leitura com privilégio mínimo, política privada AuthorizedLab e arquivo explícito privado de decisões (pode estar vazio), FQDN de DC e DN de OU simples. Consulta um DC e usuários delimitados; resolve SIDs exatos de grupos de segurança no domínio verificado, possivelmente fora da OU. Compara DNs de memberOf direto, sem expansão, SIDHistory, grupo primário, NTFS, ACL, apps ou sessões. Cada coleta real gera novo ID: laboratório demonstra inventário e propostas, não processamento persistente de decisões anteriores. Ciclo operacional de decisões, autenticação/assinatura, validação de responsáveis/tickets e evidência imutável ainda não implementados. Não publicar dados reais. Sem alterações AD ou certificação de produção.

Microsoft: [Revisão de acesso](https://learn.microsoft.com/en-us/entra/id-governance/perform-access-review), [recomendações](https://learn.microsoft.com/en-us/entra/id-governance/review-recommendations-access-reviews).
11.3.5 homologada; 11.3.6 aguarda aceite.
