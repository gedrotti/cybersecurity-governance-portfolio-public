# 11.4.5 — Auditoria de classificação em OUs

Versão 0.16.0. Validação fictícia e simulada.

## Objetivo
Comparar o local imediato de um objeto com classificação independente e posicionamento aprovado. A política ilustrativa separa Financeiro, RH, TI, contas ADM0/1/2, contas de serviço (incluindo MSA/gMSA), usuários desativados, estações, servidores, controladores de domínio e grupos de segurança/distribuição. No AD DS as OUs permitem delegação administrativa. A Microsoft distingue os contêineres padrão Users e Computers das OUs, que podem receber vínculos diretos de GPO. O desenho de OUs e os nomes ADM são exemplos, não convenções obrigatórias da Microsoft.

## Decisão
Exige captura fictícia completa e atual (validade configurável de 48 horas), DN simples legível, classificação independente, classe compatível e indicadores relevantes de conta/DC/grupo. O local imediato deve coincidir exatamente, sem distinção de maiúsculas; OU aninhada ou de nome parecido não é implicitamente autorizada. A política permite vários destinos explícitos por classificação, sem compartilhamento entre classificações neste modelo de segregação. Nome, OU, sistema operacional ou adminCount isolados não definem classificação. Os indicadores da amostra são evidências independentes fictícias. Classificação conflitante/desconhecida, posição ilegível, inventário de OU atual/de destino ausente ou condição reservada desconhecida geram Unknown. Objetos reservados comprovados ficam retidos como NotApplicable. Desvio comprovado, contêineres padrão Users/Computers ou raiz do domínio geram Fail. Prioridade alta em classes ou indicadores sensíveis (privilégio, serviço, servidor e DC) e certos indicadores de proteção/privilégio desconhecidos. Pass comprova apenas posição observada em relação à política; não comprova direitos efetivos, GPO aplicada, hardening ou saúde da conta. Um achado por objeto; exceções exigem revisão aprovada separada. Sem movimentação automática.

## Execução fictícia
PowerShell 7.5+, na pasta ad-identity-governance:
```powershell
pwsh -NoProfile -File ./Get-ADOUCompliance.ps1 -OutputDirectory ./ou-compliance-output
```
Pasta nova; CSV, JSON, HTML PT/EN autônomos e log JSONL. Evidência: GUID, DN, local atual e destinos explícitos, classe de diretório, classificação independente, estado, indicadores de privilégio/DC/sistema, categoria, completude e recomendação bilíngue.

## Laboratório sujeito a autorização separada (não executado)
Windows RSAT, política privada AuthorizedLab, domínio e SID do laboratório, fixtureAsOfUtc nulo, -AuthorizeLabRead explícito, FQDN do DC e OU simples. Até 2.000 objetos e 2.000 OUs na subárvore, interrompendo ao exceder o limite. Consultas somente leitura em um DC. UAC indica estado ativo/DC, groupType categoria, adminCount e indicadores reservados/sistema são observações. Sem cadastro de classificação nem comprovação de leitura/completude, todos os resultados de laboratório permanecem Unknown. DNs complexos/escapados ou fora do escopo interrompem a coleta. A restrição à OU exclui contêineres padrão no nível do domínio, testados apenas na amostra fictícia. Sem conexão real, consulta GPO/ACL ou alteração. Não commitar configurações e evidências reais.

## Tratamento
Confirmar responsável e classificação em IGA/RH/CMDB, destino existente e exceções aprovadas. Avaliar vínculos e herança GPO, delegação, dependências de aplicações, replicação e impacto, especialmente para contas privilegiadas e DCs. Obter aprovação e plano de reversão, validar acesso e política depois da mudança. Sem Move-ADObject, escrita no diretório ou remediação automática.

## Evidências
[CI de referência](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53039201275), [validação](../evidence/ou-compliance/validation.txt). 1.072 testes Pester aprovados (93 novos, 979 regressões); 48 arquivos PowerShell analisados sem erros. Amostra: 41 objetos; 11 Pass, 14 Fail (5 altos, 9 médios), 14 Unknown e 2 retidos. Cobertura decisória 64,10%, não conformidade. Referências: [Microsoft, delegação por OU](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/delegating-administration-by-using-ou-objects), [Microsoft, contêineres padrão](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/delegating-administration-of-default-containers-and-ous), [Get-ADObject](https://learn.microsoft.com/en-us/powershell/module/activedirectory/get-adobject).
