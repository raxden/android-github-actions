# `detect_changes_since_last_run`

Compares the current commit with the head of the last successful run of the same workflow on the same ref.

## Inputs

None.

## Outputs

| Name | Meaning |
| --- | --- |
| `changed` | `false` if the commit equals the last successful run, else `true`. |

## Secrets and permissions

Permission `actions: read`.

## Notes

- It only reports. Your workflow decides what to skip.
- `changed` is `true` when there is no earlier successful run.
- No inputs. No checkout needed. The action uses the GitHub API through `gh`.
- Typical use: a scheduled job with `if: github.event_name == 'schedule'`, then `steps.<id>.outputs.changed != 'false'` on the next steps.

## Example

```yaml
permissions:
  actions: read
steps:
  - id: changes
    uses: raxden/android-github-actions/detect_changes_since_last_run@master
  - if: steps.changes.outputs.changed != 'false'
    run: echo "Commit changed"
```

## See also

- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
