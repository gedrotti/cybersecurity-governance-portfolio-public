# Auditoria de contas órfãs v0.7.0 — Fase 11.3.2
[English](orphan.md)

## Objetivo e evidência
Identificar desvios de responsabilidade e vínculo organizacional em objetos de usuário AD habilitados. A Microsoft define employeeID como identificador do empregado; Get-ADUser consulta atributos de usuários em escopo delimitado. Referências: [employeeID](https://learn.microsoft.com/en-us/windows/win32/adschema/a-employeeid), [Get-ADUser](https://learn.microsoft.com/en-us/powershell/module/activedirectory/get-aduser). Atributo do diretório não é registro de RH nem prova de abandono da identidade.

Cadastro independente e aprovado, vinculado pelo GUID imutável: tipo (Human / Service / Shared / Emergency), departamento esperado, employee ID e situação de vínculo para humanos, responsável humano registrado e aprovação explícita de ausência de gestor para humanos, como executivos. Cadastro de exemplo fictício, sem conexão com RH/IGA. Mais de uma conta por pessoa é permitida quando os GUIDs estão registrados; situações de vínculo contraditórias para a mesma pessoa são rejeitadas. Não inferir tipo por nome; categorias não humanas somente em objetos de usuário, sem descoberta de gMSA.

| Indicador | Decisão na amostra completa |
|---|---|
| Conta habilitada vinculada a pessoa desligada | Falha crítica, confirmar com RH e solicitar revisão autorizada de offboarding |
| Responsável ausente, desabilitado, desligado, não humano ou autoatribuição | Falha alta, revisar responsável e dependências |
| Conta não registrada em cadastro completo | Falha alta, não prova de conta órfã |
| Gestor ausente/divergente, employee ID ou departamento divergente | Falha média (maior se gestor desabilitado ou autogestão) |
| Vínculo desconhecido/afastamento, gestor ou responsável fora da captura, leitura incompleta | Unknown; sem presumir ausência/desligamento |
| Ausência de gestor explicitamente aprovada | Permitida se demais evidências conferem |
| Correspondência das verificações delimitadas | Pass, não prova de segurança integral |
| Conta desabilitada | N/A; acesso residual fica para outro módulo |

Desvios observados podem coexistir com indicadores desconhecidos; Pass/Fail somente em escopo e conta fictícios completos. Referência a gestor fora do inventário é não resolvida, não conta excluída. Responsável deve ser humano habilitado, vínculo ativo e employee ID correspondente; caso contrário, revisar. Departamento cadastral ausente é Unknown. Autorreferências são verificadas; ciclos de múltiplos gestores, confirmação real de vínculo, atualização do cadastro, reconciliação inversa e acessos efetivos não são avaliados. Sem correção automática: não desabilitar, excluir, atribuir responsável ou revogar acessos.

## Execução e evidências
PowerShell 7.4+, diretório de saída novo com pai existente:
```powershell
pwsh -NoProfile -File ./Get-ADOrphanAccounts.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0){throw 'Test gate failed'}
```
28 objetos de usuário fictícios e 27 registros de cadastro; HTML EN/PT, CSV, JSON e log JSONL. [Validação](../evidence/orphan/validation.txt), [Pester](../evidence/orphan/pester.log), [parser](../evidence/orphan/parser.log), [HTML EN](../evidence/orphan/demo/report.en.html), [HTML PT](../evidence/orphan/demo/report.pt-BR.html).

## Coletor autorizado de laboratório
Autorização separada, identidade Windows RSAT somente leitura, política privada AuthorizedLab com cadastro independente, FQDN do DC e DN simples de OU explícita. Um único DC, objetos de usuário no escopo (limite 20.000, excesso rejeitado), DNs de gestores não vazios resolvidos apenas entre objetos capturados. Sem consulta externa ao RH ou outros domínios. Atributos vazios/ilegíveis ficam desconhecidos; contas habilitadas de laboratório ficam Unknown pela completude não verificada; desabilitadas N/A. Falhas de coleta interrompem. Não gravar dados reais no portfólio. Sem teste real Windows/RSAT/AD ou garantia operacional.

11.3.1 e 11.3.2 homologadas (30/12/2026).
