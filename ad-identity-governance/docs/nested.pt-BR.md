# Auditoria de grupos aninhados v0.3.0 — Fase 11.2.2
[English](nested.md)

## Escopo
A política reutiliza os prefixos e SIDs aprovados do módulo de contas privilegiadas. O grafo segue associações das contas (incluindo grupo primário no adaptador de laboratório) e vínculos filho-pai dos grupos. Apenas grupos de segurança são percorridos; grupos de distribuição e nós não observados não comprovam privilégios. A Microsoft documenta consultas de associação e enumeração recursiva; este módulo preserva vínculos explícitos para demonstrar a cadeia. Referências: [Get-ADGroupMember](https://learn.microsoft.com/en-us/powershell/module/activedirectory/get-adgroupmember) e [Get-ADGroup](https://learn.microsoft.com/en-us/powershell/module/activedirectory/get-adgroup).

## Reproduzir a demonstração
Na pasta ad-identity-governance, com PowerShell 7.4+:
```powershell
pwsh -NoProfile -File ./Get-ADNestedGroupAudit.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r = Invoke-Pester -Path ./tests -PassThru -Output Detailed
if ($r.FailedCount -or $r.TotalCount -eq 0) { throw 'Falha nos testes' }
```
A pasta de saída deve ser nova. Amostra: 18 grupos e 15 contas. Saídas HTML inglês/português, CSV, JSON e JSONL de conclusão. Qualquer evidência real futura deve ficar em armazenamento local protegido, fora do Git.

## Avaliação
Para cada raiz diretamente atribuída, busca em largura mantém um caminho simples mínimo por raiz e destino mapeado; verificação de ciclos separada distingue ciclo real de convergência em diamante. Destino é aninhado quando o caminho contém pelo menos dois grupos. Um caminho indireto pode coexistir com atribuição direta. O relatório inclui nomes e SIDs e até oito caminhos priorizados por conta, não todas as rotas alternativas. Incompatibilidade é registrada quando o destino observado diverge da camada nominal da conta ou um grupo intermediário mapeado tem camada diferente. Rotas alternativas com intermediários distintos não são enumeradas exaustivamente; não inferir ausência de toda incompatibilidade entre grupos. Acesso exclusivamente direto pertence à 11.2.1.

| Regra | Status | Tratamento |
|---|---|---|
| INDIRECT_TIER_MISMATCH | Falha; crítica se destino ADM0, senão alta | Validar responsável e cadeia; somente mudança aprovada |
| MEMBERSHIP_CYCLE | Falha média | Revisar estrutura circular |
| INCOMPLETE_PATH | Desconhecido | Revisar escopo, evidências e limites |
| OBSERVED_TIER_MATCH | Aprovado no escopo da amostra completa | Avaliar outros mecanismos separadamente |
| NO_NESTED_TARGET | Não aplicável na amostra completa | Revisar direitos diretos |

Violações observadas prevalecem sobre evidências inconclusivas. Limites padrão: 16 grupos por caminho e 20.000 passos por conta, configuráveis dentro de intervalos limitados. Limite atingido ou evidência fora do escopo impede aprovação. Um achado priorizado por conta não conta todas as violações distintas; contas sem caminhos não certificam estruturas de grupos vazios. Não calcula acesso efetivo, expansão de tokens, SIDHistory, delegações, trusts, administração local, ACLs, direitos de logon ou PAW.

## Adaptador de laboratório, não validado em Windows
Autorização separada obrigatória antes de executar o adaptador opcional somente leitura. Usar política privada aprovada (AuthorizedLab), DC FQDN no domínio, OU explícita, Windows RSAT, identidade de leitura com menor privilégio e AuthorizeLabRead. Verifica domínio retornado, inventaria grupos e usuários da subárvore OU e consulta adicionalmente somente SIDs explícitos mapeados. Traduz associações diretas e primaryGroupID dentro do inventário capturado, sem consulta recursiva entre domínios. Vínculos fora do escopo ou não legíveis não comprovam completude; todas as contas e grupos coletados em laboratório permanecem marcados incompletos. Erro de leitura interrompe execução. Limites de 5.000 grupos e 20.000 contas. O parâmetro confirma intenção do operador, não comprova autorização organizacional. Sem produção, credenciais, escrita no AD ou tarefas recorrentes.

Coleta simulada validada; Windows/RSAT e diretório reais não testados. HTML verificado estruturalmente, sem revisão visual no navegador. Testes de regressão da fundação e contas privilegiadas executados. Homologado pelo proprietário em 29/12/2026.
