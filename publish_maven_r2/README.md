# `publish_maven_r2`

Signs Gradle modules and publishes them to the Maven repo on Cloudflare R2. The repo is public at `https://maven.raxdenstudios.com`. The BOM (bill of materials) is published last.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `modules` | yes | - | JSON array of Gradle module paths to publish. |
| `bom-module` | no | `:bom` | Gradle path of the BOM. Its artifact must be named `bom` or `*-bom`. It is staged and uploaded last. |
| `staging-dir` | no | `build/staging-repo` | Local Maven repo (named `staging` in the libraries). Deleted before each run. |
| `staging-check` | no | - | Bash script of the calling repository that checks the staging repo. See [Staging check](#staging-check). |
| `artifact-prefix` | no | - | Prefix of the artifact ids, such as `platform-`. Required when a module is Kotlin Multiplatform. See [Kotlin Multiplatform check](#kotlin-multiplatform-check). |
| `public-url` | no | `https://maven.raxdenstudios.com` | Public URL, used by dry-run checks and the final check. |
| `dry-run` | no | `false` | `true`: upload nothing and need no R2 credentials. |
| `bucket` | no | - | R2 bucket name. Required unless `dry-run`. |
| `account-id` | no | - | Cloudflare account id. Required unless `dry-run`. |
| `access-key-id` | no | - | R2 access key id. Required unless `dry-run`. |
| `secret-access-key` | no | - | R2 secret access key. Required unless `dry-run`. |
| `signing-key` | no | - | ASCII-armored GPG private key. |
| `signing-key-id` | no | - | Last 8 characters of the key fingerprint. |
| `signing-password` | no | - | GPG key passphrase. |
| `upload-jobs` | no | `8` | Parallel jobs for the immutability check, the uploads and the metadata step. Integer from 1 to 32. `1` runs everything one by one. |
| `gradle-args` | no | `--no-configuration-cache` | Extra Gradle arguments. |

The signing values are sent to the Gradle step only, as `SIGNING_KEY`, `SIGNING_KEY_ID` and `SIGNING_PASSWORD`.

## Staging check

Set `staging-check` to run your own checks of the built artifacts. The iOS artifacts of KMP modules need no script: see [Kotlin Multiplatform check](#kotlin-multiplatform-check). It is a bash script of the calling repository, with a path relative to the workspace.

- It runs after the build and before any check or upload, also with `dry-run`.
- It gets two env vars: `STAGING_DIR` (the staging repo) and `MODULES` (the `modules` input).
- The run stops if the script exits with a non-zero code, or if the file does not exist.
- Without the input, or with nothing to publish, this step does not run.

## Kotlin Multiplatform check

A module is Kotlin Multiplatform (KMP) when it has a `src/commonMain` folder. A machine that cannot build iOS publishes such a module without its iOS artifacts, with only a warning, and a published version never changes. So the action checks the staging repo itself, after the build and before any check or upload, also with `dry-run`. The calling repository needs no script.

The artifact id of a module is `artifact-prefix` and the folder name of the module: with `platform-`, `:platform:core` is `platform-core`. For each KMP module and for `iosarm64` and `iossimulatorarm64`, the run fails when:

- the iOS artifact (for example `platform-core-iosarm64`) has no `.pom`, `.module` or `.klib` file, or
- the `.module` file of the main artifact does not list the variant of that target.

| `artifact-prefix` | `staging-check` | With a KMP module |
| --- | --- | --- |
| set | any | The action checks it. |
| empty | empty | The run fails: set `artifact-prefix`. |
| empty | set | The action skips its check. The `staging-check` script must do it. |

The last row keeps callers that still have their own script working. With no KMP module, `artifact-prefix` is not needed.

The log ends with `KMP modules with complete iOS artifacts: N`. The module folder must follow the Gradle path (`:platform:core` in `platform/core`), from the workspace root.

To run the check on your machine, publish to the staging folder first. Then, from the library repository:

```bash
MODULES='[":platform:core"]' ARTIFACT_PREFIX=platform- bash <path to this repo>/publish_maven_r2/scripts/check_kmp.sh
```

## Outputs

| Name | Meaning |
| --- | --- |
| `published` | JSON array such as `[{"artifact":"platform-featureflag","version":"1.1.0"}]`. With `dry-run`: the versions that would be published. |

## Secrets and variables

| Kind | Name | Passed as |
| --- | --- | --- |
| secret | `CLOUDFLARE_R2_ACCESS_KEY_ID` | `access-key-id` |
| secret | `CLOUDFLARE_R2_SECRET_ACCESS_KEY` | `secret-access-key` |
| variable | `CLOUDFLARE_R2_ACCOUNT_ID` | `account-id` |
| variable | `CLOUDFLARE_R2_BUCKET` | `bucket` |
| secret | `SIGNING_KEY`, `SIGNING_KEY_ID`, `SIGNING_PASSWORD` | `signing-key`, `signing-key-id`, `signing-password` |

## How it works

1. It runs `./gradlew <module>:publishAllPublicationsToStagingRepository` for all modules (BOM last).
2. It checks the iOS artifacts of the KMP modules. Then, if `staging-check` is set, it runs that script. A failure stops the run.
3. It finds `com/raxdenstudios/<artifact>/<version>/` in the staging repo. A file outside `com/raxdenstudios/` stops the run.
4. Before any upload, it checks (in parallel) that no version exists yet. A version exists when its `.pom` is in the bucket. If one does, the run fails with `Version already published`. To publish again, raise the version.
5. It uploads with `put-object --if-none-match '*'`, so the server refuses overwrites. Files go in parallel (`upload-jobs`), in four phases. A phase starts only when the one before had no failure:
   1. All files of the non-BOM versions, except the `.pom`.
   2. The `.pom` of every non-BOM version.
   3. All files of the BOM, except its `.pom`.
   4. The `.pom` of the BOM.

   So a `.pom` is never uploaded before the other files of its version, and nothing of the BOM is uploaded before every other `.pom`. If a file fails, the run stops after that phase.
6. If an earlier run stopped half way, a 412 on a non-pom file is retried as an overwrite. A 412 on a `.pom` always fails.
7. It builds `maven-metadata.xml` and its checksums again from the bucket. It lists each artifact once (one `list-objects-v2` call) and takes a version when its `.pom` key exists. Artifacts run in parallel. It uses `If-Match` and retries up to 3 times.
8. It checks each `.pom` through the public URL and writes a summary table.

`maven-metadata.xml*` from staging is never uploaded.

## Cache headers

| Objects | `Cache-Control` |
| --- | --- |
| Artifacts and their signatures and checksums | `public, max-age=31536000, immutable` |
| `maven-metadata.xml` and its checksums | `public, max-age=60` |

Cloudflare must follow the origin `Cache-Control` for the host. It must not cache 404 answers.

## Notes

- It needs AWS CLI v2 with conditional writes. `ubuntu-latest` has it. If not, the first step fails.
- Writes use the R2 S3 API: `https://<account-id>.r2.cloudflarestorage.com`, region `auto`.
- Offline tests (fake `aws`, local HTTP server): `publish_maven_r2/tests/run_tests.sh`.
- Metadata script: `publish_maven_r2/scripts/regenerate_metadata.sh <artifact...>`.

## Example

```yaml
- uses: raxden/android-github-actions/publish_maven_r2@master
  with:
    modules: '[":platform:featureflag",":bom"]'
    bucket: ${{ vars.CLOUDFLARE_R2_BUCKET }}
    account-id: ${{ vars.CLOUDFLARE_R2_ACCOUNT_ID }}
    access-key-id: ${{ secrets.CLOUDFLARE_R2_ACCESS_KEY_ID }}
    secret-access-key: ${{ secrets.CLOUDFLARE_R2_SECRET_ACCESS_KEY }}
    signing-key: ${{ secrets.SIGNING_KEY }}
    signing-key-id: ${{ secrets.SIGNING_KEY_ID }}
    signing-password: ${{ secrets.SIGNING_PASSWORD }}
    artifact-prefix: platform-
```

Check on a pull request, without R2 credentials:

```yaml
- uses: raxden/android-github-actions/publish_maven_r2@master
  with:
    modules: '[":platform:featureflag",":bom"]'
    dry-run: 'true'
    artifact-prefix: platform-
    signing-key: ${{ secrets.SIGNING_KEY }}
```

## See also

- [`backfill_maven_r2`](../backfill_maven_r2/README.md)
- [`publish`](../publish/README.md) (Maven Central, kept for rollback)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
