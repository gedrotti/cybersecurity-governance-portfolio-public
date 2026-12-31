# Fase 11.6.8 — Orquestrador de auditoria fictícia

Uma entrada executa 21 scripts de origem de um catálogo estático, exclusivamente com políticas e snapshots fictícios do repositório, seguidos de risco, mapeamento, proposta de tratamento, relatório executivo, dashboard, comparação histórica opcional e arquivo de evidências. Sem parâmetros de servidor, autorização de laboratório, credenciais, scripts alternativos ou coleta de produção. Execução sequencial. O módulo de compartilhamentos utiliza sua fixture NTFS aprovada mesmo se o NTFS não for selecionado como fonte separada. Falhas interrompem a execução e bloqueiam as etapas posteriores. Não reutiliza saídas anteriores implicitamente; comparação exige baseline explícita e data anterior. Toda análise usa as novas evidências geradas e seus marcadores de conclusão.

## Reprodução (PowerShell 7.5+)
```powershell
./Invoke-ADGovernanceAudit.ps1 -OutputDirectory ./auditoria-completa -AuditDate 2026-12-31
./Invoke-ADGovernanceAudit.ps1 -OutputDirectory ./auditoria-parcial -AuditDate 2026-12-31 -Module dc-health
$baseline = @((Get-Content ./config/risk-score.json -Raw | ConvertFrom-Json -AsHashtable).expectedModules.Values)
./Invoke-ADGovernanceAudit.ps1 -OutputDirectory ./auditoria-com-baseline -AuditDate 2026-12-31 -BaselineEvidencePath $baseline -BaselineDate 2026-12-30
Invoke-Pester ./tests/Orchestrator.Tests.ps1
Invoke-Pester ./tests
```

O último exemplo CLI compara evidências regeneradas com as demonstrações fictícias do repositório, não coleta histórica genuína. Datas declaradas pelo operador. Completo sem baseline: 27 etapas concluídas e comparação ignorada. Completo com baseline: 28 etapas concluídas. Apenas DC sem baseline: sete concluídas e 21 ignoradas. Falha de fonte não é execução parcial bem-sucedida; escopo parcial explicitamente selecionado é suportado.

Somente diretório de saída novo. sources/<módulo>/ contém saídas individuais; derived/<etapa>/ contém os relatórios anteriores, incluindo ZIP/recibo; run.json registra estados, horários, escopo, hashes de entradas, totais e inventário (tamanho e SHA-256 de todos os arquivos dos módulos). audit.jsonl é o marcador final de sucesso e contém o hash de run.json. Exija ambos, reconcilie hashes e verifique o ZIP antes de consumir. Falhas registram run.json quando possível, sem marcador de sucesso. Interrupções ou falhas de sistema de arquivos podem deixar saída incompleta. Hashes não são assinaturas ou âncoras de confiança independentes. Use repositório e sistema de arquivos local confiáveis. Relatórios preservam identidades fictícias originais; sem anonimização, índice de conformidade, remediação, AD real, rede ou interface gráfica.

Evidências em evidence/orchestrator/. Homologação pendente; Fase 11.7 de homologação integrada depende de autorização explícita separada. Não mesclar ou publicar.
