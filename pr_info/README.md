# `pr_info`

Finds the title and number of the pull request, and suggests a version bump from the title.

## Inputs

None.

## Outputs

| Name | Meaning |
| --- | --- |
| `title` | PR title (or commit message). |
| `number` | PR number, if found. |
| `source` | Where the data came from: `pr_event`, `api` or `commit`. |
| `bump` | Suggested bump: `major`, `minor` or `patch`. |

## Secrets and permissions

None.

## Notes

- Order of sources: the `pull_request` event, then the GitHub API for the commit, then the commit message.
- Bump rule: the lowercase title is searched for the whole words `major`, `minor` or `patch`, in this order. Without a match the bump is `patch`.
- This rule is not the same as in `create_version_tag`, which uses the leading `[Type]`.
- No inputs. No checkout needed.

## Example

```yaml
- id: pr
  uses: raxden/android-github-actions/pr_info@master
```

## See also

- [`create_version_tag`](../create_version_tag/README.md)
- [`bump_module_version`](../bump_module_version/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
