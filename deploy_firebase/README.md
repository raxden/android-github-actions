# `deploy_firebase`

Uploads an Android build to Firebase App Distribution with the Gradle `appDistributionUpload` task.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `id` | no | `${{ github.run_number }}` | Value that identifies the run (artifact name). |
| `build-type` | no | `Debug` | Build variant to deploy, for example `Debug`. |
| `gradle-args` | no | `--configuration-cache --stacktrace` | Extra Gradle arguments for the upload task. |
| `artifact-type` | no | `APK` | Type of the artifact to download: `APK` or `AAB`. |
| `version-name` | no | - | Version name. Shown in the summary only. |
| `version-code` | no | - | Version code. Shown in the summary only. |
| `download-artifact` | no | `true` | Download the build artifact first. |
| `service-credentials` | yes | - | Base64 Firebase service account JSON. |

## Outputs

None.

## Secrets and permissions

Secret with the service account (for example `SERVICE_FIREBASE_CREDENTIALS`).

## Notes

- Run `actions/checkout` and the `setup` action before it.
- By default it first downloads the artifact made by `assemble`. Set `download-artifact: 'false'` if the same job built it.
- `version-name` and `version-code` are only shown in the summary. They do not change the build.

## Example

```yaml
- uses: raxden/android-github-actions/deploy_firebase@master
  with:
    build-type: Debug
    artifact-type: APK
    service-credentials: ${{ secrets.SERVICE_FIREBASE_CREDENTIALS }}
```

## See also

- [`assemble`](../assemble/README.md)
- [`deploy_playstore`](../deploy_playstore/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
