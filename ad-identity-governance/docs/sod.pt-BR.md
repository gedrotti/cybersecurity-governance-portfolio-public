# 11.4.2 — Auditoria de segregação de funções (SoD)

Status: testes fictícios e simulados aprovados. Versão 0.13.0.

## Objetivo e escopo
Identificar associações incompatíveis distribuídas entre contas da mesma pessoa. Cadastro independente vincula GUID a identificador pessoal estável. Matriz organizacional define pares não ordenados de SIDs de grupos de segurança, criticidade e responsável designado. Exemplos fictícios: solicitar e aprovar pagamentos, administrar acessos e auditar, cadastrar fornecedores e pagar, implantar e aprovar releases. Ilustra NIST SP 800-53 Rev. 5 AC-5, não certificação.

## Avaliação
Cada linha corresponde a pessoa/regra. Agregar associações diretas e primárias das contas cadastradas e preservar GUID, origem e estado. Não agrupar por nome. Dois lados observados com evidência completa geram Fail, inclusive conflito residual com conta desabilitada. Um lado observado com evidência completa gera Pass (nenhum conflito observado). Se nenhum lado for observado e não existir exceção, omitir quando evidência completa; escopo vazio é NotApplicable. Unknown representa inventário incompleto/sem vínculo, conta esperada ausente, captura vencida/futura, estado desconhecido ou exceção sem par observado. GUID observado sem vínculo invalida cobertura; SID não catalogado fica fora da matriz. Janela de 48 horas configurada na amostra. Limite de 50.000 combinações pessoa/regra.

Uma exceção registrada pode gerar Pass **somente frente à política ilustrativa** se vinculada à pessoa/regra, aprovada pelo responsável independente (diferente do titular), com contas completas e pelo menos uma habilitada, aprovada até a captura, ainda vigente e com referências de aprovação e controle compensatório. Associação de conta desabilitada prevalece. Não autentica tickets ou comprova eficácia do controle. Validar referências de forma independente. Vencimento exclusivo.

## Execução (somente fictícia)
PowerShell 7.5+, na pasta ad-identity-governance:
```powershell
pwsh -NoProfile -File ./Get-ADSoDViolations.ps1 -OutputDirectory ./sod-output
```
Pasta de saída nova. Gera findings.csv, evidence.json, report.en.html, report.pt-BR.html e audit.jsonl. CSV contém pessoa/regra, SIDs, grupos, evidências das contas, origem da associação, responsável, exceção, referências de aprovação/controle e recomendação EN/PT. Nenhuma alteração de permissões.

## Limite do laboratório autorizado (não executado)
Política privada separada, modo AuthorizedLab, domínio do laboratório e data fictícia nula; -AuthorizeLabRead, -Server (FQDN do DC) e -SearchBase (OU simples) explícitos. Exige Windows RSAT e identidade somente leitura aprovada separadamente. Reutiliza o coletor da módulo de acesso entre departamentos, com validação de domínio, grupos de segurança por SID e usuários no escopo; retorna associação direta catalogada e primaryGroupID catalogado. Adaptador descarta departamento/OU e marca evidência incompleta; todos os resultados de laboratório ficam Unknown até comprovação independente da completude. Guardas de escopo inválido executadas sem conexão real; resultados do coletor simulados. Não commitar dados reais.

## Tratamento e limitações
Confirmar funções reais, associação, acesso e responsável do processo. Segregar funções por pessoa, não apenas por conta; propor remoção ou exceção formal temporária com aprovação e controles compensatórios validados. Recertificar e preservar evidência. Sem mudança automática. Não avalia aninhamento, permissões efetivas, papéis de aplicações, execução de transações, outras florestas, distinção entre identidades humanas e não humanas, autenticidade de ticket ou funcionamento do controle compensatório. Cadastro e catálogo são declarações confiadas; vínculos incorretos podem afetar resultados. Exceção é por pessoa/regra, não por GUID individual. Cobertura significa linhas decididas/aplicáveis, não conformidade organizacional.

## Validação
826 testes Pester aprovados (82 novos, 744 regressões); 39 arquivos PowerShell analisados. Inventário fictício: 27 contas observadas, 28 GUIDs cadastrados, 25 pessoas, 8 grupos, 4 regras e 11 exceções. 31 resultados: 6 Pass (3 exceções registradas), 12 Fail (9 críticos, 3 altos), 13 Unknown. [CI de referência](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53039201275), [validação](../evidence/sod/validation.txt).

Referência: [NIST SP 800-53 Rev. 5, AC-5 Segregação de funções](https://csrc.nist.gov/CSRC/media/Projects/risk-management/800-53%20Downloads/800-53r5/SP_800-53_v5_1-derived-OSCAL.pdf#page=39).
