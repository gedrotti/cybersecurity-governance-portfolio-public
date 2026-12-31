# Verificação da edição pública

Esta edição reúne dados sintéticos, sete estudos de caso e o toolkit AD. Os originais das evidências permanecem preservados; apenas os prefixos de caminhos internos foram removidos das cópias dos logs. Objetos Git do histórico anterior não fazem parte desta edição. Identificadores de evidência histórica não são links para commits públicos.

Comece pelo [portfólio](../../README.pt-BR.md), [inventário](../deliverables-inventory.pt-BR.md) ou [estudos de caso](../case-studies/README.pt-BR.md). Baixe os painéis HTML e abra-os localmente. O [site bilíngue](../../website/index.html) aponta para os arquivos da edição pública.

O workflow disponibilizado executa testes portáveis, parser, Pester em Linux com rede isolada e Chromium real. Ele não comprova uma execução até que seus resultados sejam observados; nunca deve acessar AD real. O [manifesto](../deliverables-manifest.json) verifica a cópia atual, exceto o próprio manifesto.

```sh
python -B docs/public-release/check_public.py
```

Antes de liberar, validar o workflow em ambiente hospedado e confirmar que o GitHub permite acesso sem login. Não há alegação de execução nativa atual sem evidência.
