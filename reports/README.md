# `reports`

Builds JaCoCo coverage reports from the unit test outputs, uploads them as an artifact and sends them to Codecov.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `id` | no | `${{ github.run_number }}` | Value that identifies the run (artifact name). |
| `build-type` | no | `Debug` | Build type, for example `Debug`. |
| `download` | no | `true` | Download the unit tests artifact first. |
| `token` | no | - | Codecov upload token. Empty: skip the upload. |
| `retention-days` | no | `1` | Days before the JaCoCo artifact is removed. |

## Outputs

None.

## Secrets and permissions

Secret `CODECOV_TOKEN` (optional).

## Notes

- Run `actions/checkout` and the `setup` action before it.
- By default it downloads the artifact of `unit_tests`. Set `download: 'false'` when `unit_tests` ran in the same job.
- If there are no unit test outputs, the report step is skipped.
- If `token` is empty, the Codecov upload is skipped with a warning.

## Example

```yaml
- uses: raxden/android-github-actions/reports@master
  with:
    token: ${{ secrets.CODECOV_TOKEN }}
```

## See also

- [`unit_tests`](../unit_tests/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
