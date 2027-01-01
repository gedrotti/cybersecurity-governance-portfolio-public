[English](README.md) | **Português (Brasil)**

# Avaliação de Prontidão NIS2

Estudo da subsidiária automotiva europeia fictícia da AVI, NACE Rev. 2 divisão 29 presumida, 320 empregados agregados. Classificação indicativa de entidade importante conforme Anexo II e artigos 2–3 da Diretiva (UE) 2022/2555 sob premissas. Nenhum Estado-Membro definido; transposição, autoridade, exceções setoriais e designação não avaliadas. Não estabelece aplicabilidade ou conformidade jurídica.

## Entregas

* [Escopo](data/scope.json), [mapeamento original](data/assessment.csv): 15 verificações dos arts. 20, 21(2)(a)–(j) e tópicos selecionados do art. 23.
* [Metodologia](docs/methodology.pt-BR.md) e [simulação de incidentes](docs/incident-workflow.pt-BR.md).
* [Tratamento](reports/sample/remediation.csv), [resumo](reports/sample/summary.json), [prazos simulados](reports/sample/incident_timelines.json).

| Indicador em 29/12/2026 | Resultado |
| --- | --- |
| Verificações | 15 |
| Suportadas / parciais / lacunas / desconhecidas | 2 / 8 / 3 / 2 |
| Cobertura de evidências | 86,67% |
| Prontidão ilustrativa | 46,15% |
| Ações abertas / pedidos de evidência | 13 / 2 |
| Críticas / altas / médias | 3 / 9 / 1 |
| Cenários / notificações reais | 3 / 0 |

Avaliações ISO 27001, riscos e terceiros fornecem referências fictícias, não eficácia real; suportado é evidência limitada da amostra. Nota não é percentual de conformidade legal.

## Reprodução

Python 3.10+; projetos de referência presentes; saída nova:

```sh
python3 src/assess.py --out work-results
python3 -m unittest discover -s tests -v
```

21 testes passaram, duas gerações idênticas byte a byte. Sem solicitações externas, notificações reais ou mudanças de produção.
