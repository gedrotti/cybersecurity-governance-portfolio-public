# Scope and third-party notices

**English** | [Português (Brasil)](#português-brasil)

The [MIT License](LICENSE) (SPDX: MIT) applies to original code, documentation, fictional sample data and original example outputs in this public portfolio, to the extent the copyright holder has rights to grant. Retain the copyright and permission notices when redistributing copies or substantial portions.

The license does not grant rights to third-party materials, product names, logos or trademarks, or imply endorsement. External references, including ISO/IEC standards, NIST publications, EU legislation, and Microsoft documentation, remain subject to their applicable rights and terms. The portfolio uses original educational mappings and references; it does not distribute licensed ISO control text or claim certification. The separate private repository is not covered by this grant.

## Tools and dependencies

These external components are used by the execution, chart generation or validation workflow; they are not vendored as dependency distributions. Their own licenses and notices apply, including those of transitive dependencies.

| Component | Use | Upstream terms |
| --- | --- | --- |
| Python | Project scripts and validation | [License](https://docs.python.org/3/license.html) |
| PowerShell | Synthetic AD toolkit and tests | [License](https://github.com/PowerShell/PowerShell/blob/master/LICENSE.txt) |
| Microsoft ActiveDirectory module / RSAT | Optional authorized environment integration; not required for synthetic tests | [Microsoft documentation](https://learn.microsoft.com/en-us/powershell/module/activedirectory/) |
| Node.js | Website checks | [License](https://github.com/nodejs/node/blob/main/LICENSE) |
| Pester 5.7.1 | PowerShell testing | [License](https://github.com/pester/Pester/blob/5.7.1/LICENSE) |
| Playwright for Python 1.62.0 | Browser testing | [License](https://github.com/microsoft/playwright-python/blob/main/LICENSE) |
| Chromium | Browser testing | [License](https://chromium.googlesource.com/chromium/src/+/main/LICENSE) |
| Matplotlib 3.10.8 | Chart generation | [License](https://matplotlib.org/stable/project/license.html) |
| DejaVu Sans | Font referenced in generated SVG charts | [License](https://dejavu-fonts.github.io/License.html) |
| GitHub Actions checkout, setup-python, setup-node v4 | CI automation | [checkout](https://github.com/actions/checkout), [setup-python](https://github.com/actions/setup-python), [setup-node](https://github.com/actions/setup-node) |

This inventory covers direct tools observed in the repository; it is not an exhaustive third-party dependency audit or a software bill of materials.

## Português (Brasil)

A [licença MIT](LICENSE) (SPDX: MIT) aplica-se ao código, à documentação, aos dados fictícios e aos resultados de exemplo originais deste portfólio público, na medida dos direitos que o titular pode conceder. Preserve os avisos de direitos autorais e de permissão ao redistribuir cópias ou partes substanciais.

A licença não concede direitos sobre materiais de terceiros, nomes de produtos, logotipos ou marcas, nem implica endosso. Referências externas, incluindo normas ISO/IEC, publicações NIST, legislação europeia e documentação Microsoft, permanecem sujeitas aos direitos e termos aplicáveis. O portfólio utiliza mapeamentos educacionais originais e referências; não distribui textos licenciados de controles ISO nem afirma certificação. O repositório privado separado não é abrangido por esta concessão.

As ferramentas e dependências externas estão listadas na tabela acima, com links para seus termos de origem. Suas próprias licenças e avisos se aplicam, inclusive aos componentes transitivos. Não são distribuídas como pacotes de dependências neste repositório. O inventário abrange ferramentas diretas observadas e não constitui uma auditoria exaustiva ou SBOM.
