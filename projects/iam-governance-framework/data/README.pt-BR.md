[English](README.md) | **Português (Brasil)**

# Dicionário de dados sintéticos

IDs e registros inventados, fotografia fixa 29/12/2026. CSV UTF-8, vírgulas, datas ISO 8601 (AAAA-MM-DD). Campos de validade/duração máxima em branco significam ausência de limite específico do papel, sem excluir regras de status ou vínculo. IDs de gestores são rótulos fictícios. Desvios inseridos deliberadamente.

* roles.csv: role_id único, código de aplicação, capacidade, dono, departamentos e tipos de trabalhador permitidos (listas separadas por barra vertical; * aceita qualquer departamento), nível de risco, intervalo de revisão em dias corridos e duração máxima opcional.
* identities.csv: identity_id único, departamento, tipo de trabalhador, status autoritativo, gestor, início e fim opcional de vínculo; desligados retidos apenas para conciliação.
* assignments.csv: assignment_id único, identidade e papel, datas de concessão, expiração, certificação anterior e status. Active significa presente no snapshot, mesmo indevido; Revoked é histórico. Concessão inicial pode representar aprovação/revisão inicial ilustrativa.
* sod_rules.csv: identificador único, par de papéis incompatíveis, risco e justificativa. Conflitos entre aplicações são avaliados uma vez por identidade/regra.

Amostra parcial; ausência de papel básico não é apontada como exceção por falta de inventário completo. Nenhuma exceção aprovada.
