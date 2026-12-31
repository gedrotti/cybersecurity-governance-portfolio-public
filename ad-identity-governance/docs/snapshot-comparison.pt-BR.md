# Fase 11.6.6 — Comparação histórica de auditorias
Compara dois conjuntos explicitamente fornecidos de evidências fictícias originais e seus marcadores de conclusão, usando o leitor de risco homologado. Sem AD real, rede, execução de remediações ou decisão de conformidade. Datas declaradas pelo operador devem ser crescentes e não comprovam datas de coleta.

A correspondência exige módulo, ID e objeto exatamente iguais. Colisão de ID com diferença de caixa ou objeto é conflito de identidade, excluído das variações comparáveis. IDs podem ser posicionais e verificações podem mudar de significado sem alterar identificadores; não há prova de continuidade de identidade ou remediação. A saída usa referências SHA-256 (não anonimização contra dicionário), sem objeto ou detalhe bruto. Fonte ausente e observação ausente são classes distintas não comparáveis; nenhuma ausência indica resolução ou novo desvio confirmado.

Nos pares exatos, Pass→Fail é novo desvio; Fail→Pass é desvio convertido em aprovação observada, não remediação comprovada; Unknown→Fail é confirmação de lacuna; NotApplicable→Fail é novo desvio aplicável. Fail→Unknown e Fail→NotApplicable não comprovam resolução. Desvio persistente, outras mudanças de estado, criticidade e ausência de mudança são explícitos; o indicador severityChanged é independente da classe. Mesmo estado e criticidade não comprovam detalhes ou controles idênticos. A variação de desvios e críticos considera somente pares comparáveis, sendo nula quando inexistentes. Totais observados integrais são separados e não devem ser comparados como tendência com escopos diferentes.

## Reprodução a partir do diretório do módulo
O gerador Python é opcional, sem dependências, e cria uma evidência fictícia DC alterada e marcador em diretório novo.
```powershell
python ./fixtures/snapshot-comparison/make_fixture.py ./synthetic-current
./Compare-ADAuditSnapshots.ps1 -BaselineEvidencePath ./evidence/dc-health/demo/evidence.json -CurrentEvidencePath ./synthetic-current/evidence.json -BaselineDate 2026-12-30 -CurrentDate 2026-12-31 -OutputDirectory ./comparison
Invoke-Pester ./tests/SnapshotComparison.Tests.ps1
Invoke-Pester ./tests
```
PowerShell 7.5+, Pester 5.7.1 para testes. Saídas: comparison.json, changes.csv, comparison.en.html, comparison.pt-BR.html e audit.jsonl. Consumir somente com marcador de sucesso; não sobrescreve diretório existente. Hashes de fonte e marcador por módulo. Evidências executáveis em evidence/snapshot-comparison/. Homologado pelo proprietário em 31/12/2026, com autorização da Fase 11.6.7. Não mesclar ou publicar sem aprovação separada.
