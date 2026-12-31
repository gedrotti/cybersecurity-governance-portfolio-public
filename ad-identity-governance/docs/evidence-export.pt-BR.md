# Fase 11.6.7 — Exportação e verificação de evidências

Exporta os envelopes originais fictícios e seus marcadores de conclusão, com a política de risco validada. Dashboards, comparações e planos de tratamento continuam sendo saídas separadas dos módulos anteriores; esta fase reúne fontes originais, não relatórios derivados como se fossem evidências primárias. Sem coleta no AD, chamadas de rede, execução de mudanças, orquestração ou publicação.

A exportação cria cópias locais limitadas, reaproveita o leitor de risco homologado para validar esquema, identidade do módulo, marcador e totais, e preserva os bytes. O ZIP portátil contém manifesto canônico (esquema v1), política e pares sources/<módulo>/evidence.json e sources/<módulo>/audit.jsonl. O manifesto lista tamanho e SHA-256 de cada arquivo de conteúdo, escopo dos 21 módulos, fontes ausentes, totais e hash da política. O manifesto não lista a si mesmo como conteúdo. O ZIP é reaberto e revalidado antes da saída final. O diretório novo contém evidence.zip e receipt.json; o recibo é escrito por último. Falhas de escrita podem deixar saída incompleta: exija recibo de sucesso e verifique o ZIP efetivamente.

## Reprodução (PowerShell 7.5+)
```powershell
./Export-ADAuditEvidence.ps1 -OutputDirectory ./arquivo-completo
./Export-ADAuditEvidence.ps1 -EvidencePath ./evidence/dc-health/demo/evidence.json -OutputDirectory ./arquivo-parcial
./Export-ADAuditEvidence.ps1 -VerifyArchive ./arquivo-completo/evidence.zip
# Usar hash obtido independentemente por canal confiável:
./Export-ADAuditEvidence.ps1 -VerifyArchive ./arquivo-completo/evidence.zip -ExpectedArchiveSha256 $hashConfiavel
Invoke-Pester ./tests/EvidenceExport.Tests.ps1
Invoke-Pester ./tests
```

A verificação cria cópia temporária privada e limitada, checa nomes, duplicatas, tamanhos e manifesto, e executa novamente o leitor de risco; não extrai caminhos arbitrários do ZIP. Limites: 21 fontes, 16 MiB por evidência, 64 KiB por marcador/política/manifesto, 128 MiB expandidos e 44 entradas ZIP; rejeita destinos existentes, caminhos UNC e pontos de reanálise. Use sistema de arquivos local confiável. Recibo armazenado ao lado do ZIP não é âncora de confiança independente. SHA-256 detecta alterações em relação a referência confiável; uma substituição coerente de ZIP e manifesto pode passar na validação interna. Não há assinatura digital, identidade autenticada, carimbo temporal confiável, criptografia ou garantia de cadeia de custódia. Registros fictícios originais não são anonimizados. Não há autorização de dados de produção.

Evidências em evidence/evidence-export/. Homologada pelo proprietário em 31/12/2026, com autorização da Fase 11.6.8. Não mesclar ou publicar sem autorização separada.
