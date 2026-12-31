[English](README.md) | **Português (Brasil)**

# Portfólio de cibersegurança e governança — roteiro de entrevista

Germano Pedrotti | Governança de Segurança da Informação, IAM e GRC

## Apresentação profissional (60–90 segundos)

Sou profissional de governança de segurança da informação no Brasil, com experiência em gestão de identidades e acessos, cibersegurança e infraestrutura de TI. Minha formação em Segurança da Informação, Direito e pós-graduação em Governança de TI me ajuda a conectar controles técnicos, riscos de negócio, responsabilidades e conformidade.

Para demonstrar minha forma de trabalhar, o portfólio reúne sete estudos de caso e um toolkit de governança de identidades Active Directory (AD), com organizações fictícias e dados sintéticos: governança IAM, revisões de acesso, prontidão ISO 27001, relatórios de riscos, avaliação de fornecedores, NIS2 e DORA. Os projetos incluem resultados de amostras reproduzíveis, responsáveis por controles, decisões de tratamento e limitações documentadas. As sete suítes Python foram reexecutadas com sucesso, totalizando 118 testes, na versão de referência verificada. O toolkit AD concilia 21 fontes de auditoria, 1.158 observações e 597 propostas de tratamento em suas evidências sintéticas.

Busco oportunidades em governança de segurança, segurança de identidades e gestão de riscos, trabalhando em conjunto com áreas técnicas e de negócio.

## Roteiro de apresentação (aproximadamente 7 minutos)

| Tema | Evidência | Mensagem |
| --- | --- | --- |
| Perfil e abordagem | Tecnologia, governança e Direito | Traduzo questões técnicas e regulatórias em controles, evidências e decisões responsáveis. |
| IAM | Catálogo, achados SoD e fila de revisão | Modelo elegibilidade, ciclo de vida e conflitos; separo decisão do encerramento. |
| SGSI e riscos | Matriz ISO e dashboard | Cobertura de evidências e maturidade são distintas; prioridade não é risco residual aprovado. |
| Terceiros | Classificação e critérios obrigatórios | Nota geral alta não compensa critério obrigatório falho ou desconhecido. |
| Prontidão europeia | Casos NIS2/DORA | Documento premissas de aplicabilidade e escalonamento, sem afirmar conformidade formal. |
| Toolkit AD | Relatório executivo e painel; 21 fontes sintéticas | Explico cobertura de evidências, riscos e prioridades de tratamento sem alegações sobre AD real. |
| Qualidade e próximos passos | 118 testes Python, site bilíngue e limitações | Testes offline verificam comportamento das amostras, não eficácia operacional. Os testes do portfólio em navegador passaram; isso não certifica acessibilidade ou eficácia operacional. |
| Aderência profissional | Governança, IAM/IGA, GRC, riscos e garantia | Busco aplicar a abordagem em ambientes reais autorizados. |

## Evidências

| Caso | Resultado sintético | Validação |
| --- | --- | ---: |
| [IAM](../projects/iam-governance-framework/README.pt-BR.md) | 15 concessões ativas; 8 observações em 7 IDs | 8 testes |
| [Revisões](../projects/access-review-automation/README.pt-BR.md) | 14/15 decisões (93,33%); 3/5 revogações simuladas verificadas (60%); 7 ações abertas | 16 testes |
| [ISO 27001](../projects/iso27001-gap-assessment/README.pt-BR.md) | 20 verificações, 19 aplicáveis; cobertura 89,47%; maturidade 50,98% | 14 testes |
| [Riscos](../projects/cybersecurity-risk-dashboard/README.pt-BR.md) | 17 hipóteses não validadas; 11 altas/críticas; nenhum residual aprovado | 16 testes |
| [Terceiros](../projects/third-party-risk-assessment/README.pt-BR.md) | 6 fornecedores; 3 bloquear/escalar, 2 condicionais e 1 elegível à revisão; nenhum aprovado | 19 testes |
| [NIS2](../projects/nis2-compliance-assessment/README.pt-BR.md) | 15 verificações; cobertura 86,67%; prontidão 46,15%; zero notificações reais | 21 testes |
| [DORA](../projects/dora-compliance-framework/README.pt-BR.md) | 16 verificações; cobertura 81,25%; prontidão 42,31%; 4 testes planejados/0 executados | 24 testes |
| [Toolkit AD](../ad-identity-governance/evidence/orchestrator/summary.json) | 21 fontes sintéticas; 1.158 observações; 597 propostas | 1.988 testes Pester nativos aprovados; [evidências](../docs/public-release/README.pt-BR.md) |
| Total Python | 7 estudos de caso | 118 testes |

Os índices ISO, NIS2 e DORA são medidas educacionais distintas, não níveis de conformidade jurídica comparáveis. Não somar achados entre projetos como risco empresarial. Nenhum acesso real revogado, fornecedor aprovado, notificação enviada ou exercício operacional executado.

## Perguntas de entrevista (exemplos do portfólio fictício)

**Como você conduziria uma revisão de acessos?** Modelei conflitos e acessos inelegíveis em uma base fictícia. Vinculei revisão a um snapshot, apliquei SoD/elegibilidade, exigi decisão explícita e evidência de encerramento independente simulada. Dos 15 registros, 14 receberam decisão, mas só 3 de 5 revogações simuladas passaram na verificação; sete ações abertas. Em produção, exigiria evidência autorizada do IdP e teste operacional.

**Como prioriza riscos?** Defino escopo, qualidade de evidência, probabilidade, impacto e donos. Na amostra SGSI, 17 de 19 aplicáveis foram pontuados, cobertura 89,47%, maturidade 50,98%. As 17 hipóteses, 11 altas/críticas, exigem validação pelo dono. Nota não autoriza aceitação.

**Como avalia fornecedores?** Combino criticidade, cobertura, pontuação e critérios obrigatórios. Seis fornecedores fictícios: três bloqueios/escalações, duas revisões condicionais, um elegível à revisão humana. Nenhum aprovado. Na prática, validaria evidências, papéis jurídicos e contratos antes da decisão.

**Como aborda NIS2 e DORA?** Primeiro tipo de entidade, jurisdição, regras setoriais e obrigações. Casos fictícios distintos com verificações selecionadas e prazos simulados, sem notificações, teste operacional DORA ou designação TLPT comprovada. Confirmaria lei nacional e autoridade com especialistas.

**O que a automação acrescenta?** Python gera saídas determinísticas, auditáveis, com rejeição de entradas inválidas, vínculo de snapshot, resultados reproduzíveis e testes. A validação do portfólio reexecutou 118 testes Python e filtros offline. Sistemas reais, validação visual/assistiva e implantação não estão confirmados.

**Qual próximo passo?** Validar em laboratório autorizado, verificar completude das fontes, permissões mínimas e eficácia; aprovar visual e liberação com proprietário. O toolkit AD/PowerShell está implementado para dados sintéticos; o próximo passo seria testar em laboratório expressamente autorizado, sem presumir prontidão para produção.

## Demonstração e evidências

Consulte os [estudos de caso e resultados visuais](../docs/case-studies/README.pt-BR.md) e o [índice de evidências](../career/README.pt-BR.md). O [relatório executivo AD](../ad-identity-governance/evidence/executive-report/demo/executive.pt-BR.html) e o [painel de governança](../ad-identity-governance/evidence/governance-dashboard/demo/dashboard.pt-BR.html) podem ser baixados e abertos localmente. Abra a [prévia bilíngue](../website/index.html) localmente. Sem alegações de resultados de empregadores, redução de custos, certificação ou implantação real.
