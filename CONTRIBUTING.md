**English** | [Português (Brasil)](CONTRIBUTING.pt-BR.md)

# Contribution and change control

## Workflow

1. Define a scoped change or issue with acceptance criteria.
2. Create a dedicated branch (for example, `feature/iam-framework`).
3. Use meaningful English commit messages, such as `docs: define IAM control ownership`.
4. Review data sensitivity, sources, assumptions, and test results.
5. Open a pull request with summary, validation evidence, limitations and next steps.
6. Obtain repository owner approval before merging feature work or changing repository visibility.

The initial repository bootstrap may be committed directly to the default branch. Subsequent feature development follows the branch and review workflow. These are documented operating rules; technical branch protection is not yet configured.

## Security and data handling

* Use invented names, identities, systems, suppliers, and data.
* Never commit credentials, API tokens, private keys, production exports or employer/customer information.
* Do not target external systems or run tests outside authorized environments.
* Cite authoritative sources and respect copyright; do not reproduce proprietary standards.
* Document limitations and distinguish verified outputs from planned features.

## Definition of done

A project must have clear scope, instructions to reproduce its results, a synthetic dataset where relevant, validated outputs, documented limitations and a security review. Do not mark a project complete without evidence.

## Licensing

By submitting an accepted contribution, you agree to license your original contribution under the [MIT License](LICENSE). Submit only material you have rights to contribute; preserve applicable third-party notices. See [scope and third-party notices](THIRD_PARTY_NOTICES.md).
