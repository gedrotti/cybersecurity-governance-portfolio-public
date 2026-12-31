[English](README.md) | **Português (Brasil)**

# Framework de Prontidão DORA

Aster Vale Bank EU é instituição de crédito fictícia distinta, presumida no art. 2(1)(a) do Regulamento (UE) 2022/2554; não é banco licenciado real. Premissas: não microempresa, framework TIC integral, sem designação TLPT, Estado-Membro ou autoridade confirmados. DORA aplica-se desde 17/01/2025; art. 1(2) trata interação setorial com NIS2.

## Entregas

* [Escopo](data/scope.json), [16 verificações](data/assessment.csv), [metodologia](docs/methodology.pt-BR.md).
* [Contratos TIC](data/ict_contracts.csv), [plano de testes](data/test_plan.csv), [simulação de incidentes](docs/incidents.pt-BR.md).
* [Tratamento](reports/sample/remediation.csv), [sinais de concentração](reports/sample/concentration_flags.csv), [prazos](reports/sample/incident_timelines.json), [resumo](reports/sample/summary.json).

| Indicador sintético | Resultado |
| --- | --- |
| Verificações | 16 |
| Suportadas / parciais / lacunas / desconhecidas | 1 / 9 / 3 / 3 |
| Cobertura / prontidão ilustrativa | 81,25% / 42,31% |
| Ações / pedidos de evidência | 15 / 3 |
| Críticas / altas / médias | 3 / 11 / 1 |
| Contratos / fornecedores diretos | 4 / 3 |
| Contratos de apoio a funções críticas ou importantes | 3 |
| Sinais de concentração | 1 |
| Testes de resiliência planejados / executados | 4 / 0 |
| Cenários / notificações reais | 3 / 0 |

Registro reduzido não equivale a Register of Information oficial completo. Um fornecedor comum a duas funções críticas é sinal de revisão, não conclusão legal. Projetos anteriores contribuem com metodologia, não transferência de achados de outra entidade.

## Reprodução

Python 3.10+; Avaliações de terceiros e NIS2 presentes; saída nova:

```sh
python3 src/assess.py --out work-results
python3 -m unittest discover -s tests -v
```

24 testes passaram; duas gerações idênticas. Nenhum teste operacional de resiliência ou TLPT executado, nenhuma notificação, contato com autoridade ou mudança de produção.
