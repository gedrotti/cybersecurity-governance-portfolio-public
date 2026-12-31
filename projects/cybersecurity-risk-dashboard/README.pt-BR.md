[English](README.md) | **Português (Brasil)**

# Painel de Riscos de Cibersegurança

Painel executivo offline reproduzível da AVI fictícia. Consolida as 17 hipóteses não validadas e respectivas ações abertas da Avaliação ISO 27001 pelo identificador da verificação. Não é registro empresarial aprovado.

## Uso

Abra o [painel de exemplo em português](reports/sample/dashboard.pt-BR.html) localmente (baixe o HTML). Sem servidor, login, rede ou bibliotecas externas. Filtre por prioridade, responsável ou atraso; mapa de calor e totais globais continuam representando toda a base. A versão localizada traduz rótulos e as 17 linhas da fotografia original, preservando filtros, IDs, notas, datas e contagens. O [painel original em inglês](reports/sample/dashboard.html) e o motor de geração continuam canônicos; uma nova execução gera a versão inglesa.

Python 3.10+, projeto anterior presente:

```sh
python3 src/build.py --out work-results
python3 -m unittest discover -s tests -v
node tests/filter_check.js reports/sample/dashboard.html
```

Use pasta inexistente. `--as-of 2027-02-01` simula fotografia posterior, não atraso real. Teste opcional: `python tests/browser_check.py reports/sample/dashboard.html /path/to/chromium` com Playwright e Chromium.

## Fotografia executiva (29/12/2026)

| Indicador | Resultado |
| --- | --- |
| Hipóteses abertas | 17 |
| Críticas / altas / médias / baixas | 3 / 8 / 5 / 1 |
| Altas ou críticas | 11 de 17 (64,71%) |
| Pedidos de evidência abertos | 2 |
| Ações atrasadas | 0 |
| Riscos residuais avaliados / aprovados | 0 / 0 |

Hipóteses críticas: planejamento de riscos, isolamento de privilégios e garantia de recuperação de backups. Próximo passo: validar com responsáveis e revisar evidências antes de decidir tratamento, sem aceitação automática.

[Metodologia](docs/methodology.pt-BR.md), [registro CSV](reports/sample/risk_register.csv), [métricas JSON](reports/sample/summary.json).

16 testes Python aprovados, duas gerações idênticas byte a byte; Node.js testou filtros, combinações e reset com contrato mínimo DOM. Chromium indisponível para teste real. Sem certificação visual ou uso operacional. R-G15 alimenta Avaliação de Terceiros como hipótese; O toolkit AD separado demonstra auditorias fictícias de identidade.

## Reprodução da localização

A versão PT-BR corresponde somente à fotografia canônica de 29/12/2026. Gere uma cópia em caminho novo com `python3 src/localize_dashboard_pt.py reports/sample/dashboard.html dashboard-localizado.html` e verifique `node tests/filter_check_pt.js dashboard-localizado.html reports/sample/dashboard.html`. Não substitua o HTML original. A tradução precisa de revisão se o cenário mudar.
