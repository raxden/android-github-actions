# `backfill_maven_r2`

Copies every version of a group from a source Maven repo (Maven Central by default) to the Maven repo on Cloudflare R2.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `source-url` | no | `https://repo1.maven.org/maven2` | Base URL of the source repo (HTML listings are read). |
| `group-path` | no | `com/raxdenstudios` | Group folder to copy, with slashes. |
| `public-url` | no | `https://maven.raxdenstudios.com` | Public URL of the R2 repo. Dry run uses it. |
| `dry-run` | no | `false` | `true`: only count what would be uploaded. No credentials needed. |
| `bucket` | no | - | R2 bucket name. Required unless `dry-run`. |
| `account-id` | no | - | Cloudflare account id. Required unless `dry-run`. |
| `access-key-id` | no | - | R2 access key id. Required unless `dry-run`. |
| `secret-access-key` | no | - | R2 secret access key. Required unless `dry-run`. |

## Outputs

None.

## Secrets and permissions

Secrets `CLOUDFLARE_R2_ACCESS_KEY_ID`, `CLOUDFLARE_R2_SECRET_ACCESS_KEY`. Variables `CLOUDFLARE_R2_ACCOUNT_ID`, `CLOUDFLARE_R2_BUCKET`. See [Maven on R2](../publish_maven_r2/README.md).

## Notes

- Each file is checked against the `.sha1` of the source.
- Nothing is overwritten (`If-None-Match`). A second run uploads 0 files.
- The `.pom` file goes last for each version, and only if all other files worked.
- At the end, `maven-metadata.xml` is built again for every artifact.
- The step fails if any file failed. The job summary lists artifacts, versions and file counts.
- It reuses the scripts of `publish_maven_r2`, so the action must be used from this repo (`@<ref>` checks out the whole repo).
- Needs AWS CLI v2 with conditional writes. `ubuntu-latest` has it. Outputs: none.

## Example

```yaml
- uses: raxden/android-github-actions/backfill_maven_r2@master
  with:
    bucket: ${{ vars.CLOUDFLARE_R2_BUCKET }}
    account-id: ${{ vars.CLOUDFLARE_R2_ACCOUNT_ID }}
    access-key-id: ${{ secrets.CLOUDFLARE_R2_ACCESS_KEY_ID }}
    secret-access-key: ${{ secrets.CLOUDFLARE_R2_SECRET_ACCESS_KEY }}
```

## See also

- [`publish_maven_r2`](../publish_maven_r2/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
