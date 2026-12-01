# android-github-actions

Shared GitHub composite actions for the RaxdenStudios Android repos. They are
synced into each consumer's `.github/actions/` with the Gradle task
`downloadGithubActions` (from `android-convention`).

## Layout

```
actions/common/<name>/action.yml    -> every repo
actions/app/<name>/action.yml       -> apps: RadioSquare, SquareBits, EuriborToday
actions/library/<name>/action.yml   -> libraries: android-commons, android-platform, android-components
.github/actions/<name>/action.yml   -> LEGACY, see below
```

- A consumer receives `actions/common/*` plus `actions/<its project type>/*`,
  copied flat into its `.github/actions/`. Workflows keep referencing
  `./.github/actions/<name>`.
- Action names must be unique across the three folders, because they are
  flattened into one directory.
- Classification rule: used only by apps -> `app`; only by libraries ->
  `library`; by both (or by none) -> `common`. `setup` and
  `write-gradle-secrets` are always `common`.

| Folder | Actions |
|---|---|
| `common` | assemble, checkstyle, info, pr_info, reports, setup, unit_tests, workflow_run, write-gradle-secrets |
| `app` | app_version, deploy_firebase, deploy_playstore, detect_code_changes, get_fcm_access_token, send_fcm_notification |
| `library` | bump_module_version, compute_changed_modules, get_module_version, git_sync, publish, trigger_convention_update |

## Legacy `.github/actions/`

`.github/actions/` is the old layout, still read by consumers that have not yet
migrated to the per-project-type download. It is frozen (do not edit it; change
`actions/` instead) and will be removed once every repo uses the new task.
`.github/workflows/` now holds the reusable workflows (see below). The OLD
`downloadGithubActions` task copies every sub-folder of this repo's `.github/`
and deletes the consumer's folder of the same name first, so a consumer still on
the old task would LOSE its own `.github/workflows/`. Merge this only after every
consumer uses the new task (which only writes `.github/actions/`).

## Repo-specific actions

Actions that only make sense in one repo belong in that repo's
`.github/local-actions/<name>/action.yml`. They are never synced or overwritten.

## Editing

Edit the action under `actions/<type>/<name>/` here, then re-run
`downloadGithubActions` in each consumer. Local edits in a consumer's
`.github/actions/` are overwritten on the next sync.

## Reusable workflows (`.github/workflows/app-*.yml`)

Apps (RadioSquare, SquareBits, EuriborToday) do not keep their own copy of the
common workflows: each keeps a thin caller with the same file name as before,
and the logic lives here, once. The files are `on: workflow_call` only (a
`library-` family will follow).

| Reusable workflow | Caller file in the app | Purpose |
|---|---|---|
| `app-ci.yml` | `ci.yml` | PR: Detekt, assemble and unit tests as one job `Lint, build and test` |
| `app-release.yml` | `ci_release.yml` | Signed release AAB to the Play beta track for a tag |
| `app-deploy.yml` | `deploy.yml` | Tag every code merge; Firebase deploy with the `deploy` label or manually |
| `app-publish-listing.yml` | `man_publish_listing.yml` | Publish the Play Store listing |
| `app-warm-cache.yml` | `sch_warm_cache.yml` | Warm the Gradle cache on master |
| `app-clean-caches.yml` | `ci_clean_caches.yml` | Delete superseded Gradle caches on master |

### What stays in the caller

Anything that cannot be an expression or is repo-specific: `on:` triggers (cron,
push branches/paths, `workflow_dispatch` inputs), `run-name`, `concurrency` and
`permissions`. The caller job must grant every permission the called workflow
needs (a called workflow can only keep or reduce them). `github.event_name`
and `github.event` inside the called workflow are the caller's, so push vs manual
conditions keep working.

`./.github/actions/<name>` inside a reusable workflow resolves against the
CALLER's checkout, so the app must have the synced actions (`.github/actions/`,
including `app_version`).

### Required check names

A called job is reported as `<caller job id> / <job name>`. Do not set `name:` on
the caller job and use these ids so the checks stay stable:

| Caller file | Caller job id | Checks |
|---|---|---|
| `ci.yml` | `ci` | `ci / Lint, build and test` (branch protection) |
| `ci_release.yml` | `release` | `release / Resolve version`, `release / Build`, `release / Deploy to PlayStore` |
| `deploy.yml` | `deploy` | `deploy / Tag version`, `deploy / Deploy to Firebase <version>` |
| `man_publish_listing.yml` | `publish-listing` | `publish-listing / Publish listing to Play Console` |
| `sch_warm_cache.yml` | `warm-cache` | `warm-cache / Warm Gradle cache` |
| `ci_clean_caches.yml` | `clean-caches` | `clean-caches / Delete superseded Gradle caches on master` |

