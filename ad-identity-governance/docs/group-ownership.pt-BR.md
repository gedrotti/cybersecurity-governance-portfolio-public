# 11.4.4 — Auditoria de responsáveis por grupos

Versão 0.15.0. Validação fictícia e simulada; aceite pendente.

## Objetivo
Identificar responsáveis ausentes, desativados, não localizados ou inconsistentes em grupos de segurança e distribuição. A Microsoft documenta managedBy como DN do objeto responsável; admite usuário ou grupo. A política ilustrativa deste portfólio exige pessoa responsável ativa e registrada de forma independente. Grupos e identidades não humanas como responsáveis são achados para revisão, não configurações Microsoft inerentemente inválidas. managedBy não comprova delegação para alterar membros nem responsabilidade de negócio.

## Decisão
Exige captura fictícia completa e atual. A leitura deve estar comprovada antes de concluir que o atributo está ausente. NotFound é evidência fictícia explícita, não inferência de erro. O responsável localizado deve ser usuário ativo, não autorreferente, coincidente com o cadastro independente por GUID imutável. Cadastro completo sem responsável, divergência, ausência de atestado ou atestado superior a 90 dias geram revisão. Atestado futuro, erro de consulta, cadastro ou evidência de privilégio incompletos geram Unknown. Validade da captura de 48 horas; os dois limites são exemplos locais configuráveis, não exigências Microsoft. SID integrado, RID de domínio inferior a 1000, SID privilegiado configurado ou adminCount positivo elevam prioridade; privilégio desconhecido também. Não comprovam privilégio efetivo; objeto usuário pode representar serviço. Pass indica correspondência fictícia à política, não acesso efetivo nem identidade humana comprovada. Um achado principal por grupo, conforme precedência; demais questões exigem investigação posterior.

## Execução fictícia
PowerShell 7.5+, na pasta ad-identity-governance:
```powershell
pwsh -NoProfile -File ./Get-ADGroupOwnership.ps1 -OutputDirectory ./group-ownership-output
```
Pasta nova. Gera CSV, JSON, HTML PT/EN autônomos e log de conclusão JSONL. Evidência: GUID/SID do grupo, managedBy observado, consulta, GUID/classe/estado do responsável, GUID do cadastro, atestado, indicadores de privilégio, completude e recomendações bilíngues.

## Laboratório sujeito a autorização separada (não executado)
Windows RSAT, política privada AuthorizedLab, domínio/SID do laboratório, fixtureAsOfUtc nulo, -AuthorizeLabRead e -AuthorizeOwnerLookup explícitos, FQDN do DC e OU simples. Até 2.000 grupos; consulta direcionada a DNs simples do mesmo domínio no DC selecionado, com cache. Lê classe, GUID e userAccountControl (bit ACCOUNTDISABLE). DN complexo ou externo, erro ou acesso negado permanecem Unknown; não inferir inexistência. Sem comprovação de leitura do atributo, inventário completo, delegação, identidade humana, cadastro de negócio ou consistência entre DCs: todos resultados de laboratório ficam Unknown. Nenhuma conexão real executada. Não commitar configuração ou evidência real.

## Tratamento
Identificar responsável de negócio e substituto pelo processo aprovado; validar gestor/cadastro IGA e histórico de aprovações, revisar delegação separadamente, documentar reatribuição ou exceção, obter aprovação de mudança e recertificar. Sem atribuição automática, alteração de membros ou exclusão.

## Evidências
[Execução Pester](../evidence/group-ownership/pester.log), [parser](../evidence/group-ownership/parser.log) e [validação](../evidence/group-ownership/validation.txt). 979 testes Pester aprovados (77 novos, 902 regressões), 45 arquivos PowerShell analisados sem erros. Amostra: 28 grupos; 4 Pass, 17 Fail (4 altos, 13 médios), 7 Unknown. Cobertura de decisão de 75%, não conformidade. Referências: [Microsoft, esquema managedBy](https://learn.microsoft.com/en-us/windows/win32/adschema/a-managedby) e [Microsoft, parâmetro ManagedBy](https://learn.microsoft.com/en-us/powershell/module/activedirectory/set-adgroup).
