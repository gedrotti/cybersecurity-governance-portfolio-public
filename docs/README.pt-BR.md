[English](README.md) | **Português (Brasil)**

# Padrão de documentação de projetos

Cada projeto terá README autocontido e arquivos de código, dados de teste e evidências relevantes. Estrutura proposta, somente com diretórios que contenham artefatos:

```
projects/<project-slug>/
  README.md
  README.pt-BR.md
  docs/
  data/
  src/
  tests/
  reports/
```

## Seções obrigatórias

1. Resumo executivo e problema de negócio.
2. Organização fictícia, escopo, premissas e exclusões.
3. Desenho de controles, implementação e referências.
4. Dicionário de dados e instruções de reprodução.
5. Achados, tratamento priorizado, responsáveis e resultados mensuráveis.
6. Evidências de validação, limitações e próximos passos.

## Qualidade das evidências

Registre comando ou revisão, entradas, resultado esperado e observado, data. Separe evidências simuladas de saídas de testes. Defina probabilidade, impacto, escala e cálculo de risco residual antes de apresentar resultados. Em avaliações regulatórias, registre jurisdição, data da fonte e premissas de aplicabilidade. Apenas cenários fictícios, nunca informações de empregadores ou clientes.
