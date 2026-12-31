# Fase 11.5.3 | Auditoria de conformidade de computadores AD

Compara objetos de computadores no diretório com inventário aprovado por GUID e linha de base por função. Somente leitura; não mede conformidade efetiva dos endpoints.

## Reproduzir cenário fictício
PowerShell 7.5+, na pasta ad-identity-governance, com diretório de saída novo:
```powershell
pwsh -NoProfile -File ./Get-ADComputerCompliance.ps1 -OutputDirectory ./computer-output
```
Política e snapshot fictícios. Gera findings.csv, evidence.json, report.en.html, report.pt-BR.html e audit.jsonl. Cada avaliação inclui observado, esperado, situação, criticidade, código e recomendação. Cobertura decisória não é índice de conformidade.

## Controles
* Inventário: GUID esperado ausente em escopo completo, ativo não cadastrado, estado habilitado/desabilitado frente ao aprovado.
* Função e OU: estação, servidor e controlador de domínio conforme cadastro independente, OU pai explícita e indicador de conta DC. Reconhece DC gravável e RODC pelos atributos de conta. Não diagnostica saúde do DC.
* SO: pares exatos de operatingSystem e operatingSystemVersion aprovados. Metadados podem estar desatualizados; confirmar versão real, patches e suporte do fabricante com inventário externo. Sem afirmação automática de fim de suporte.
* DNS: dNSHostName frente ao nome e domínio aprovados; duplicidade entre registros completos. Unicidade exige evidência completa no escopo. Sem consulta DNS ou IP.
* Atividade: lastLogonTimestamp é aproximado e replicado. Limite ilustrativo de 90 dias com margem configurável de 14 dias; não prova desuso.
* Idade de senha de máquina: pwdLastSet, limite ilustrativo de revisão de 60 dias; não coleta senha nem hash e não comprova quebra de canal seguro. Zero é diferente de indisponível, futuro ou anterior à criação; carência de 14 dias para zero em ativos novos. Contas desabilitadas têm controles de atividade não aplicáveis. Limites são escolhas locais ilustrativas, não imposições da Microsoft.

## Requisitos e limites do laboratório
Somente após autorização adicional: Windows com RSAT ActiveDirectory e política AuthorizedLab preparada separadamente. Servidor de laboratório explícito, domínio correspondente, OU=LAB-MANAGED e CNs simples com prefixo LAB. Consulta Get-ADComputer paginada, limitada à subárvore; acima de 20.000 registros, GUID duplicado, DN fora do escopo e falha de leitura interrompem a coleta. Sem contato com endpoints, consultas DNS, tentativas de autenticação, alterações ou automação recorrente. Coletor mantém todas as decisões de laboratório indeterminadas até validar cobertura; metadados ficam disponíveis. Mocks não substituem validação Windows/AD.

Referências Microsoft: [Get-ADComputer](https://learn.microsoft.com/powershell/module/activedirectory/get-adcomputer), [lastLogonTimestamp](https://learn.microsoft.com/windows/win32/adschema/a-lastlogontimestamp), [pwdLastSet](https://learn.microsoft.com/troubleshoot/windows-server/windows-security/data-collection-for-troubleshooting-secure-channel-issues), [flags DC e RODC](https://learn.microsoft.com/troubleshoot/windows-server/identity/replication-error-8453).
