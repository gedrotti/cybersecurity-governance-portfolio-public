[English](README.md) | **Português (Brasil)**

# Avaliação de Lacunas ISO 27001

## Resumo

AVI necessita de plano priorizado de melhoria do SGSI. Avaliação educacional original de 20 verificações temáticas selecionadas ligadas à ISO/IEC 27001:2022, emenda climática de 2024 e temas do Anexo A. Não é auditoria integral, não reproduz texto licenciado e não estabelece conformidade ou certificação.

## Escopo e referências

Serviços corporativos compartilhados da sede brasileira e unidade europeia fictícias: identidades, aplicações, servidores, prestadores e salas de TI. Redes de produção/OT e desenvolvimento interno ficam fora deste recorte, não de todas as responsabilidades; fornecedores permanecem no escopo. Relevância climática é questão em aberto.

Fontes: [ISO/IEC 27001:2022](https://www.iso.org/standard/27001), [Emenda 1:2024](https://www.iso.org/standard/88435.html), [ISO/IEC 27002:2022](https://www.iso.org/standard/75652.html), [orientação do comitê ISO sobre SoA](https://committee.iso.org/files/live/sites/isoorg/files/resources/ISO-IECJTC1-SC27-WG1_N3298_Auditing%20Practices%20Note%20-%20SoA.pdf). 27002 orienta controles; 27001 especifica requisitos do SGSI. Verificar mapeamento com norma autorizada em avaliações reais.

## Entregáveis

* [Matriz](data/assessment.csv): 20 critérios, aplicabilidade, evidência, dono, severidade, tratamento e encerramento.
* [Evidências](data/evidence.csv): cenários sintéticos ou artefatos offline.
* [Metodologia](docs/methodology.pt-BR.md) e [dicionário](data/README.pt-BR.md).
* [Resultados](reports/README.pt-BR.md): resumo, ações, registro parcial de aplicabilidade e hipóteses da Fase 05.
* [Motor](src/assess.py) e [testes](tests/test_assess.py).

## Reprodução

Python 3.10+, na pasta do projeto:

```sh
python3 src/assess.py --out work-results
python3 -m unittest discover -s tests -v
```

Nova pasta por execução. Maturidade e cobertura são distintas. Desconhecido não é zero; exclusões não contam como sucesso. Prioridade decorre de probabilidade/impacto assumidos, não maturidade ou probabilidade medida. Hipóteses não são riscos residuais aprovados.

## Limites

Nota 3 significa evidência repetida apenas no cenário fictício; projetos anteriores demonstram desenho e testes offline, não operação real. Auditoria formal, SoA integral, relevância climática, aprovações e tratamento operacional fora de escopo ou pendentes, assim como merge.
