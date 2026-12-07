# android-github-actions

Shared GitHub composite actions for the RaxdenStudios Android repos.

## Usage

Every action lives at the repository root and is consumed remotely:

```yaml
- uses: raxden/android-github-actions/<name>@master
  with:
    ...
```

Example:

```yaml
- uses: raxden/android-github-actions/setup@master
- uses: raxden/android-github-actions/unit_tests@master
```

`@master` can be replaced with any branch, tag or commit SHA to pin a version.
Note that `@master` propagates every change of a shared action to all repos
instantly. To test a risky change, open a draft PR in the consumer repo that
uses `@my-branch` and switch back to `@master` once the change is merged.

## Actions

### Common (every repo)

| Action | Description |
|---|---|
| `actionlint` | Lints workflows with a pinned, SHA-256-verified actionlint release (no Gradle), emitting GitHub error annotations |
| `assemble` | Assemble artifacts and optionally upload outputs to GitHub |
| `checkstyle` | Runs Detekt and uploads the reports as an artifact |
| `clean_gradle_caches` | Deletes superseded Gradle entries of the Actions cache on a ref (dry run by default, safety guard on the newest warm-cache entry). Also keeps only the newest `robolectric-v1-` / `build-logic-v1-` entry per ref (`extra-prefixes`, empty to opt out) |
| `commit_and_push` | Stages the given paths, and when changed commits, rebases onto the remote branch and pushes (no-op with `committed=false` otherwise) |
| `detect_changes_since_last_run` | Reports whether the current commit changed since the last successful run of the same workflow (e.g. to skip unchanged scheduled runs) |
| `has_pr_label` | Reports whether the PR associated with the current commit has a given label (e.g. to gate an opt-in deploy) |
| `info` | Writes a workflow summary table with event, repo, ref, actor and runner details |
| `pr_info` | Resolves pull-request metadata and infers a suggested semver bump from the title |
| `prune_build_outputs` | Deletes the module `build` directories to free disk space before the Gradle cache is saved, keeping the included-build output path |
| `reports` | Generates JaCoCo coverage reports and sends them to Codecov (`download: false` reads the outputs from the workspace when `unit_tests` ran in the same job) |
| `setup` | Installs the JDK and configures Gradle with optional dependency caching |
| `skip_ci` | Reports whether the PR title carries a skip token (`[skip ci]`, `[ci skip]`, `[no ci]`, `[skip actions]`, `[actions skip]`), which GitHub only honours in commit messages |
| `unit_tests` | Runs unit tests via Gradle and optionally uploads reports and coverage outputs |
| `write-gradle-secrets` | Writes explicitly provided KEY=VALUE pairs to a Gradle properties file |

### App

| Action | Description |
|---|---|
| `app_version` | Validates a MAJOR.MINOR.PATCH version and derives the Android versionCode |
| `create_version_tag` | Creates the next MAJOR.MINOR.PATCH annotated tag (or reuses the one already on the commit) from the PR title (`[Major]` → major, `[Feature]` → minor, other → patch), retrying on concurrent pushes |
| `deploy_firebase` | Deploys a build to Firebase App Distribution (`download-artifact: false` skips the artifact download when the job assembled the build itself) |
| `deploy_playstore` | Publishes an assembled AAB to Google Play Console (`download-artifact: false` skips the artifact download when the job assembled the build itself) |
| `detect_code_changes` | Classifies changed files as code / non-code so heavy jobs can be skipped |
| `fcm_timezone_targets` | Resolves the FCM topic targets (per UTC offset, grouped in conditions) whose local hour is inside a window, or a forced offset, and reports them as a JSON array |
| `get_fcm_access_token` | Generates an OAuth2 access token from a Firebase service account |
| `publish_play_listing` | Publishes the Play Store listing (texts and graphics) to Google Play Console with publishListing |
| `send_fcm_notification` | Sends a pre-built FCM message via the HTTP v1 API |
| `send_fcm_to_targets` | Sends a data-only high-priority FCM message to each target (token, topic or condition) of a JSON list and summarizes the results |

