# Fase 11.3.5 | Auditoria do ciclo de vida de identidades

Versão 0.10.0. Reconcilia registros independentes de RH autorizados com usuários AD. Trata-se de auditoria, não fluxo de provisionamento. A orientação sobre Joiner, Mover e Leaver da Microsoft Entra inspira o modelo conceitual; não usa produto nem APIs Entra.

## Regras de decisão

* Cadastro independente: employeeID esperado, evento, vigência UTC, GUID vinculado, departamento, OU imediata, DNs dos grupos diretos obrigatórios e permitidos, e grupos anteriores em Mover. São permitidos vários GUIDs aprovados por pessoa se evento e data coincidirem. Joiner pode ter GUID nulo antes de provisionar, um registro sem vínculo por pessoa. Coincidências de employeeID são candidatos, nunca vínculo automático: candidato único ou múltiplo = Unknown. Conta adicional habilitada de pessoa conhecida com GUID não aprovado em amostra completa = Alta; identidade não reconhecida = Unknown, não prova de conta órfã.
* Prazos demonstrativos configuráveis: Joiner 24h, Mover 48h e Leaver imediato (0h). Escolhas locais, não requisitos Microsoft. No prazo ou após ele, desvios observados são sinalizados; pendências esperadas enquanto a janela estiver aberta = Unknown. Joiner habilitado antes da admissão e grupos não autorizados (fora dos grupos anteriores do Mover) após vigência exigem revisão imediata. Eventos futuros Mover/Leaver = N/A, sem julgar função anterior. Joiner futuro desabilitado = N/A; estado desconhecido = Unknown.
* Joiner: conta esperada não observada após prazo = Alta apenas com amostra completa e sem candidato se GUID não vinculado. Revisar estado, employeeID, departamento, OU e grupos diretos. Mover: grupos antigos fora da lista atual, obrigatórios ausentes e atributos divergentes. Grupo anterior ainda aprovado não é obsoleto. Leaver: habilitado após prazo = Crítica; grupo direto fora da lista de retenção = Alta. Conta de desligado ou movido não observada = Unknown, não comprova exclusão.
* Maior risco observado prevalece. Sem desvio e com lacunas/prazo aberto = Unknown; conformidade sintética delimitada = Pass; eventos futuros conforme acima = N/A. Evidência positiva fictícia pode gerar Fail mesmo com outras lacunas; ausência de grupo obrigatório só é inferida com captura completa. Em laboratório, eventos ativos permanecem Unknown; não há Pass. Exibe até 12 achados prioritários por registro, total, atributos esperados/observados e prazos. Não exporta employeeID efetivo nos achados; cadastro privado é sensível.
* Comparação por DN exato de grupos diretos, sem diferenciar maiúsculas; não calcula acesso efetivo nem resolve SID estável. Renomeações exigem reconciliação de política. Grupos aninhados/primário e outros sistemas estão fora do escopo.

## Execução e evidências

Na pasta ad-identity-governance, PowerShell 7.5+ (datas JSON estritas):
```powershell
pwsh -NoProfile -File ./Get-ADIdentityLifecycleAudit.ps1 -OutputDirectory ./audit-output
Import-Module Pester -RequiredVersion 5.7.1
$r=Invoke-Pester -Path ./tests -PassThru -Output Detailed
if($r.FailedCount -or $r.TotalCount -eq 0 -or $r.SkippedCount -or $r.InconclusiveCount){throw 'Test gate failed'}
```
[Validação](../evidence/lifecycle/validation.txt), [Pester](../evidence/lifecycle/pester.log), [parser](../evidence/lifecycle/parser.log), [HTML EN](../evidence/lifecycle/demo/report.en.html), [HTML PT](../evidence/lifecycle/demo/report.pt-BR.html). CSV, JSON e JSONL disponíveis.

## Laboratório e limitações

Autorização separada, Windows RSAT, identidade de leitura com privilégio mínimo, cadastro independente privado AuthorizedLab, FQDN de um DC e DN de OU simples explícito. Consulta um DC e usuários delimitados (20.000 no máximo), valida domínio/SID/OU, lê employeeID, departamento, OU imediata e memberOf direto no domínio verificado; limita evidência a 500 grupos e marca sempre incompleta. Sem API real de RH/IGA, vínculo automático, expansão de grupos, alteração de contas, revogação de sessões/tickets, replicação ou histórico de mudanças. Representa o último evento aprovado, não trilha histórica ou eventos múltiplos. Não publicar dados reais; confirmar com RH e responsáveis antes de tratamento aprovado. Sem homologação de produção.

Microsoft: [Lifecycle workflows](https://learn.microsoft.com/en-us/entra/id-governance/what-are-lifecycle-workflows), [implantação do ciclo de vida](https://learn.microsoft.com/en-us/entra/architecture/governance-deployment-employee-lifecycle).
11.3.4 e 11.3.5 homologadas (30/12/2026).
