# Auditoria de políticas de senha do Active Directory (Fase 11.5.1)

**Status:** testes com dados fictícios; homologação pendente. Sem validação Windows/AD real, sem merge.

## Reproduzir
PowerShell 7.5+ nesta pasta, saída nova:
```powershell
pwsh -NoProfile -File ./Get-ADPasswordCompliance.ps1 -OutputDirectory ./password-output
```
Saídas: CSV, JSON, HTML offline bilingue e log JSONL. Somente metadados de segurança. Nenhuma leitura de senhas, hashes, segredos, tentativa de autenticação ou alteração de contas e políticas.

## Controles e evidências
Linha de base ilustrativa independente: comprimento mínimo 14, histórico 24, complexidade exigida, criptografia reversível proibida, idade mínima 1 dia, limiar de bloqueio de 1 a 10, duração e janela de reinício de pelo menos 15 minutos; desbloqueio manual permitido (duração zero). Duração finita precisa ser maior ou igual à janela. Limiar zero desabilita bloqueio; duração e janela ficam não aplicáveis. São critérios configuráveis, não exigências universais da Microsoft ou regulatórias. O limite máximo de idade opcional não é imposto por padrão: a linha de base Microsoft não exige isoladamente rotação periódica; validar mitigadores modernos e requisitos organizacionais. O atributo individual de não expiração é um controle diferente da política geral sem expiração.

Avalia política padrão do domínio e cada Fine-Grained Password Policy (PSO). Usa evidência de política resultante explícita, sem inferir precedência ou associação a grupos. PSO ausente ou desconhecida não assume política padrão. Registra a linha de base resultante por conta separadamente e atributos PasswordNotRequired, PasswordNeverExpires e criptografia reversível. Contas desativadas mantêm achados de atributos com risco médio; idade não aplicável. Atributos não comprovam existência ou conteúdo da senha. pwdLastSet zero sem não expiração significa alteração no próximo logon, não comprova senha ausente; estados conflitantes, datas futuras ou ausentes são Unknown. Idade igual ou superior ao máximo finito e consistente da política resultante é sinal de revisão, não prova de expiração efetiva. Usa captura UTC e FILETIME exatos. Sem expiração configurada, registra idade sem inventar falha de rotação. Smartcard exige revisão própria. Tipos fora de Get-ADUser (inclusive objetos de contas de serviço gerenciadas), comportamento do token, expiração calculada e replicação entre DCs não foram validados.

A amostra deve corresponder ao DC, domínio e OU configurados, ter até 48 horas de validade e evidência relevante completa. Ausência de informação não gera Pass. Atributos individuais podem ser avaliados com evidência de conta completa mesmo sem política comprovada. Achados de configuração da política e da conta vinculada podem representar o mesmo desvio; não são incidentes únicos.

## Coletor de laboratório autorizado
Exige aprovação separada, Windows RSAT, DC e OU LAB explicitamente configurados e domínio distinto. Get-ADDomain e Get-ADOrganizationalUnit verificam escopo; Get-ADDefaultDomainPasswordPolicy e Get-ADFineGrainedPasswordPolicy leem metadados de políticas do domínio; Get-ADUser lê somente a subárvore da OU autorizada com atributos explícitos. msDS-ResultantPSO é registrado somente se coincidir com PSO coletada; ausência é Unknown. Identificadores de contas reais são GUIDs, sem nomes de usuários. Limites: 200 PSOs e 20.000 usuários; exceder limite impede decisão de conformidade. Laboratório sempre Unknown até comprovar cobertura e comportamento Windows/DC. Testado com mocks em Linux, não AD real. Proteger metadados e validar replicação, expiração real, compatibilidade RSAT e privilégio mínimo em laboratório.

## Tratamento
Confirmar política pretendida, finalidade da conta, responsável, exceções aprovadas, MFA/proteção de senha, impacto e reversão. Nunca redefinir senha, desbloquear conta, alterar política ou testar credenciais automaticamente. Achados são indicadores de revisão de metadados, não teste de robustez ou certificação.

Referências: [Política padrão](https://learn.microsoft.com/pt-br/powershell/module/activedirectory/get-addefaultdomainpasswordpolicy), [FGPP](https://learn.microsoft.com/pt-br/powershell/module/activedirectory/get-adfinegrainedpasswordpolicy), [política resultante](https://learn.microsoft.com/pt-br/windows-server/identity/ad-ds/get-started/adac/fine-grained-password-policies), [pwdLastSet](https://learn.microsoft.com/pt-br/windows/win32/adschema/a-pwdlastset), [idade máxima](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/security-policy-settings/maximum-password-age), [limiar de bloqueio](https://learn.microsoft.com/windows/security/threat-protection/security-policy-settings/account-lockout-threshold), [duração de bloqueio](https://learn.microsoft.com/en-us/windows/security/threat-protection/security-policy-settings/account-lockout-duration).
