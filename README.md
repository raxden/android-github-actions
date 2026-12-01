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
Do not add `.github/workflows/` to this repo: the old task would replace the
consumers' workflows with it.

## Repo-specific actions

Actions that only make sense in one repo belong in that repo's
`.github/local-actions/<name>/action.yml`. They are never synced or overwritten.

## Editing

Edit the action under `actions/<type>/<name>/` here, then re-run
`downloadGithubActions` in each consumer. Local edits in a consumer's
`.github/actions/` are overwritten on the next sync.
