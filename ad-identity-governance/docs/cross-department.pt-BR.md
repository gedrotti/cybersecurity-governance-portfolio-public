# 11.4.1 — Auditoria de associações entre departamentos

Status: testado com dados fictícios e coletor somente leitura simulado. Versão 0.12.0.

## Objetivo
Identificar associações a grupos de segurança restritos incompatíveis com um cadastro independente de identidades. Uma conta do Financeiro em grupo confidencial de RH ou administrativo de TI é um possível desvio de política, não prova de acesso a uma pasta. Grupos compartilhados podem permitir várias áreas. O catálogo vincula SID a recurso, departamento proprietário, departamentos permitidos, risco e GUID do aprovador responsável. A OU não é autorização: cadastro por GUID, atributo department e OU pai exata precisam concordar.

## Regras
Cada resultado combina GUID e SID, com origem direta ou primária. Pass exige departamento permitido, captura fictícia atualizada, cadastro/inventário completos e conta habilitada. Grupo não classificado, divergência ou ausência de departamento/OU, estado desconhecido e evidência insuficiente geram Unknown. Conta desabilitada com evidência completa gera Fail mesmo com exceção. Associação não permitida gera Fail salvo exceção vinculada à conta, grupo e área, aprovada pelo responsável designado (não pelo mesmo GUID da conta), anterior ou igual à captura e ainda vigente na avaliação. A referência é registrada, não autenticada. O prazo de 48 horas foi definido para a amostra; não é requisito Microsoft. O vencimento é exclusivo. Unknown não é conformidade.

## Execução (somente fictícia)
PowerShell 7.5+, na pasta ad-identity-governance:
```powershell
pwsh -NoProfile -File ./Get-ADCrossDepartmentAccess.ps1 -OutputDirectory ./cross-department-output
```
Pasta de saída nova. Gera findings.csv, evidence.json, report.en.html, report.pt-BR.html e audit.jsonl. Identidades, grupos e tickets são fictícios. CSV inclui GUID, SID, origem, departamento do cadastro e observado, OU, responsável, exceção e vencimento, código e recomendações bilíngues. Não altera permissões.

## Limite do laboratório autorizado (não executado)
Exige política privada separada, modo AuthorizedLab, domínio do laboratório, data fictícia nula, -AuthorizeLabRead, -Server (FQDN do DC) e -SearchBase (OU simples no domínio). Windows RSAT e conta somente leitura requerem aprovação separada. Get-ADDomain, Get-ADGroup por SID e Get-ADUser validam grupos de segurança do domínio e retornam associações diretas do catálogo e grupo primário quando catalogado. DNs complexos não são inferidos. Um DC não garante completude: o coletor marca evidência incompleta e todos os resultados do laboratório ficam Unknown até validação independente. Não descobre grupos não catalogados no laboratório nem aninhamentos. Não houve teste real ou autenticação de aprovações. Não commitar dados reais.

## Tratamento
Confirmar necessidade de negócio, associação vigente, ACL e responsável; validar referência e autoridade da exceção; propor remoção ou aprovação com mudança controlada, avaliar dependências, recertificar e preservar evidências. Sem revogação automática. Não avalia ACL NTFS/compartilhamento, acesso efetivo, grupos aninhados, outras florestas, aplicações, perfis detalhados por função ou aprovador com outra conta da mesma pessoa. Propriedade e significado da permissão são declarações do catálogo, não validações de ACL. Cobertura significa itens decididos / aplicáveis, não conformidade organizacional.

## Validação
744 testes Pester aprovados (74 novos, 670 regressões), 36 arquivos PowerShell analisados. Amostra: 20 contas, 4 grupos catalogados, 6 exceções, 26 resultados (8 Pass incluindo 1 exceção válida, 10 Fail sendo 9 críticos/1 alto, 8 Unknown). [CI de referência](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53039201275) e [validação](../evidence/cross-department/validation.txt).

Referência: [Microsoft, grupos de segurança do Active Directory](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/understand-security-groups). A política de departamentos e exceções é ilustrativa, não um padrão de conformidade Microsoft.
