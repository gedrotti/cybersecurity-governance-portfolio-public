[English](README.md) | **Português (Brasil)**

# Site profissional | Prévia bilíngue

[Abra o portfólio online](https://gedrotti.github.io/cybersecurity-governance-portfolio-public/) para explorar os painéis diretamente. A abertura apresenta três decisões de negócio e um resumo visual derivado do painel de riscos, com dados inteiramente fictícios. Os sete estudos de caso e o toolkit AD continuam disponíveis.

Para a prévia offline, baixe [index.html](index.html) e abra localmente. A imagem está incorporada; não são necessárias fontes externas, rastreadores, cookies ou conexões automáticas. Links externos para documentos abrem o repositório público. Consulte o [portfólio](../README.pt-BR.md) e o [inventário](../docs/deliverables-inventory.pt-BR.md).

Inglês é o padrão. PT-BR alterna para português brasileiro; EN retorna ao inglês. Metadados, rótulos acessíveis, títulos, descrições, métricas e contagens acompanham o idioma; o filtro selecionado permanece. Os oito links de documentação alternam conforme o idioma, enquanto links de artefatos identificam explicitamente EN/PT-BR quando aplicável. Sem JavaScript, o conteúdo em inglês e todos os resultados continuam acessíveis.

## Validação

[Evidência da validação](showcase-validation.json)

* `node website/tests/check.js`: contrato original de navegação e idioma.
* `python website/tests/showcase_check.py`: vínculos entre projetos e entregas, métricas e controles estáticos.
* `python website/tests/browser_check.py /path/to/chromium`: validação de navegador, quando Playwright/Chromium disponíveis. Revisão visual desktop/celular e assistiva continua necessária.

Casos fictícios não comprovam implantação real, certificação ou conformidade jurídica. Nenhuma ferramenta de analytics está incorporada. Noindex não é controle de acesso.

## GitHub Pages

[Portfólio hospedado](https://gedrotti.github.io/cybersecurity-governance-portfolio-public/) renderiza diretamente os seis relatórios HTML bilíngues selecionados. A prévia para download acima permanece inalterada. Gere a publicação com `python website/build_pages.py /caminho/para/saida-vazia` e valide com `python website/tests/check_pages.py`. Publique somente os arquivos gerados na raiz da branch dedicada `gh-pages`, após revisão. Scripts executáveis separados, fixtures, logs brutos e arquivos do repositório privado não são publicados. A orientação noindex original é preservada; noindex não é controle de acesso.
