[English](evidence-register.md) | **Português (Brasil)**

# Registro de evidências e tratamento

Evidências sintéticas ou de verificador offline. Operação real, aprovações, independência humana e revogações reais não demonstradas.

| Controle | Artefato e verificação |
| --- | --- |
| IAM-01 | CSV de identidades/concessões, inativos/órfãos, rejeição de IDs duplicados |
| IAM-02 | Catálogo e inelegibilidade, regras estáticas testadas |
| IAM-03 | Ciclo de vida/desligado; estado detectado, SLA e desprovisionamento não testados |
| IAM-04 | Regras SoD, dois conflitos inseridos detectados, inclusive entre aplicações |
| IAM-05 | Procedimento e revisão atrasada; idade estática, decisões não executadas |
| IAM-06 | Papel elevado e expiração; MFA, ativação e logs não testados |
| IAM-07 | Desenho de exceção; operação real fora do escopo |
| IAM-08 | JSON e testes reproduzíveis; trilha operacional não estabelecida |

| Achado | Identificador | Responsável | Ação proposta |
| --- | --- | --- | --- |
| Inativo | A010 | IAM Ops | Verificar bloqueio e revogação downstream |
| Privilégio expirado | A007 | Dono diretório/IAM | Remover elegibilidade e verificar ativações |
| SoD | U001 / SOD-01 | Financeiro | Separar preparação/aprovação de fatura |
| SoD | U003 / SOD-02 | Compras/Financeiro | Remover liberação de pagamento salvo exceção aprovada |
| Inelegível | A006 | Financeiro | Remover papel interdepartamental ou aprovar redesenho |
| Inelegível | A009 | Service Desk | Remover administração de terceiro |
| Órfão | A015 | IAM Ops | Conciliar identidade; conter grant indevido se confirmado |
| Atraso de revisão | A004 | Financeiro | Certificar necessidade ou revogar e verificar |

8 observações em 7 IDs (inclui órfão), sobreposições possíveis. Ações propostas não executadas. Não são incidentes ou risco de produção. Dono revisa premissas, amostra e evidência no PR; sem publicação, identidades reais ou tratamento autorizado.

Em 29/12/2026, `python3 src/validate_framework.py` gerou [validation.json](validation.json). `python3 -m unittest discover -s tests -v`: 8 testes sem falhas; achados, contagens, IDs duplicados, revogados, subconjunto limpo, limite exato de revisão, papel desconhecido e status inválido. Offline, não GitHub Actions ou produção.
