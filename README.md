# android-github-actions

Shared composite GitHub Actions for the RaxdenStudios Android app and library repos. Each action is a folder with an `action.yml` and a `README.md`.

## Use an action

Use an action from another repo with `uses`. `@master` can be a branch, a tag or a commit SHA.

```yaml
steps:
  - uses: actions/checkout@v6
  - uses: raxden/android-github-actions/setup@master
  - uses: raxden/android-github-actions/unit_tests@master
```

`@master` applies every merged change to all repos at once. Read the [conventions](docs/conventions.md) before you change an action.

## Actions

### Common (all repos)

| Action | What it does |
| --- | --- |
| [`actionlint`](actionlint/README.md) | Checks workflow files with actionlint. |
| [`assemble`](assemble/README.md) | Builds APK, AAB or AAR files and uploads them. |
| [`checkstyle`](checkstyle/README.md) | Runs Detekt and uploads its reports. |
| [`clean_gradle_caches`](clean_gradle_caches/README.md) | Deletes old Gradle entries from the Actions cache. |
| [`commit_and_push`](commit_and_push/README.md) | Commits chosen paths and pushes them. |
| [`detect_changes_since_last_run`](detect_changes_since_last_run/README.md) | Tells if the commit changed since the last successful run. |
| [`has_pr_label`](has_pr_label/README.md) | Tells if the PR of a commit has a label. |
| [`info`](info/README.md) | Writes run details to the job summary. |
| [`pr_info`](pr_info/README.md) | Finds the PR title and number and a suggested bump from the title type. |
| [`prune_build_outputs`](prune_build_outputs/README.md) | Deletes build folders to free disk space. |
| [`reports`](reports/README.md) | Makes JaCoCo reports and sends them to Codecov. |
| [`setup`](setup/README.md) | Installs the JDK and sets up Gradle with caches. |
| [`skip_ci`](skip_ci/README.md) | Tells if the PR title has a skip token. |
| [`unit_tests`](unit_tests/README.md) | Runs unit tests and uploads the reports. |
| [`write-gradle-secrets`](write-gradle-secrets/README.md) | Writes KEY=VALUE secrets to a Gradle properties file. |

### App repos

| Action | What it does |
| --- | --- |
| [`app_version`](app_version/README.md) | Checks a version and computes the Android `versionCode`. |
| [`create_version_tag`](create_version_tag/README.md) | Creates the next version tag from a PR title. |
| [`deploy_firebase`](deploy_firebase/README.md) | Uploads a build to Firebase App Distribution. |
| [`deploy_playstore`](deploy_playstore/README.md) | Publishes an AAB to Google Play. |
| [`detect_code_changes`](detect_code_changes/README.md) | Tells if a change touches code or only docs. |
| [`fcm_timezone_targets`](fcm_timezone_targets/README.md) | Builds FCM topic targets for a time window. |
| [`get_fcm_access_token`](get_fcm_access_token/README.md) | Gets an OAuth2 token for the FCM API. |
| [`publish_play_listing`](publish_play_listing/README.md) | Publishes the Play Store listing. |
| [`send_fcm_notification`](send_fcm_notification/README.md) | Sends one ready FCM message. |
| [`send_fcm_to_targets`](send_fcm_to_targets/README.md) | Sends a data FCM message to many targets. |

### Library repos

| Action | What it does |
| --- | --- |
| [`backfill_maven_r2`](backfill_maven_r2/README.md) | Copies artifacts from Maven Central to the R2 Maven repo. |
| [`bump_module_version`](bump_module_version/README.md) | Raises the version of Gradle modules and commits it. |
| [`compute_changed_modules`](compute_changed_modules/README.md) | Finds the Gradle modules that changed. |
| [`get_module_version`](get_module_version/README.md) | Reads the version of a Gradle module. |
| [`git_sync`](git_sync/README.md) | Pulls the remote branch and rebases. |
| [`konan_cache`](konan_cache/README.md) | Caches the Kotlin/Native compiler (`~/.konan`), one entry per Kotlin version. |
| [`publish`](publish/README.md) | Publishes modules to Maven Central (kept for rollback). |
| [`publish_maven_r2`](publish_maven_r2/README.md) | Publishes signed modules to the Maven repo on Cloudflare R2. |
| [`trigger_convention_update`](trigger_convention_update/README.md) | Sends a dispatch event to another repo. |

## More

- [Conventions](docs/conventions.md): security and maintenance rules.
- [`publish_maven_r2`](publish_maven_r2/README.md): includes the Maven repo on Cloudflare R2.

To change an action, edit `<name>/action.yml`, its scripts and its `README.md` in the same PR.

## How an action is built

An `action.yml` has only the wiring. The logic lives in `<name>/scripts/` (`.sh` or `.py` files), and each step runs one script, for example `run: bash "$GITHUB_ACTION_PATH/scripts/compute.sh"`. Inputs reach the script only through `env:`. See the [conventions](docs/conventions.md#keep-actionyml-thin-logic-lives-in-scripts) for the rules and how to test a script on your machine.
