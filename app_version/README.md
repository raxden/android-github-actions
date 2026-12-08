# `app_version`

Checks that a version has the form `MAJOR.MINOR.PATCH` and computes the Android `versionCode` from it.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `version` | yes | - | Version or tag name. Must be `MAJOR.MINOR.PATCH`. |
| `must-exist` | no | `false` | `true`: also fail with `Unknown tag` if the tag `refs/tags/<version>` does not exist. |

## Outputs

| Name | Meaning |
| --- | --- |
| `name` | The version, unchanged. |
| `code` | Android `versionCode`. |

## Secrets and permissions

None.

## Notes

- Formula: `MAJOR*10000000 + MINOR*100000 + PATCH`.
- Limits: `PATCH` up to 99999, `MINOR` up to 99, `MAJOR` up to 209.
- Pass the outputs to Gradle as `-PappVersionName` and `-PappVersionCode`.
- Needs no checkout and no Gradle. With `must-exist: 'true'`, it needs a checkout that has the tags (`fetch-depth: 0` or `fetch-tags: true`).

## Example

```yaml
- id: version
  uses: raxden/android-github-actions/app_version@master
  with:
    version: ${{ github.event.release.tag_name }}
- run: ./gradlew bundleRelease -PappVersionName=${{ steps.version.outputs.name }} -PappVersionCode=${{ steps.version.outputs.code }}
```

## See also

- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