### Gradle secrets

No app-specific secret names live here. Apps that need a `config/secrets.properties`
pass ONE optional secret, `GRADLE_SECRETS`: multi-line `KEY=VALUE` pairs (the format
`./.github/actions/write-gradle-secrets` takes in `properties`) composed in the
caller from its own secrets. The reusable workflow writes the file only when the
secret is non-empty, so apps without Gradle secrets pass nothing.

```yaml
secrets:
  GRADLE_SECRETS: |
    API_KEY=${{ secrets.MY_API_KEY || 'DEFAULT_API_KEY' }}
    OTHER_KEY=${{ secrets.MY_OTHER_KEY }}
```

Expressions inside `jobs.<job_id>.secrets.<secret_id>` are evaluated (the `secrets`
context is allowed there). Callers pass secrets explicitly, not `secrets: inherit`.

### Calling them

```yaml
# .github/workflows/ci.yml
name: "CI: Pull Request"
on:
  pull_request:
    types: [opened, synchronize, reopened, ready_for_review]
run-name: "PR #${{ github.event.pull_request.number }} · ${{ github.event.pull_request.title }}"
concurrency:
  group: ${{ github.workflow }}-pr-${{ github.event.pull_request.number }}
  cancel-in-progress: true
permissions: {}
jobs:
  ci:
    permissions:
      contents: read
    uses: raxden/android-github-actions/.github/workflows/app-ci.yml@master
    with:
      unit-test-gradle-args: --configuration-cache
    secrets:
      GRADLE_ENCRYPTION_KEY: ${{ secrets.GRADLE_ENCRYPTION_KEY }}
      GRADLE_SECRETS: |
        API_KEY=${{ secrets.MY_API_KEY }}
```

### Inputs and secrets

`app-ci.yml`

| Name | Kind | Required | Default | Description |
|---|---|---|---|---|
| `unit-test-gradle-args` | input | no | `--configuration-cache` | Gradle args of the unit-test step |
| `unit-test-reports-path` | input | no | `**/build/reports/tests/**`, `**/build/test-results/**`, `**/build/outputs/unit_test_code_coverage/**` (one per line) | Globs of the uploaded test reports |
| `GRADLE_ENCRYPTION_KEY` | secret | no | none | Configuration-cache encryption key |
| `GRADLE_SECRETS` | secret | no | none | `KEY=VALUE` lines for `config/secrets.properties` |

`app-release.yml`

| Name | Kind | Required | Default | Description |
|---|---|---|---|---|
| `tag` | input | yes | none | Existing `MAJOR.MINOR.PATCH` tag to build and publish (caller passes `github.event.release.tag_name \|\| inputs.tag`) |
| `GRADLE_ENCRYPTION_KEY` | secret | no | none | As above |
| `GRADLE_SECRETS` | secret | no | none | As above |
| `SIGNING_FILES` | secret | yes | none | Signing files bundle |
| `SERVICE_PLAY_CREDENTIALS` | secret | yes | none | Play service account credentials (base64) |

`app-deploy.yml` (caller job needs `contents: write` and `pull-requests: read`)

| Name | Kind | Required | Default | Description |
|---|---|---|---|---|
| `tag` | input | no | empty | Existing tag for manual runs (caller passes `inputs.tag`; empty on push) |
| `GRADLE_ENCRYPTION_KEY` | secret | no | none | As above |
| `GRADLE_SECRETS` | secret | no | none | As above |
| `SERVICE_FIREBASE_CREDENTIALS` | secret | yes | none | Firebase App Distribution credentials |

`app-publish-listing.yml`

| Name | Kind | Required | Default | Description |
|---|---|---|---|---|
| `GRADLE_ENCRYPTION_KEY` | secret | no | none | As above |
| `SERVICE_PLAY_CREDENTIALS` | secret | yes | none | Play service account credentials (base64) |

`app-warm-cache.yml` (caller job needs `contents: read` and `actions: read`)

| Name | Kind | Required | Default | Description |
|---|---|---|---|---|
| `unit-test-gradle-args` | input | no | `--configuration-cache` | Keep equal to the value passed to `app-ci.yml` so the configuration cache matches |
| `workflow-file` | input | no | empty (derived from the caller) | File name of the caller workflow, used to skip the nightly run when master did not change |
| `GRADLE_ENCRYPTION_KEY` | secret | no | none | As above |
| `GRADLE_SECRETS` | secret | no | none | As above |

`app-clean-caches.yml` (caller job needs `actions: write`)

| Name | Kind | Required | Default | Description |
|---|---|---|---|---|
| `dry-run` | input | no | `true` | Only list what would be deleted; honoured only on `workflow_dispatch` (other events delete). Caller passes `${{ github.event_name == 'workflow_dispatch' && inputs.dry_run }}` |