### Library

| Action | Description |
|---|---|
| `backfill_maven_r2` | Copies every `com.raxdenstudios` artifact from Maven Central to the R2 Maven repo (idempotent, sha1-verified), then regenerates the metadata |
| `bump_module_version` | Increments the version of Gradle modules, commits and optionally pushes |
| `compute_changed_modules` | Detects changed Gradle modules and returns a JSON array for a matrix |
| `get_module_version` | Reads the version of a module from its version.properties |
| `git_sync` | Pulls the latest remote changes and rebases the current branch |
| `publish` | Signs and publishes modules to Maven Central Portal (kept for rollback) |
| `publish_maven_r2` | Signs and publishes modules and the BOM to the Maven repo on Cloudflare R2 (`maven.raxdenstudios.com`), immutably |
| `trigger_convention_update` | Triggers a repository_dispatch on android-convention to update the BOM version |

## Maven repo on Cloudflare R2

The RaxdenStudios libraries (`com.raxdenstudios:platform-*`, `commons-*`,
`component-*` and their `*-bom`) are published to a Cloudflare R2 bucket
(`raxdenstudios-maven`) served anonymously at `https://maven.raxdenstudios.com`.
Writes go through the R2 S3 API (`https://<account-id>.r2.cloudflarestorage.com`,
region `auto`) with an R2 API token scoped to the bucket.

The caller's workflow needs (names only):

| Kind | Name | Passed as |
|---|---|---|
| secret | `CLOUDFLARE_R2_ACCESS_KEY_ID` | `access-key-id` |
| secret | `CLOUDFLARE_R2_SECRET_ACCESS_KEY` | `secret-access-key` |
| variable | `CLOUDFLARE_R2_ACCOUNT_ID` | `account-id` |
| variable | `CLOUDFLARE_R2_BUCKET` | `bucket` |
| secrets | `SIGNING_KEY`, `SIGNING_KEY_ID`, `SIGNING_PASSWORD` | `signing-key`, `signing-key-id`, `signing-password` (only exposed to the Gradle step) |

Both actions require AWS CLI v2 with conditional writes
(`--if-none-match` / `--if-match` on `s3api put-object`); `ubuntu-latest` ships
it and the first step fails with a clear message otherwise. `backfill_maven_r2`
reuses the scripts of `publish_maven_r2`, so it must be consumed from this repo
(`uses: raxden/android-github-actions/backfill_maven_r2@<ref>` checks out the whole repo).

### `publish_maven_r2`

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
```

Pull-request check without credentials (nothing is uploaded; immutability is
checked against the public URL and the metadata that would be written is printed):

```yaml
- uses: raxden/android-github-actions/publish_maven_r2@master
  with:
    modules: '[":platform:featureflag",":bom"]'
    dry-run: 'true'
    signing-key: ${{ secrets.SIGNING_KEY }}   # optional if the build can run unsigned
```

| Input | Default | Description |
|---|---|---|
| `modules` | required | JSON array of Gradle paths to publish |
| `bom-module` | `:bom` | Gradle path of the BOM; staged and uploaded last (its artifact must be named `bom` or `*-bom`) |
| `staging-dir` | `build/staging-repo` | Gradle repo named `staging` the libraries declare; relative to the workspace, deleted before each run |
| `public-url` | `https://maven.raxdenstudios.com` | Used by dry-run checks and the final verification |
| `dry-run` | `false` | `true` needs no R2 credentials and uploads nothing |
| `bucket`, `account-id`, `access-key-id`, `secret-access-key` | none | R2 access, required unless `dry-run` |
| `signing-key`, `signing-key-id`, `signing-password` | none | GPG signing, exported as `SIGNING_KEY`, `SIGNING_KEY_ID`, `SIGNING_PASSWORD` to the Gradle step only |
| `gradle-args` | `--no-configuration-cache` | Extra Gradle arguments |

