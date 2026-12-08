# `deploy_playstore`

Publishes an assembled build to Google Play Console with the Gradle `publishBundle` task.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `id` | no | `${{ github.run_number }}` | Value that identifies the run (artifact name). |
| `build-type` | no | `Debug` | Build variant to publish. |
| `gradle-args` | no | `--configuration-cache --stacktrace` | Extra Gradle arguments for `publishBundle`. |
| `artifact-type` | no | `APK` | Type of the artifact to download: `APK` or `AAB`. |
| `download-artifact` | no | `true` | Download the build artifact first. |
| `signing-files` | no | - | Base64 `tar.gz` with signing files. Needed for release builds, unless `assemble` already unpacked them in the same job. |
| `version-name` | no | - | Version name. Shown in the summary only. |
| `version-code` | no | - | Version code. Shown in the summary only. |
| `track` | no | - | Play track. Shown in the summary only. |
| `service-credentials` | yes | - | Base64 Google service account JSON. |

## Outputs

None.

## Secrets and permissions

Secret with the service account (for example `SERVICE_PLAY_CREDENTIALS`). Secret for `signing-files` on release builds.

## Notes

- Run `actions/checkout` and the `setup` action before it.
- By default it first downloads the artifact made by `assemble`. Set `download-artifact: 'false'` if the same job built it.
- The service account file is decoded to `config/service_play_credentials.json`.
- `track` is shown in the summary only. The real track is set in Gradle.

## Example

```yaml
- uses: raxden/android-github-actions/deploy_playstore@master
  with:
    build-type: Release
    artifact-type: AAB
    track: beta
    service-credentials: ${{ secrets.SERVICE_PLAY_CREDENTIALS }}
    signing-files: ${{ secrets.SIGNING_FILES }}
```

## See also

- [`assemble`](../assemble/README.md)
- [`publish_play_listing`](../publish_play_listing/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
