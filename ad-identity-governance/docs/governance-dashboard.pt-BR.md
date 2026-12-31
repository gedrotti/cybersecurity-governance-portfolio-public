# Fase 11.6.5 — Painel de governança do AD
O painel reutiliza o modelo executivo homologado, valida a consistência dos totais e gera HTML independente em EN/PT-BR sem JavaScript, recursos remotos ou acesso ao AD. É uma visualização de um único snapshot, não uma certificação de conformidade, análise de tendências ou execução de remediações.

## Leitura do painel
Oito indicadores apresentam o total de observações, desvios, indeterminados, críticos confirmados, propostas, cobertura de fontes (presentes/esperadas), cobertura decisória (Pass+Fail sobre Pass+Fail+Unknown) e aprovação entre decididos (Pass sobre Pass+Fail). Observações não aplicáveis ficam fora dos denominadores decisórios; razões indefinidas são N/A. Propostas não são ações concluídas. As larguras das barras comparam contagens ao maior valor de cada gráfico, ou zero quando o máximo é zero. As contagens exatas são exibidas. Associações de frameworks são candidatas temáticas, não notas de conformidade.

Os controles de seleção nativos filtram a tabela de módulos por todas as fontes, presentes ou ausentes. Não alteram os indicadores e gráficos consolidados. Tabelas permitem rolagem horizontal e vertical; não precisam de servidor ou scripts no navegador.

## Reprodução no diretório do módulo
```powershell
./Get-ADGovernanceDashboard.ps1 -PlanDate 2026-12-31 -OutputDirectory ./dashboard-completo
./Get-ADGovernanceDashboard.ps1 -PlanDate 2026-12-31 -EvidencePath ./evidence/dc-health/demo/evidence.json -OutputDirectory ./dashboard-parcial
Invoke-Pester ./tests/GovernanceDashboard.Tests.ps1
Invoke-Pester ./tests
```
Requer PowerShell 7.5+ e Pester 5.7.1 para testes. Saídas: dashboard.json, modules.csv, dashboard.en.html, dashboard.pt-BR.html e audit.jsonl. Não sobrescreve diretórios existentes. Exija marcador de sucesso antes de consumir as saídas. As evidências incluem cenários fictícios completo e somente DC, reconciliação dos totais, testes offline de leiaute e filtros e regressão em `evidence/governance-dashboard/`.

Homologado pelo proprietário em 31/12/2026, com autorização da Fase 11.6.6. Não mesclar ou publicar sem aprovação explícita separada.
