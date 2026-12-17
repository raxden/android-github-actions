# `pr_info`

Finds the title and number of the pull request, and suggests a version bump from the title type.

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
- Bump rule, case does not matter, first match wins:
  1. The title starts with `[Major]`, or has the whole word `major`: `major`.
  2. The title starts with `[Feature]`, or has the whole word `minor`: `minor`.
  3. Anything else: `patch`.
- Examples: `[Feature] Add x` is `minor`, `[Fix] Minor: x` is `minor`, `Drop x (major)` is `major`, `[Fix] Restore [Feature] x` is `patch`.
- `create_version_tag` uses only the leading `[Type]`: `[Major]` is major, `[Feature]` is minor, anything else is patch. The difference: `pr_info` also reads the whole words `major` and `minor` anywhere in the title (for example `[Chore] Major: x` is `major` here and `patch` there).
- No inputs. No checkout needed.
- Offline tests of the bump rule: `pr_info/tests/run_tests.sh`.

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
