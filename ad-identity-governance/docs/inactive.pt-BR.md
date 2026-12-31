# Auditoria de contas inativas v0.6.0 — Fase 11.3.1
[English](inactive.md)

## Escopo e método
Auditoria de indicadores de inatividade de usuários AD. O atributo replicado lastLogonTimestamp é atualizado conforme msDS-LogonTimeSyncInterval, não sendo um registro exato do último logon. A Microsoft esclarece que lastLogon não é replicado; é necessário consultar todos os DCs e considerar o maior valor para obter o atributo preciso no domínio. Referências: [lastLogonTimestamp](https://learn.microsoft.com/pt-br/windows/win32/adschema/a-lastlogontimestamp), [intervalo de sincronização](https://learn.microsoft.com/pt-br/windows/win32/adschema/a-msds-logontimesyncinterval), [lastLogon](https://learn.microsoft.com/en-us/windows/win32/adschema/a-lastlogon).

Política fictícia: 30/60/90/180 dias (Baixa/Média/Alta/Crítica), quatro limites configuráveis e crescentes. Subtrai-se uma margem configurável de 14 dias dos dias completos em UTC para selecionar a maior faixa atingida; não é garantia de defasagem máxima nem controle obrigatório Microsoft. Com a amostra, timestamp de 44 dias alcança a faixa de 30. Entre o primeiro limite e limite mais margem, retorna Unknown. Evidência recente abaixo do primeiro limite é Pass no escopo fictício, não prova de conta segura. Timestamp zero legível na amostra não comprova que nunca houve logon; usa a criação como indicador e aplica carência configurável de 14 dias para contas novas. Ausência, leitura incompleta, datas futuras ou logon anterior à criação impedem Pass/Fail. Contas desabilitadas são N/A neste módulo, não necessariamente seguras.

Exceções vinculadas ao GUID imutável, responsável, justificativa, aprovação explícita e data de vencimento à meia-noite UTC do início da data. Somente candidata fictícia com evidência completa e exceção aprovada vigente fica N/A; vencidas ou não aprovadas não suprimem achados. Exceção não mascara evidência ausente. Faixas de risco expressam priorização, não gravidade de exploração. Confirmar responsável, necessidade, dados por DC e controle de mudanças antes do tratamento manual. Sem desabilitar, excluir, redefinir senhas ou alterar grupos.

## Execução
PowerShell 7.4+, nesta pasta, diretório de saída novo com pai existente:
```powershell
pwsh -NoProfile -File ./Get-ADInactiveAccounts.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0){throw 'Test gate failed'}
```
Data fixa da amostra: 30/12/2026 UTC; 22 contas fictícias. HTML EN/PT, CSV, JSON e log JSONL de conclusão. [Validação](../evidence/inactive/validation.txt), [Pester](../evidence/inactive/pester.log), [parser](../evidence/inactive/parser.log), [HTML inglês](../evidence/inactive/demo/report.en.html), [HTML português](../evidence/inactive/demo/report.pt-BR.html).

## Coletor autorizado de laboratório (não testado em Windows)
Exige autorização separada, Windows RSAT, identidade somente leitura, política privada AuthorizedLab com fixtureAsOfDate nula, FQDN do DC e DN simples de OU. Confirma domínio; Get-ADUser lê usuários na OU/subárvore, até 20.000 (rejeita excesso). Um único DC; sem agregação de lastLogon por DC, validação de saúde da replicação ou do intervalo de sincronização. Timestamp positivo é indicador; ausência/zero é leitura desconhecida; data de criação sem fuso explícito é desconhecida. Inventário sempre incompleto, com linha de escopo; sem Pass/Fail real ou exceção de conta habilitada não verificada. Erros de consulta interrompem execução em vez de gerar resultado parcial. Desabilitadas observadas ficam fora do escopo. Não mede uso de contas de serviço, logons em cache, nuvem, aplicações ou contexto de negócio. Sem garantia de prontidão operacional. Não gravar dados reais no portfólio.

11.2.4 e 11.3.1 homologadas (30/12/2026).
