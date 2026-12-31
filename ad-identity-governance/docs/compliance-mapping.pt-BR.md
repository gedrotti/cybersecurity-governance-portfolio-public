# Fase 11.6.2 | Mapeamento de evidências e controles

[English](compliance-mapping.md)

O módulo offline AD-IGT encaminha observações fictícias dos 21 módulos de auditoria homologados a controles candidatos de três frameworks. Reutiliza o leitor de riscos homologado para validar evidências originais, marcadores de conclusão e hashes; não aceita resumo de riscos não verificado como entrada. Sem AD, consultas de rede, alterações, remediação ou orquestração.

## Reproduzir

PowerShell 7.5+; executar em ad-identity-governance. A pasta de saída deve ser nova e ter diretório pai existente.

```powershell
pwsh -NoProfile -File ./Get-ADComplianceMapping.ps1 -OutputDirectory ./mapping-output
```

Subconjunto explícito (as outras 20 fontes permanecem ausentes):

```powershell
./Get-ADComplianceMapping.ps1 -EvidencePath ./evidence/dc-health/demo/evidence.json -OutputDirectory ./mapping-dc-only
```

Utilizar apenas evidências realmente fictícias; rótulo Fixture não comprova anonimização. Não aceita modo real ou AuthorizedLab. Arquivo padrão ausente interrompe execução; subconjunto fornecido deliberadamente aparece como PartialSources. Não exige RSAT. Entradas exigem audit.jsonl adjacente com conclusão válida, como na Fase 11.6.1.

## Escopo e desenho

Catálogo versionado [config/compliance-mapping.json](../config/compliance-mapping.json) fixa ISO/IEC 27001:2022 Anexo A, NIST CSF 2.0 e CIS Controls v8.1. Seleciona 24 referências candidatas (10, 5 e 9 respectivamente); não constitui catálogo integral de qualquer framework. Usa rótulos temáticos e justificativas originais, sem reprodução de texto normativo ou crosswalk oficialmente endossado.

Cada módulo tem exatamente uma referência candidata por framework. Cada observação pode ser encaminhada a essas referências, com base ModuleContextOnly, módulo/ID original, status, criticidade, campos de prioridade, evidência, recomendação, justificativa contextual bilíngue e SHA-256 da fonte. A relação é temática por módulo, não afirma que cada verificação testa individualmente o controle. Por exemplo, a auditoria de DC inclui saúde operacional e DNS, além de configuração; SoD é relacionado à governança de funções CIS, não a uma salvaguarda específica de SoD. Metadados de política de senha não medem unicidade ou força. Objetos de computadores não comprovam inventário físico completo.

Filas de revisão por controle candidato, não estados de conformidade:
- PotentialGap: pelo menos uma observação Fail relacionada; investigar pertinência ao controle e evidências.
- EvidenceGap: sem Fail, pelo menos um Unknown; completar evidências.
- MissingSources: sem Fail ou Unknown, porém uma ou mais fontes esperadas ausentes.
- PositiveObservationsOnly: ao menos um Pass, sem Fail, Unknown ou fontes ausentes; ainda não comprova conformidade.
- NoApplicableObservations: todas as fontes esperadas presentes, apenas NotApplicable. Não determina aplicabilidade do framework.

Cobertura de fontes registra módulos presentes versus esperados por controle. Controle sem nenhuma fonte tem contagens e cobertura decisória nulas, não risco zero. Lista de ausentes permanece visível mesmo quando a fila é PotentialGap. Cobertura decisória considera apenas observações aplicáveis recebidas, não cobertura do framework. Cada achado é contado uma vez globalmente por módulo/ID, e três vezes apenas como associações distintas. Não contar vínculos como riscos únicos; sobreposição de módulos não identifica entidades ou incidentes únicos. Não gera score de conformidade, certificação, opinião de auditoria, eficácia de controle ou Declaração de Aplicabilidade. Avaliador humano precisa examinar requisitos exatos, escopo, tratamento de riscos e evidência pertinente. O texto integral ISO exige acesso apropriado; validar associação proposta contra edição licenciada e SoA da organização antes do uso operacional.

## Referências

- [ISO/IEC 27001:2022, edição oficial](https://www.iso.org/standard/27001) e [orientação de auditoria ISO sobre Anexo A](https://committee.iso.org/files/live/sites/jtc1sc27/files/resources/ISO-IECJTC1-SC27-WG1_N3297_Auditing%20Practices%20Note%20-%20Annex%20A.pdf). Identificadores conferidos também na [SoA pública da Euronext Clearing](https://www.euronext.com/sites/default/files/2025-12/Euronext%20Clearing%20SoA%20-%20ISO27001.pdf), sem adotar suas decisões de aplicabilidade.
- [NIST CSF 2.0, Apêndice A](https://nvlpubs.nist.gov/nistpubs/CSWP/NIST.CSWP.29.pdf), especialmente PR.AA, PR.PS e ID.AM.
- [CIS Controls Navigator v8.1](https://www.cisecurity.org/controls/cis-controls-navigator), salvaguardas selecionadas dos controles 1, 4, 5 e 6. Não infere grupo de implementação, prazos ou procedimentos completos de avaliação CIS.

## Saídas e integridade

Valida catálogo, IDs de controles conhecidos e versionados, exatamente três frameworks distintos por módulo aprovado, ausência de controles não utilizados, duplicidades e associações desconhecidas, JSON UTF-8 limitado e chaves duplicadas, escopo e marcadores das fontes. Registra SHA-256 da política e de evidências/marcadores. Hash auxilia rastreabilidade, não autentica origem ou autorização.

Seis saídas: mapping.json, finding-mapping.csv, control-summary.csv, mapping.en.html, mapping.pt-BR.html e audit.jsonl. HTML agrupado por framework com links de idioma, critérios expansíveis, referências oficiais e evidências offline; CSV protege prefixos comuns de fórmula, HTML codifica texto. JSON preserva evidências; não inserir dados reais neste processo fictício. Nunca sobrescreve saída existente; conferir marcador de conclusão, pois falhas de escrita podem deixar saída parcial.

## Validação

[Evidências](../evidence/compliance-mapping/validation.txt), [resumo](../evidence/compliance-mapping/summary.json), [Pester](../evidence/compliance-mapping/pester.log), [parser](../evidence/compliance-mapping/parser.log). Fase 11.6.1 homologada pelo proprietário; Fase 11.6.2 aguarda aceite individual. Sem acesso produtivo, merge, publicação ou tarefa recorrente.
