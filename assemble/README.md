# `assemble`

Runs the Gradle assemble or bundle task for a build type and uploads the files as a workflow artifact.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `id` | no | `${{ github.run_number }}` | Value that identifies the run in the artifact name. |
| `build-type` | yes | - | Build type, for example `Debug` or `Release`. |
| `artifact-type` | no | - | `APK`, `AAB` or `AAR`. Empty: detect it. |
| `signing-files` | no | - | Base64 `tar.gz` with the keystore and signing files. |
| `gradle-args` | no | `--configuration-cache` | Extra Gradle arguments. |
| `upload-files` | no | `true` | Upload the outputs as a workflow artifact. |
| `retention-days` | no | `1` | Days before the artifact is removed. |

## Outputs

| Name | Meaning |
| --- | --- |
| `artifact-name` | Name of the uploaded artifact. Use it in `download-artifact` of deploy jobs. |
| `files` | Produced files (AAB, APK or AAR), one per line, relative to the workspace. |

## Secrets and permissions

Secret for `signing-files` on release builds (for example `SIGNING_FILES`).

## Notes

- Run `actions/checkout` and the `setup` action before it.
- With an empty `artifact-type`, the action picks AAB when the bundle task exists, and AAR otherwise.
- `signing-files` is unpacked to `./config` before the build.
- Set `upload-files: 'false'` when the next steps run in the same job.

## Example

```yaml
- uses: raxden/android-github-actions/assemble@master
  with:
    build-type: Release
    artifact-type: AAB
    signing-files: ${{ secrets.SIGNING_FILES }}
```

## See also

- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
