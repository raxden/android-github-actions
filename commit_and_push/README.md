# `commit_and_push`

Stages the given paths. If something changed, it commits, rebases on the remote branch and pushes.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `paths` | yes | - | Paths to stage with `git add`, separated by spaces. |
| `message` | yes | - | Commit message. Passed through `env` because it is untrusted. |
| `working-directory` | no | `.` | Folder of the Git repo. |
| `git-user-name` | no | `github-actions[bot]` | Author and committer name (set locally). |
| `git-user-email` | no | `41898282+github-actions[bot]@users.noreply.github.com` | Author and committer email (set locally). |

## Outputs

| Name | Meaning |
| --- | --- |
| `committed` | `true` if at least one commit was made. |

## Secrets and permissions

Permission `contents: write`.

## Notes

- If nothing changed, it does nothing and sets `committed=false`.
- The checkout must already have push credentials. The action never touches the token.
- Paths are split on spaces, so a path cannot contain spaces. A detached HEAD fails.

## Example

```yaml
- uses: raxden/android-github-actions/commit_and_push@master
  with:
    paths: docs/report.md
    message: 'Update report'
```

## See also

- [`git_sync`](../git_sync/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
