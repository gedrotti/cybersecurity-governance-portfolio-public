[English](README.md) | **Português (Brasil)**

# Avaliação de Riscos de Terceiros

Fluxo reproduzível de garantia de fornecedores fictícios da AVI, desdobrando hipótese R-G15 da Painel de Riscos em avaliação de seis fornecedores. Não é registro aprovado nem conclusão de risco corporativo.

## Reprodução

Python 3.10+, Painel de Riscos presente, da pasta do projeto:

```sh
python3 src/assess.py --out work-results
python3 -m unittest discover -s tests -v
```

Pasta de saída nova; sem bibliotecas externas, rede, compras ou dados reais. Respostas e identificadores de evidência inventados.

## Fotografia 29/12/2026

| Medida | Resultado |
| --- | --- |
| Fornecedores | 6 |
| Críticos / altos / padrão | 2 / 2 / 2 |
| Bloquear/escalar | 3 |
| Revisão condicional | 2 |
| Elegível à análise de aprovação | 1 |
| Ações abertas / pedidos de evidência | 15 / 4 |
| Critérios obrigatórios não atendidos ou desconhecidos | 3 |
| Fornecedores aprovados / riscos residuais avaliados | 0 / 0 |

V02 não atende evidências de privilégios e recuperação; V03 falha no critério contratual de operador, apesar de nota superior a 70%; V06 tem cobertura insuficiente; V05 apenas elegível para análise humana.

[Inventário](data/suppliers.csv), [questionário](data/questionnaire.csv), [respostas](data/responses.csv), [metodologia](docs/methodology.pt-BR.md), [checklist contratual](docs/contract-review.pt-BR.md), [avaliações](reports/sample/supplier_assessments.csv), [ações](reports/sample/treatment_actions.csv), [resumo](reports/sample/summary.json).

19 testes passaram; duas gerações byte a byte iguais. Não valida fornecedor real, aplicabilidade jurídica, segurança operacional ou risco residual. Prazos e limites ilustrativos. R-G15 permanece aberto até validação autorizada.
