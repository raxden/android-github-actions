# `git_sync`

Runs `git pull --rebase origin <branch>` in the current checkout.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `branch` | no | `${{ github.ref_name }}` | Branch to pull. Default: the current branch. |

## Outputs

None.

## Secrets and permissions

None.

## Example

```yaml
- uses: raxden/android-github-actions/git_sync@master
```

## See also

- [`commit_and_push`](../commit_and_push/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
