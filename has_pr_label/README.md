# `has_pr_label`

Checks whether the pull request of the current commit has a given label. Use it to open an optional step, such as a deploy.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `label` | yes | - | Exact label name. Case-sensitive: `deploy-later` does not match `deploy`. |

## Outputs

| Name | Meaning |
| --- | --- |
| `found` | `true` if the PR has the label. `false` if no PR, no label or API error. |
| `pr-number` | PR number. Empty if none. |

## Secrets and permissions

Permissions `pull-requests: read` and `contents: read`.

## Notes

- It uses the first PR that the `commits/<sha>/pulls` API returns.
- It never fails the job. On an API error, or when there is no PR, `found` is `false`. Re-run the job to try again.
- No checkout needed. The action uses the GitHub API through `gh`.

## Example

```yaml
- id: label
  uses: raxden/android-github-actions/has_pr_label@master
  with:
    label: deploy
- if: steps.label.outputs.found == 'true'
  run: echo "Deploy"
```

## See also

- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
