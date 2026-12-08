# `checkstyle`

Runs Detekt static analysis. It uploads the reports as an artifact when Detekt fails.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `id` | no | `${{ github.run_number }}` | Value that identifies the run in the artifact name. |
| `retention-days` | no | `1` | Days before the artifact is removed. |
| `gradle-args` | no | `--configuration-cache` | Extra Gradle arguments. |
| `upload-on-success` | no | `false` | Upload the reports also when the job passes. |

## Outputs

None.

## Secrets and permissions

None.

## Notes

- Run `actions/checkout` and the `setup` action before it.
- Set `upload-on-success: 'true'` to upload the reports also when the job passes.

## Example

```yaml
- uses: raxden/android-github-actions/setup@master
- uses: raxden/android-github-actions/checkstyle@master
```

## See also

- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
