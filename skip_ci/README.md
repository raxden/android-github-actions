# `skip_ci`

Checks if the pull request title has a skip token. GitHub only reads these tokens in commit messages, so this lets a workflow read them in the title.

## Inputs

None.

## Outputs

| Name | Meaning |
| --- | --- |
| `skip` | `true` if the title has a skip token. |

## Secrets and permissions

None.

## Notes

- Tokens (not case-sensitive): `[skip ci]`, `[ci skip]`, `[no ci]`, `[skip actions]`, `[actions skip]`.
- `skip` is `false` for events that are not `pull_request`.
- No inputs, no network, no secrets.

## Example

```yaml
- id: skip
  uses: raxden/android-github-actions/skip_ci@master
- if: steps.skip.outputs.skip != 'true'
  run: echo "Build"
```

## See also

- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
