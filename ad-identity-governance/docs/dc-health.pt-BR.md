# Fase 11.5.4 | Diagnóstico de controladores de domínio

Módulo somente leitura compara topologia de laboratório com domínio único, autorizada explicitamente, com evidências observadas. Diagnóstico pontual, não substitui DCDiag, monitoramento de replicação nem certificação operacional.

## Reproduzir cenário fictício
PowerShell 7.5+, na pasta ad-identity-governance, com diretório de saída novo:
```powershell
pwsh -NoProfile -File ./Get-ADDomainControllerHealthAudit.ps1 -OutputDirectory ./dc-health-output
```
Abrir health.pt-BR.html ou health.en.html para diagnóstico executivo e técnico organizado por DC, domínio e resolvedor. Artefatos comuns: findings.csv, evidence.json, report.en.html, report.pt-BR.html e audit.jsonl. Cada linha contém controle, observado, referência, situação, criticidade e tratamento. Cobertura decisória não é índice de conformidade.

## Controles
* Inventário de DCs, site aprovado, GC e RODC, controladores ausentes ou não previstos; SO/build, uptime (informativos) e percentual livre do volume do sistema.
* Interfaces ativas: IPv4/IPv6 e prefixos, gateways padrão, DHCP por família, ordem dos DNSs, sufixo DNS da conexão e registro do endereço. Normaliza endereços, preserva ordem dos DNSs. Coleta de laboratório exclui IPv6 link-local das interfaces; não avalia métricas de rotas, lista global de sufixos ou duplicidade completa de IPs.
* DNS por resolvedor IPv4 explicitamente aprovado: A, AAAA, PTR IPv4 e SRV (exemplos LDAP, Kerberos, GC, site e PDC). Compara destinos e portas, não prioridade/peso, autoridade, encaminhamento, DNSSEC ou replicação da zona. Sem resolução externa, nomes arbitrários, recursão ou alterações de registros. Resposta positiva não comprova disponibilidade do DC. NoData é evidência sintética positiva de ausência; erro/sem resposta em laboratório permanece Unknown.
* Serviços essenciais NTDS, Netlogon, KDC, W32Time, DFSR, ADWS e DNS caso exigido pela referência. Publicação SYSVOL/NETLOGON, sem afirmar direitos, conteúdo ou convergência DFSR.
* Tempo: modo W32Time configurado no registro local e fonte reportada. Limite ilustrativo de desvio de 30 segundos exige medição independente confiável; o coletor real não mede o offset. Modo de registro não equivale necessariamente à política GPO efetiva.
* Replicação de entrada por parceiro e partição (domínio, configuração, esquema, DomainDnsZones, ForestDnsZones), última replicação bem-sucedida, resultado, falhas consecutivas e quantidade de registros de falha. Limite ilustrativo de 24 horas depende do agendamento real; ausência exige cobertura completa. Sem forçar replicação.
* Cinco FSMO frente aos detentores graváveis aprovados; sem transferir/tomar funções.
* Limite ilustrativo de 20% livre no volume do sistema. Limites e ordem DNS são escolhas de referência local, não imposições universais da Microsoft.

## Requisitos e limites do laboratório
Autorização separada. Windows, PowerShell 7.5+, RSAT ActiveDirectory/DnsClient, WinRM Kerberos previamente configurado e permissões para ler metadados de SO, serviços, rede, registro e SMB. Alguns comandos Windows (incluindo w32tm e consultas SMB) exigem direitos delegados/elevados; usar contexto de laboratório ou endpoint restrito aprovado, sem enfraquecer autorização. Sem armazenar credenciais. Servidor explícito, floresta de domínio único, FQDNs e sites LAB, resolvedores IPv4 privados aprovados. Rejeita domínio externo, identidade de DC fora do escopo, duplicidades, resolvedor público e consultas não aprovadas. Somente DC aprovado e descoberto recebe leitura remota e consulta de replicação. Limites: 30 DCs aprovados, 60 descobertos, 10 resolvedores, 200 consultas DNS; bloco fixo de leitura WinRM com espera de 75 segundos, sem comando arbitrário. Autenticação Kerberos normal integra acesso autorizado, não é teste de senha. Coletor deixa todas as decisões reais indeterminadas até validar cobertura e comportamento Windows; metadados permanecem visíveis. Nenhuma consulta real ao AD ou Windows ocorreu nesta fase. Relatórios reais devem permanecer privados.

Referências Microsoft: [Configuração DNS](https://learn.microsoft.com/troubleshoot/windows-server/networking/best-practices-for-dns-client-settings), [Registros SRV](https://learn.microsoft.com/troubleshoot/windows-server/networking/verify-srv-dns-records-have-been-created), [Resolve-DnsName](https://learn.microsoft.com/powershell/module/dnsclient/resolve-dnsname), [Metadados de replicação](https://learn.microsoft.com/powershell/module/activedirectory/get-adreplicationpartnermetadata), [Falhas de replicação](https://learn.microsoft.com/powershell/module/activedirectory/get-adreplicationfailure), [Windows Time](https://learn.microsoft.com/windows-server/networking/windows-time-service/windows-time-service-tools-and-settings).
