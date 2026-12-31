# Verificação da edição pública

Esta edição reúne dados sintéticos, sete estudos de caso e o toolkit AD. Os originais das evidências permanecem preservados. A árvore atual mantém as evidências fictícias necessárias e exemplos selecionados; relatórios e logs históricos permanecem no snapshot público anterior. Objetos Git do histórico anterior não fazem parte desta edição. Identificadores de evidência histórica não são links para commits públicos.

Comece pelo [portfólio](../../README.pt-BR.md), [inventário](../deliverables-inventory.pt-BR.md) ou [estudos de caso](../case-studies/README.pt-BR.md). Baixe os painéis HTML e abra-os localmente. O [site bilíngue](../../website/index.html) aponta para os arquivos da edição pública.

O workflow disponibilizado executa testes portáveis, parser, Pester em Linux com rede isolada e Chromium real. A [execução registrada](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53010998129) terminou com sucesso em 31/12/2026, no commit `4fa056e6829b900c62166ee00382d1ba3f1cde75`. Nenhum job deve acessar AD real. O [manifesto](../deliverables-manifest.json) verifica a cópia atual, exceto o próprio manifesto.

```sh
python -B docs/public-release/check_public.py
```

## Resultados verificados

| Verificação | Resultado |
| --- | ---: |
| Pester nativo | 1.988 aprovados, zero falhas, ignorados ou inconclusivos |
| Parser PowerShell | 90 arquivos, zero erros |
| Testes e controles portáveis | 189 aprovados |
| Chromium nativo | 19 aprovados |

A [evidência do GitHub Actions](https://github.com/gedrotti/cybersecurity-governance-portfolio-public/actions/runs/53010998129) inclui workflow reproduzível e logs separados de PowerShell e navegador. Os resultados são sintéticos, não representam AD real, prontidão para produção ou conformidade jurídica. A verificação de acesso público é independente destes testes.

[Curadoria e acervo histórico](../deliverables-inventory.pt-BR.md).
