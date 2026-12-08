# `publish_play_listing`

Publishes the Play Store listing (texts and graphics in `app/src/main/play/listings`) with the Gradle Play Publisher `publishListing` task.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `service-credentials` | yes | - | Base64 Google service account JSON. |
| `gradle-args` | no | `--configuration-cache --stacktrace` | Extra Gradle arguments for `publishListing` (no quotes). |

## Outputs

None.

## Secrets and permissions

Secret with the service account (for example `SERVICE_PLAY_CREDENTIALS`).

## Notes

- Run `actions/checkout` and the `setup` action before it.
- It decodes the credentials to `config/service_play_credentials.json` and removes the file at the end, even if the step fails.

## Example

```yaml
- uses: raxden/android-github-actions/setup@master
- uses: raxden/android-github-actions/publish_play_listing@master
  with:
    service-credentials: ${{ secrets.SERVICE_PLAY_CREDENTIALS }}
```

## See also

- [`deploy_playstore`](../deploy_playstore/README.md)
- [`setup`](../setup/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
