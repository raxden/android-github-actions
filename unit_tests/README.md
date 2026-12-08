# `unit_tests`

Runs the unit tests with Gradle and uploads reports and coverage files as an artifact.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `id` | no | `${{ github.run_number }}` | Value that identifies the run (artifact name). |
| `build-type` | no | `Debug` | Build type, for example `Debug`. |
| `gradle-args` | no | `--configuration-cache` | Extra Gradle arguments. |
| `upload` | no | `true` | Upload the test reports as an artifact. |
| `reports-path` | no | `**/build/reports/tests/**, **/build/test-results/**, **/build/outputs/unit_test_code_coverage/**` | Glob patterns of the files to upload. Default: test reports, test results and unit test coverage outputs. |
| `retention-days` | no | `1` | Days before the artifact is removed. |
| `continue-on-error` | no | `false` | Let the job go on if tests fail. |

## Outputs

None.

## Secrets and permissions

None.

## Notes

- Run `actions/checkout` and the `setup` action before it.
- Set `continue-on-error: 'true'` to let the job go on after test failures.

## Example

```yaml
- uses: raxden/android-github-actions/setup@master
- uses: raxden/android-github-actions/unit_tests@master
```

## See also

- [`reports`](../reports/README.md)
- [`setup`](../setup/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
