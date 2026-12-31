# 11.4.3 — Auditoria de grupos vazios

Versão 0.14.0. Testes fictícios e simulados aprovados.

## Objetivo
Identificar grupos vazios para revisão de governança, sem presumir que sejam obsoletos ou seguros para exclusão. Inclui grupos de segurança e distribuição. A associação primária não aparece necessariamente no atributo member do grupo; avaliar primaryGroupID separadamente. Um grupo aninhado é membro direto mesmo que esteja vazio. Grupo pai é dependência, não membro do grupo auditado.

## Política e avaliação
A política ilustrativa define idade mínima de 90 dias, 30 dias desde última alteração do objeto e validade de captura de 48 horas; parâmetros configuráveis, não exigências Microsoft. whenChanged não comprova último uso ou duração da ausência de membros. Evidência fictícia atualizada e completa é necessária para classificar vazio. Associação direta ou primária positiva indica grupo não vazio (Pass observacional, não conformidade); contagem positiva parcial não prova completude. SID integrado, RID de domínio abaixo de 1000, SID protegido na política, adminCount positivo, proteção contra exclusão acidental ou objeto crítico geram retenção protetiva (NotApplicable quando não há associação positiva). Grupo vazio com grupos pais ou referências catalogadas de ACL, GPO, aplicação, e-mail ou negócio gera revisão de dependência de alto risco (Fail), mesmo havendo outras dependências incompletas. Evidências insuficientes, ausentes ou contraditórias geram Unknown. Grupos recentes ficam em espera (NotApplicable). Grupo vazio com evidência fictícia completa, sem referência/proteção conhecida e idade suficiente gera apenas candidato de revisão de risco médio (Fail). Sem proposta de exclusão automática.

## Execução (somente fictícia)
PowerShell 7.5+, na pasta ad-identity-governance:
```powershell
pwsh -NoProfile -File ./Get-ADEmptyGroups.ps1 -OutputDirectory ./empty-groups-output
```
Pasta de saída nova. Gera findings.csv, evidence.json, report.en.html, report.pt-BR.html e audit.jsonl. Evidência reúne GUID, SID, tipo/escopo, contagens diretas/primárias/pais, datas de criação/alteração, proteções, referências conhecidas, completude e recomendação bilíngue.

## Limite do laboratório autorizado (não executado)
Política privada separada, modo AuthorizedLab, domínio/SID do laboratório, data fictícia nula, -AuthorizeLabRead E -AuthorizeDomainPrimaryRead explícitos, -Server FQDN do DC e -SearchBase OU simples. Exige aprovação separada para Windows RSAT, identidade somente leitura, inventário da OU e consulta primária direcionada no domínio do laboratório. Get-ADGroup lê no máximo 2.000 grupos no escopo. Para cada grupo do domínio, Get-ADObject consulta primaryGroupID pelo RID no domínio, retornando até um objeto (presença, não contagem exata). Para SID integrado, contagem primária desconhecida. Contagens diretas/pais podem ser parciais; não comprova completude de atributos em intervalos, replicação, associação entre domínios ou dependências externas. O coletor marca evidência incompleta e todos os resultados de laboratório ficam Unknown. Nenhuma conexão real executada. Não commitar configurações ou evidências reais.

## Tratamento e limitações
Confirmar responsável, propósito, proteções, membros efetivos em domínios/DCs, ACLs, GPOs, aplicações, e-mail e dependências de serviços. Exportar informação de recuperação, definir mudança reversível e obter aprovação de proprietário e mudança antes de retirar. Sem exclusão, desativação ou alteração. Referências são declarações fictícias; não há varredura independente de sistemas externos, SIDHistory, acesso efetivo ou comprovação de inatividade. Protegido ou recente não significa conforme. Cobertura representa linhas decididas/aplicáveis, não conformidade organizacional.

## Evidência
902 testes Pester aprovados (76 novos, 826 regressões), 42 arquivos PowerShell analisados; base previamente validada restaurada do repositório versionado. PowerShell 7.6.0, Pester 5.7.1. Amostra: 30 grupos, 4 não vazios, 9 vazios sinalizados (6 dependências de risco alto, 3 candidatos a revisão de risco médio), 9 Unknown, 8 retidos (6 protegidos, 2 recentes). [CI de referência](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53039201275), [validação](../evidence/empty-groups/validation.txt).
Referência: [Microsoft, atributo primaryGroupID](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-ada3/e12954a4-6865-4432-94e6-00c310ca87c0).
