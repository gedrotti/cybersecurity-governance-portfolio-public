# Auditoria de permissões SMB (Fase 11.4.7)

**Status:** testes com amostras fictícias; homologação pendente. Sem teste real de Windows/SMB/AD e sem merge.

## Reproduzir
PowerShell 7.5+ nesta pasta, com diretório de saída novo:
```powershell
pwsh -NoProfile -File ./Get-ADSharePermissions.ps1 -OutputDirectory ./smb-output
```
O padrão lê somente JSON fictício e emite CSV, JSON, HTML offline em português e inglês e log JSONL. Não altera compartilhamentos, ACL, contas AD ou criptografia.

## Política e evidências
A política é independente do inventário observado: nome exato e caminho esperado, departamento, sensibilidade, SID do responsável aprovado em registro de negócio, direito máximo por SID (Read/Change/Full) e exigência de criptografia no compartilhamento. Identidades abrangentes não são aprovadas por essa política ilustrativa; não é uma exigência universal da Microsoft. Grupo interdepartamental explicitamente autorizado pode ser legítimo. Concessão direta a usuário exige revisão, mesmo quando listada. SID comprovadamente inexistente difere de SID não resolvido. Evidência ausente, vencida, futura ou incompleta é Unknown, não conformidade.

O inventário fictício declara registro de responsáveis completo e associa a amostra NTFS da Fase 11.4.6 por ID. Ambas precisam estar dentro de 48 horas da referência temporal e separadas por até 60 minutos. Assume-se que o NTFS fictício pertence ao mesmo LAB-FS01; o esquema anterior não atesta servidor independentemente. Compara-se caminho local exato e mesmo SID, em DACL presente, canônica, legível e com somente ACEs Allow suportadas. A união das máscaras da raiz por SID é comparada à projeção analítica Read/Change/Full (1179817/1245631/2032127). Bits SMB ausentes no NTFS são divergência para revisão conforme política ilustrativa; SMB mais restritivo é revisão separada, não falha. Deny, máscaras não suportadas, ACE apenas de herança, ausência do mesmo SID ou ambiguidade são Unknown. Não calcula acesso efetivo, grupos aninhados, SIDHistory, privilégios do token, ordem de negações, ACEs condicionais, descritores SMB brutos, descendentes, DFS, cluster ou criptografia do servidor. Lista vazia não comprova DACL nula ou vazia. Compartilhamentos ocultos LAB entram apenas com nome explícito; compartilhamentos de sistema são revisados separadamente.

## Coletor local de laboratório
Exige aprovação específica, Windows local com nome LAB exato, domínio distinto, política AuthorizedLab sem data fictícia e -AuthorizeLabRead. Usa Get-SmbShare e Get-SmbShareAccess para nomes e caminhos explicitamente autorizados, somente escopo padrão; sem CIM remoto, leitura de arquivos, resolução de contas ou coleta NTFS real. Evidência de laboratório não certificada nunca recebe Pass/Fail. Testado com mocks, não Windows. Proteja saídas reais (podem conter dados pessoais). Antes de uso real, validar compatibilidade, privilégios mínimos, cobertura, identidade do servidor e proteção da saída no laboratório aprovado.

## Tratamento
Validar responsável, autorização, exceções e acesso efetivo em ferramentas aprovadas. Coordenar mudanças SMB e NTFS separadamente, com impacto, aprovação e reversão. Nunca retirar direitos, redefinir ACL ou ativar criptografia automaticamente.

Referências: [Get-SmbShare](https://learn.microsoft.com/pt-br/powershell/module/smbshare/get-smbshare?view=windowsserver2025-ps), [Get-SmbShareAccess](https://learn.microsoft.com/pt-br/powershell/module/smbshare/get-smbshareaccess?view=windowsserver2025-ps).
