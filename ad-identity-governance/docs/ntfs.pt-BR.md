# 11.4.6 — Auditoria de permissões NTFS

Versão 0.17.0. Validação fictícia e simulada.

## Objetivo
Comparar a estrutura observada de DACL (ACL discricionária) e ACEs (entradas de controle de acesso) com política independente aprovada para cada pasta e departamento. Sinalizar concessões entre departamentos (ex.: grupo do RH na pasta Financeiro), identidades abrangentes, atribuições diretas a usuários, contas desativadas, SIDs comprovadamente ausentes, SIDs não resolvidos, direitos acima da máscara permitida, proprietário inesperado, proteção de herança e ordem não canônica. DACL nula é crítica; DACL vazia é revisão distinta de disponibilidade. Deny exige revisão, não comprova negação efetiva. Referências: [Microsoft, DACL nula e vazia](https://learn.microsoft.com/pt-br/windows/win32/secauthz/null-dacls-and-empty-dacls), [ordem de ACEs](https://learn.microsoft.com/pt-br/windows/win32/secauthz/order-of-aces-in-a-dacl), [FileSystemRights](https://learn.microsoft.com/dotnet/api/system.security.accesscontrol.filesystemrights).

## Decisão
Política lista IDs/caminhos de pastas, SIDs de proprietários permitidos, departamento, sensibilidade, herança obrigatória e máscara máxima de direitos concretos por SID. Este modelo ilustrativo proíbe SIDs abrangentes na lista de aprovações. Grupo, serviço ou sistema resolvido e explicitamente aprovado pode representar acesso entre departamentos autorizado; usuário direto continua exigindo revisão. Inventário de identidades completo e registro VerifiedMissing são necessários para SID órfão; ausência de evidência não comprova exclusão. Máscara positiva concreta de Allow deve ser subconjunto da aprovada; direitos genéricos/não suportados/zero, inherit-only ou flags inválidas geram Unknown. Deny padrão é NotApplicable à avaliação de concessões. Preserva flag de herança e ordem; não soma/subtrai Allow e Deny. Linha de base de pasta não é veredito da ACL inteira. Um achado principal por pasta e um por ACE observada, não contagem de usuários ou de acesso efetivo. Captura válida por 48 horas (configurável), exige completude. Sensibilidade e indicadores determinam prioridade; não são índices de conformidade.

## Execução fictícia
PowerShell 7.5+, na pasta ad-identity-governance:
```powershell
pwsh -NoProfile -File ./Get-ADNTFSAudit.ps1 -OutputDirectory ./ntfs-output
```
Pasta nova; CSV, JSON, HTML PT/EN autônomos e log JSONL. Evidência: pasta/caminho, proprietário, estado DACL, herança/ordem, índice ACE, SID, tipo, máscara numérica, flags, resolução, departamentos, limite aprovado, severidade e tratamento bilíngue.

## Laboratório sujeito a autorização separada (não executado)
Windows, política privada AuthorizedLab, contexto domínio/SID, fixtureAsOfUtc nulo e -AuthorizeLabRead explícito. Somente pastas locais absolutas simples listadas em volume NTFS fixo, até 100 alvos, 2.000 ACEs por pasta, 20.000 no total. Sem UNC, descoberta, recursão, curingas, streams, leitura de conteúdo ou escrita. Verifica cada componente contra reparse points, redirecionamento e tipo diretório antes do Get-Acl; não elimina condição de corrida, usar caminhos estáveis em laboratório isolado. ACL inacessível ou acima do limite gera Unknown. Get-Acl/RawSecurityDescriptor foi simulado; normalização do descritor Windows (inclusive fidelidade da DACL nula) não validada. Sem resolução real AD/local, expansão de grupos, SIDHistory, acesso efetivo, permissões SMB, ACEs condicionais, SACL ou descendentes. Todos resultados de laboratório ficam Unknown até comprovar cobertura e identidades. Não commitar caminhos, SIDs, configurações e evidências reais.

## Tratamento
Confirmar proprietário, propósito, grupo autorizado, histórico de SID, herança e dependências; verificar acesso efetivo por ferramenta aprovada e permissões de compartilhamento separadamente. Planejar mudanças ACL aprovadas e reversíveis, validar depois. Sem retirar ACE, assumir propriedade, alterar herança ou redefinir DACL automaticamente.

## Evidências
[CI de referência](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53039201275), [validação](../evidence/ntfs/validation.txt). 1.171 testes Pester aprovados (99 novos, 1.072 regressões); 51 arquivos PowerShell analisados sem erros. 14 pastas alvo, 44 ACEs observadas e 58 linhas de avaliação. 25 Pass (6 pasta, 19 ACE), 21 Fail (1 crítico, 19 altos, 1 médio), 10 Unknown e 2 Deny NotApplicable. Cobertura decisória 82,14%, não conformidade nem acesso efetivo.
