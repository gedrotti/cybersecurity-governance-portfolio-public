# Fase 11.6.4 | Relatório executivo

[English](executive-report.md)

## Escopo e apoio à decisão

Consolidar, em uma visão agregada e pontual para a gestão, os módulos homologados de priorização (11.6.1), mapeamento contextual (11.6.2) e tratamento proposto (11.6.3). O CLI relê evidências fictícias originais e respectivos marcadores de conclusão pelos módulos homologados. Compara hashes de fontes e marcadores, estatísticas dos módulos e revisão/hash do catálogo entre avaliações; recusa fontes inconsistentes. Não aceita exportações anteriores editáveis. Sem conexão ao diretório, remediação, chamado, aprovação efetiva, conclusão de tendência, índice de conformidade ou transmissão externa.

* **Cobertura de fontes:** módulos esperados disponíveis / 21. Estatísticas de fontes ausentes permanecem nulas, nunca zero.
* **Cobertura de decisão:** (Pass + Fail) / (Pass + Fail + Unknown). Exclui NotApplicable.
* **Aprovação entre decididas:** Pass / (Pass + Fail). Nenhuma dessas medidas é índice de conformidade. Denominador zero resulta em N/A.
* **Criticidade:** desvios confirmados e lacunas de evidência em contagens separadas.
* **Plano proposto:** quantidades agrupadas por fila e prazo sugerido em dias corridos. Ausência de fonte não recebe criticidade. Prazos e atribuições exigem aprovação humana. Sem aceite de risco ou conclusão automática.
* **Referências temáticas:** ISO/IEC 27001:2022 Anexo A, NIST CSF 2.0 e CIS Controls v8.1, conforme catálogo homologado. Associações são contextuais e não multiplicam observações. Controles com fontes ausentes podem também apresentar lacunas potenciais ou de evidência; não somar essas classes como se fossem mutuamente exclusivas.
* **Privacidade:** apenas agregados, módulos, metadados do catálogo e SHA-256 das fontes. Sem objetos, IDs de achados, recomendações, identidades ou conteúdo bruto. Rótulos fictícios não garantem anonimização.

## Execução

PowerShell 7.5+, a partir de `ad-identity-governance`, com diretório de saída novo e pai local existente:

```powershell
pwsh -NoProfile -File ./Get-ADExecutiveReport.ps1 -PlanDate 2026-12-31 -OutputDirectory ./executive-output
./Get-ADExecutiveReport.ps1 -PlanDate 2026-12-31 -EvidencePath ./evidence/dc-health/demo/evidence.json -OutputDirectory ./executive-parcial
```

Saídas: executive.json, modules.csv, executive.en.html, executive.pt-BR.html e audit.jsonl. O HTML é independente, bilíngue, responsivo e tem links locais; tabelas rolam dentro de contêineres delimitados. Marcador de conclusão com sucesso é obrigatório; falhas de escrita podem deixar resultados parciais. Não sobrescreve diretório existente. Sem rede/AD. PDF e painel interativo não fazem parte desta fase.

## Validação e gate

Esperado no cenário completo: 21 fontes, 1.158 observações, 493 aprovadas, 302 desvios, 295 indeterminadas, 68 não aplicáveis, 597 propostas. Apenas DC: 1/21 fonte, 164 observações, 99 propostas (20 coletas de fonte). Consultar evidências executáveis em `evidence/executive-report/`. Homologado pelo proprietário em 31/12/2026, com autorização da Fase 11.6.5.
