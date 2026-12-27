# `actionlint`

Downloads a fixed actionlint release for Linux x86_64 or macOS arm64, checks its SHA-256 hash, and lints your workflows. It does not use Gradle.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `files` | no | - | Space-separated workflow files. Empty: lint `.github/workflows`. |
| `args` | no | - | Extra arguments for actionlint, separated by spaces. |

## Outputs

None.

## Secrets and permissions

None.

## Notes

- The version and the two hashes are fixed in the action. To update, change `ACTIONLINT_VERSION`, `ACTIONLINT_SHA256_LINUX_AMD64` and `ACTIONLINT_SHA256_DARWIN_ARM64` together in `actionlint/action.yml`.
- Other platforms fail with an error.
- actionlint uses `shellcheck` for `run:` scripts. It is on `ubuntu-latest`. On a self-hosted runner, install it: without it, those checks are skipped with no error.
- Needs a checkout of the repository.

## Example

```yaml
- uses: actions/checkout@v6
- uses: raxden/android-github-actions/actionlint@master
```

## See also

- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