Output `published`: JSON array such as
`[{"artifact":"platform-featureflag","version":"1.1.0"}]` (with `dry-run`: the
versions that would be published).

What it does:

1. Runs `./gradlew <module>:publishAllPublicationsToStagingRepository` for every module (BOM last) in one invocation.
2. Discovers `com/raxdenstudios/<artifact>/<version>/` in the staging repo; anything outside `com/raxdenstudios/` aborts the run.
3. **Immutability pre-check, before uploading anything**: a version is published when its `<artifact>-<version>.pom` exists in the bucket (`head-object`; in dry-run a `HEAD` on the public URL). Any already-published version fails the run with a "Version already published" error listing them. To republish, bump the version.
4. Uploads with `put-object --if-none-match '*'` (the server refuses overwrites): non-BOM artifacts first, BOM last; within a version every file first, the `.pom` signature/checksums next and the `.pom` last. If a previous run died half way (version without `.pom`), a 412 on a non-pom file is retried as an overwrite so the run can be repeated; a 412 on a `.pom` always fails. `maven-metadata.xml*` from staging is never uploaded.
5. Regenerates `<artifact>/maven-metadata.xml` (+ `.md5/.sha1/.sha256/.sha512`) from the bucket listing (`sort -V`, `latest` = `release` = highest, versions without `.pom` ignored) with an optimistic lock (`If-Match <etag>` or `If-None-Match: *`, up to 3 retries). Script: `publish_maven_r2/scripts/regenerate_metadata.sh <artifact...>`.
6. Verifies each uploaded `.pom` through the public URL and writes a summary table.

Caching headers:

| Objects | `Cache-Control` |
|---|---|
| Artifacts (pom, aar, jar, module, sources, signatures, checksums) | `public, max-age=31536000, immutable` |
| `maven-metadata.xml` and its checksums | `public, max-age=60` |

Cloudflare must respect the origin `Cache-Control` for the host and not cache 404s.

Offline tests (fake `aws`, local HTTP server, no credentials):
`publish_maven_r2/tests/run_tests.sh`.

### `backfill_maven_r2`

Copies everything under `com/raxdenstudios` from a source repo (default Maven
Central) into the bucket. Each non-checksum file is verified against the source
`.sha1`, uploaded with `--if-none-match '*'` (a 412 counts as skipped, not an
error) and the `.pom` goes last per version, only if every other file of the
version succeeded. `maven-metadata.xml*` is not copied; it is regenerated at the
end for all artifacts. It is idempotent: a second run uploads 0 files. The step
fails if any file failed; the summary lists artifacts, versions and files
uploaded/skipped/failed.

```yaml
- uses: raxden/android-github-actions/backfill_maven_r2@master
  with:
    bucket: ${{ vars.CLOUDFLARE_R2_BUCKET }}
    account-id: ${{ vars.CLOUDFLARE_R2_ACCOUNT_ID }}
    access-key-id: ${{ secrets.CLOUDFLARE_R2_ACCESS_KEY_ID }}
    secret-access-key: ${{ secrets.CLOUDFLARE_R2_SECRET_ACCESS_KEY }}
```

| Input | Default | Description |
|---|---|---|
| `source-url` | `https://repo1.maven.org/maven2` | Source repo with HTML directory listings |
| `group-path` | `com/raxdenstudios` | Group directory to copy |
| `public-url` | `https://maven.raxdenstudios.com` | Used by dry-run to detect what is already there |
| `dry-run` | `false` | Crawl and count only; no credentials, nothing uploaded |
| `bucket`, `account-id`, `access-key-id`, `secret-access-key` | none | R2 access, required unless `dry-run` |

## Repo-specific actions

Repo-specific actions no longer live in a fixed folder: consumer repos use
the remote actions above and keep one-off logic inline in their workflows.

## Editing

Edit the action at `<name>/action.yml` in this repo. Changes reach consumers
using `@master` as soon as they are merged.
