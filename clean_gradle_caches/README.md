# `clean_gradle_caches`

Deletes old Gradle entries of the repository Actions cache on one ref. It is a dry run by default.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `dry-run` | no | `true` | `true`: only list what would be deleted. |
| `cutoff` | no | - | UTC time (ISO-8601). Only older entries can be deleted. Empty: now. |
| `extra-prefixes` | no | `robolectric-v1-,build-logic-v1-` | Comma-separated key prefixes of other caches written by `setup`. Only the newest entry of each is kept. |
| `ref` | no | `refs/heads/master` | Git ref whose caches are cleaned. |
| `token` | no | `${{ github.token }}` | Token for `gh`. Needs `actions: write`. |

## Outputs

| Name | Meaning |
| --- | --- |
| `deleted` | Number of caches deleted. |
| `failed` | Number of failures. |
| `freed-mib` | MiB freed. |

## Secrets and permissions

Permission `actions: write`.

## Notes

- It keeps the newest entry of each Gradle cache family and of each prefix in `extra-prefixes`.
- It stops and deletes nothing if the newest `gradle-home` warm-cache entry is missing or too small.
- No checkout is needed. The action uses the GitHub API through `gh`.
- Set `dry-run: 'false'` to delete.

## Example

```yaml
permissions:
  actions: write
steps:
  - uses: raxden/android-github-actions/clean_gradle_caches@master
    with:
      dry-run: 'false'
```

## See also

- [`setup`](../setup/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
