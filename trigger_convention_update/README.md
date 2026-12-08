# `trigger_convention_update`

Sends a `repository_dispatch` event to a repo of the owner `raxden`. It is used to update the BOM version in `android-convention`.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `repository` | yes | - | Repository name, for example `android-convention`. The owner is always `raxden`. |
| `event-type` | yes | - | Event type, for example `update-commons-bom`. |
| `version` | yes | - | Version to update to. |
| `token` | yes | - | Personal access token with read and write access to the target repo. |

## Outputs

None.

## Secrets and permissions

Secret with a personal access token (for example `CI_CONVENTION_PAT`).

## Example

```yaml
- uses: raxden/android-github-actions/trigger_convention_update@master
  with:
    repository: android-convention
    event-type: update-commons-bom
    version: ${{ steps.v.outputs.version }}
    token: ${{ secrets.CI_CONVENTION_PAT }}
```

## See also

- [`get_module_version`](../get_module_version/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
