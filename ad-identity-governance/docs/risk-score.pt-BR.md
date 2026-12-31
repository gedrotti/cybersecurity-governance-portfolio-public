# Fase 11.6.1 | Priorização de riscos AD

[English](risk-score.md)

O módulo offline consolida as 21 fontes de auditoria AD-IGT homologadas individualmente e separa duas filas: desvios confirmados de controles e lacunas de evidência. Não coleta no AD, não altera permissões e não executa remediação.

## Reproduzir

PowerShell 7.5+; pasta de saída nova, com diretório pai existente. Não exige RSAT ou rede. Nesta pasta:

```powershell
pwsh -NoProfile -File ./Get-ADRiskScore.ps1 -OutputDirectory ./risk-output
```

O padrão lê os 21 evidence.json fictícios do repositório, em evidence/. A demonstração da fundação é excluída. Para um subconjunto explícito:

```powershell
./Get-ADRiskScore.ps1 -EvidencePath ./evidence/dc-health/demo/evidence.json -OutputDirectory ./risk-dc-only
```

O resultado indica 20 fontes ausentes, sem atribuir risco zero a elas. Se faltar um arquivo padrão, a execução falha. O parâmetro alternativo -EvidenceRoot mantém a estrutura de pastas do rascunho anterior; pares incompletos interrompem a execução. Esta fase não aceita AD real, AuthorizedLab ou evidências produtivas; a integração posterior exige aprovação. Identificação de fixture não prova anonimização: não inserir dados reais.

## Modelo e interpretação

A configuração config/risk-score.json utiliza os pesos da fundação: Crítica=4, Alta=3, Média=2 e Baixa=1. Pode-se ajustar os pesos inteiros estritamente decrescentes de 1 a 100. São escolhas ilustrativas específicas da organização, não norma ou modelo empírico de probabilidade.

- Prioridade confirmada = 100 × peso da criticidade / peso crítico, com duas casas decimais. Apenas Fail recebe pontuação confirmada. Unknown recebe prioridade de coleta em fila separada, na mesma escala, sem pontuação confirmada. Pass e NotApplicable não recebem prioridade individual.
- Apenas para achados fornecidos: aplicáveis = Pass + Fail + Unknown; decididos = Pass + Fail; cobertura = 100 × decididos / aplicáveis.
- Pontos confirmados = soma dos pesos de Fail. Índice inferior observado = 100 × pontos confirmados / (aplicáveis × peso crítico). Índice superior adiciona Unknown × peso crítico ao numerador, assumindo conservadoramente que cada indeterminado pode ser crítico. NotApplicable é excluído. Denominador zero retorna nulo/N/A. É uma faixa matemática sob premissas, não intervalo estatístico.
- Índice ponderado de referência do rascunho anterior, mantido para continuidade: pontos confirmados / soma dos pesos dos aplicáveis × 100; teto hipotético adiciona a soma dos pesos declarados dos Unknown. Na amostra, 40,67% a 72,23%. A faixa conservadora de 20,18% a 47,25% usa outro denominador fixo (peso crítico por avaliação) e outra premissa de incerteza; não comparar as duas metodologias como variação temporal.
- Cobertura de fontes = módulos distintos fornecidos / 21. Módulos ausentes têm estatísticas nulas, não zero. Todas as fontes presentes não comprovam cobertura completa do ambiente.
- Maior prioridade confirmada e contagem por criticidade permanecem visíveis independentemente da faixa, para não diluir riscos críticos em uma média. Empates são ordenados por módulo e ID.
- O índice por avaliação depende da quantidade e granularidade dos controles, achados sobrepostos, escolhas de política e datas distintas de coleta. Não representa probabilidade, CVSS, percentual de conformidade, quantidade de incidentes únicos, snapshot sincronizado ou risco residual. Não substitui avaliação humana de impacto e probabilidade. Não comparar escopos ou configurações materialmente diferentes. Correlação e plano de remediação não integram esta fase.

## Integridade e saídas

Aceita schemaVersion 1, modo Fixture, corp.example.com e um módulo conhecido por arquivo não vazio. Valida campos comuns, contagens, proporções do resumo, enumerações, chaves JSON duplicadas, codificação, política e limites de arquivos. Rejeita fontes ou módulos repetidos, ID duplicado dentro de módulo, módulos misturados e entrada inválida. IDs iguais em módulos distintos são permitidos. Metadados adicionais permanecem na evidência original; saída carrega os nove campos comuns e SHA-256 dos bytes efetivamente lidos. Cada arquivo exige audit.jsonl adjacente com marcador de conclusão fictícia válido e contagem reconciliada; o resumo por módulo inclui o SHA-256 do marcador. Arquivo vazio é rejeitado porque o envelope não identifica o módulo. Hash auxilia rastreabilidade, mas não certifica autenticidade, completude ou autorização. Não exporta deliberadamente caminhos de origem nem segredos. Caminhos explícitos devem apontar para arquivos locais confiáveis; não fornecer dados reais ou unidades de rede. Pontos de reanálise em entradas são rejeitados.

Saídas: risk.json (achados normalizados, filas, resumo de fontes e módulos), confirmed-risks.csv, evidence-gaps.csv, modules.csv, risk.en.html, risk.pt-BR.html e audit.jsonl. HTML autônomo, offline, com troca de idioma por link e seções expansíveis; proteção de fórmulas CSV e codificação HTML. JSON mantém texto original. Verifique o marcador de conclusão; falhas de escrita podem deixar saída parcial. Não sobrescreve resultados existentes.

## Validação e aceite

[Evidência de validação](../evidence/risk-score/validation.txt), [resumo](../evidence/risk-score/summary.json), [parser PowerShell](../evidence/risk-score/parser.log), [resultado Pester](../evidence/risk-score/pester.log). O exemplo integral pode ser reproduzido pelo comando acima; pacote bilíngue entregue separadamente. Sem AD real, Windows, publicação, merge ou tarefa recorrente. O rascunho anterior (commit 95cc234c3e421348f5f005de8b062219bc98eb4c) permanece no histórico; seus resultados de referência não são certificados como execução nativa. O presente commit substitui a implementação provisória e preserva a métrica anterior como referência. Fase 11.5.4 homologada pelo proprietário; Fase 11.6.1 aguarda aceite individual.
