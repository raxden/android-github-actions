# `publish`

Signs and publishes modules to Maven Central Portal with the NMCP aggregation task. The libraries now use `publish_maven_r2`. This action stays for rollback.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `modules` | yes | - | JSON array of Gradle modules, for example `[":libraries:core", ":bom"]`. |
| `publishing-type` | no | `AUTOMATIC` | `AUTOMATIC` (release at once) or `USER_MANAGED` (manual release). |
| `gradle-args` | no | `--no-configuration-cache` | Extra Gradle arguments. |
| `validation-timeout-minutes` | no | `30` | Minutes to wait for `VALIDATED`. |
| `publishing-timeout-minutes` | no | `30` | Minutes to wait for `PUBLISHED`. Only for `AUTOMATIC`. |
| `username` | yes | - | Central Portal user name. |
| `password` | yes | - | Central Portal password. |
| `signing-key` | yes | - | ASCII-armored GPG private key. |
| `signing-key-id` | yes | - | Last 8 characters of the key fingerprint. |
| `signing-password` | yes | - | GPG key passphrase. |

## Outputs

None.

## Secrets and permissions

Secrets `CENTRAL_PORTAL_USERNAME`, `CENTRAL_PORTAL_PASSWORD`, `SIGNING_KEY`, `SIGNING_KEY_ID`, `SIGNING_PASSWORD`.

## Notes

- Run `actions/checkout` and the `setup` action before it.
- The action waits until the deployment is `VALIDATED`. With `AUTOMATIC`, it also waits for `PUBLISHED`.

## Example

```yaml
- uses: raxden/android-github-actions/publish@master
  with:
    modules: '[":bom"]'
    username: ${{ secrets.CENTRAL_PORTAL_USERNAME }}
    password: ${{ secrets.CENTRAL_PORTAL_PASSWORD }}
    signing-key: ${{ secrets.SIGNING_KEY }}
    signing-key-id: ${{ secrets.SIGNING_KEY_ID }}
    signing-password: ${{ secrets.SIGNING_PASSWORD }}
```

## See also

- [`publish_maven_r2`](../publish_maven_r2/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
