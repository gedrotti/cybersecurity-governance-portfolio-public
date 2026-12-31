[English](README.md) | **Português (Brasil)**

# Automação de Revisão de Acessos

## Problema

AVI necessita de revisão auditável de acessos a aplicações. Achados priorizam, mas não substituem decisão de negócio nem comprovam tratamento. Ferramenta offline Python 3.10+ reutiliza catálogo, inventário, concessões, SoD e verificador da Fase 02; sem conectores reais, credenciais, dados de empresas, alterações externas ou dependências.

## Fluxo

1. Gera fila determinística para todas as concessões ativas, inclusive sem desvios, excluindo revogadas.
2. Vincula data, bytes das entradas e versão de implementação via SHA-256. Conflitos SoD são atribuídos a ambas as concessões; achados e concessões sinalizadas são contados separadamente.
3. Atribui revisor fictício dono da aplicação; flags não aprovam nem revogam automaticamente; registro não autentica pessoas.
4. Decisões explícitas RETAIN (manter), REVOKE (revogar), INVESTIGATE (investigar). Manutenção exige confirmação gerencial e nenhuma flag pendente; exceções fora do escopo.
5. Exige revisor correto e independente do titular, data, justificativa e snapshot correspondente. Sem resposta: PENDING (pendente).
6. Separa instruções de revogação de evidência simulada de conclusão; verificador distinto confirma remoção após decisão. Nenhuma alteração real.
7. Exporta fila, decisões, ações e KPIs locais/sintéticos.

## Reprodução

Da pasta do projeto, com Fase 02 ao lado:

```sh
python3 src/review.py queue --out work-queue
python3 src/review.py evaluate --decisions data/sample_decisions.csv --closures data/sample_closures.csv --out work-results
python3 -m unittest discover -s tests -v
```

Use diretórios novos. A fila gera modelo de decisão vazio; preencha explicitamente ou deixe/remova linhas não concluídas. [Dados](data/README.pt-BR.md) e [evidências](reports/README.pt-BR.md); saídas em reports/sample/.

## Limites

Snapshot 29/12/2026, avaliação simulada 05/01/2027; prazo de resposta 10 dias úteis (sem feriados). Questões críticas exigem escalação imediata conforme Fase 02. SLAs de tratamento e conclusão real não são calculados. Identificadores e atestações fictícios não comprovam autenticação, autorização, necessidade, remoção ou independência. Não há exceções aprovadas, ativação PAM, integração IdP ou armazenamento de produção.

## Aceitação

Fila e avaliação reproduzíveis, decisões explícitas, rejeição segura de registros inválidos, ações e métricas separando decisão de tratamento simulado verificado, testes e aprovação antes do merge/publicação.
