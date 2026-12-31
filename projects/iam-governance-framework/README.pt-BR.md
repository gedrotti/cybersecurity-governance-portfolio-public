[English](README.md) | **Português (Brasil)**

# Framework de Governança de IAM

## Resumo executivo

Aster Vale Industries (AVI) é uma fabricante multinacional fictícia com sede no Brasil e unidade europeia. O estudo modela como governança de IAM reduz acessos indevidos mantendo responsabilidade operacional. Abrange empregados e terceiros, RBAC (acesso baseado em papéis), SoD (segregação de funções), JML (admissão, movimentação e desligamento), certificação periódica, privilégios e exceções. Organizações, identidades, aplicações, registros e resultados são sintéticos; não comprovam implantação ou certificação.

## Escopo

Quatro grupos genéricos: diretório (DIR), ERP financeiro (ERP), portal de fornecedores (SUP) e gestão de serviços (ITSM). A amostra reduzida é reproduzível, não representativa estatisticamente. Fora do escopo: identidades de máquinas e consumidores, integrações reais, provisionamento de produção e determinação de conformidade regulatória.

## Modelo operacional

RH governa eventos do ciclo de vida. Gestores confirmam necessidade; donos de aplicações definem papéis e aprovam acessos sensíveis; Operações IAM concede/remove; Governança de SI detém política e relatórios; Auditoria Interna amostra evidências independentemente. Donos não aprovam o próprio acesso. Herança ou senioridade não justificam concessão.

Consulte [desenho de controles](docs/control-design.pt-BR.md), [procedimento de revisão](docs/access-review.pt-BR.md) e [dicionário de dados](data/README.pt-BR.md).

## Entregáveis

| Artefato | Finalidade |
| --- | --- |
| [Catálogo](data/roles.csv) | Privilégios, população elegível, risco e frequência |
| [Identidades](data/identities.csv) | Inventário fictício |
| [Concessões](data/assignments.csv) | Acessos atuais ilustrativos com falhas intencionais |
| [Regras SoD](data/sod_rules.csv) | Pares incompatíveis de capacidades |
| [Registro de evidências](reports/evidence-register.pt-BR.md) | Rastreabilidade e limitações |
| [Validação](reports/validation.json) | Resultado real do verificador offline |

## Reprodução

Python 3.10+, biblioteca padrão; na pasta do projeto:

```sh
python3 src/validate_framework.py
python3 -m unittest discover -s tests -v
```

O verificador detecta desvios inseridos nos dados estáticos em 29/12/2026. Não conecta a provedores de identidade, modifica acessos ou funciona como sistema de produção. O [projeto de automação de revisão de acessos](../access-review-automation/README.pt-BR.md) amplia o modelo com decisões explícitas e evidências simuladas de encerramento.

## Critérios

Dono e população elegível por papel; prazos e evidências JML; tratamento de conflitos; responsáveis, periodicidade, encerramento e achados reproduzíveis. Revisão e merge pendentes.
