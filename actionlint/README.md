# `actionlint`

Downloads a fixed actionlint release for Linux, checks its SHA-256 hash, and lints your workflows. It does not use Gradle.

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

- The version and the hash are fixed in the action. To update, change `ACTIONLINT_VERSION` and `ACTIONLINT_SHA256` together in `actionlint/action.yml`.
- `shellcheck` is on `ubuntu-latest`. actionlint uses it for `run:` scripts.
- Needs a checkout of the repository.

## Example

```yaml
- uses: actions/checkout@v6
- uses: raxden/android-github-actions/actionlint@master
```

## See also

- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
