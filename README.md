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
| `deploy_playstore` | Publishes a previously assembled AAB to Google Play Console |
| `detect_code_changes` | Classifies changed files as code / non-code so heavy jobs can be skipped |
| `fcm_timezone_targets` | Resolves the FCM topic targets (per UTC offset, grouped in conditions) whose local hour is inside a window, or a forced offset, and reports them as a JSON array |
| `get_fcm_access_token` | Generates an OAuth2 access token from a Firebase service account |
| `publish_play_listing` | Publishes the Play Store listing (texts and graphics) to Google Play Console with publishListing |
| `send_fcm_notification` | Sends a pre-built FCM message via the HTTP v1 API |
| `send_fcm_to_targets` | Sends a data-only high-priority FCM message to each target (token, topic or condition) of a JSON list and summarizes the results |

### Library

| Action | Description |
|---|---|
| `bump_module_version` | Increments the version of Gradle modules, commits and optionally pushes |
| `compute_changed_modules` | Detects changed Gradle modules and returns a JSON array for a matrix |
| `get_module_version` | Reads the version of a module from its version.properties |
| `git_sync` | Pulls the latest remote changes and rebases the current branch |
| `publish` | Signs and publishes modules to Maven Central Portal |
| `trigger_convention_update` | Triggers a repository_dispatch on android-convention to update the BOM version |

## Repo-specific actions

Repo-specific actions no longer live in a fixed folder: consumer repos use
the remote actions above and keep one-off logic inline in their workflows.

## Editing

Edit the action at `<name>/action.yml` in this repo. Changes reach consumers
using `@master` as soon as they are merged.
