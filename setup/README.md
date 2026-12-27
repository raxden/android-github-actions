# `setup`

Installs a JDK and sets up Gradle with optional caches. Run it before any action that uses Gradle.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `java-version` | no | `17` | Java version. |
| `distribution` | no | `temurin` | JDK distribution. |
| `gradle-cache` | no | `true` | Cache Gradle dependencies. |
| `gradle-cache-cleanup` | no | `true` | Remove stale Gradle cache entries at the end of the run. |
| `gradle-cache-read-only` | no | - | Make the Gradle cache read-only. Empty: `setup-gradle` default. |
| `gradle-encryption-key` | no | - | Base64 key to store the configuration cache. Empty: it is not stored. |
| `gradle-job-summary` | no | `on-failure` | When to add the Gradle job summary: `always`, `on-failure` or `never`. |
| `free-disk-space` | no | `false` | Remove unused preinstalled tools to free 15-25 GB. The Android SDK stays. Ignored on a self-hosted runner. |
| `build-logic-cache-path` | no | - | Included build output path to cache, for example `build-logic/convention/build`. Empty: off. |
| `robolectric-cache` | no | `false` | Cache the Robolectric `android-all` jars in `~/.m2/repository/org/robolectric`. |

## Outputs

None.

## Secrets and permissions

Secret for `gradle-encryption-key` (optional).

## Notes

- It uses `actions/setup-java` and `gradle/actions/setup-gradle`.
- `build-logic-cache-path` and `robolectric-cache` add extra caches. Read-only runs only restore them. Other runs also save them in the post step, so nothing may delete those paths before the job ends.
- On a self-hosted runner (`runner.environment` is `self-hosted`), the machine keeps its files between jobs, so the action:
  - does not free disk space;
  - turns off the `setup-gradle` cache, even if `gradle-cache` is `true`;
  - skips the `build-logic-cache-path` and `robolectric-cache` caches.
- `actions/checkout` removes untracked files by default, so build outputs inside the workspace do not stay between jobs.
- Read-only cache runs (for example on PRs) use `gradle-cache-read-only: 'true'`. Empty keeps the `setup-gradle` default (write only on the default branch).

## Example

```yaml
- uses: actions/checkout@v6
- uses: raxden/android-github-actions/setup@master
  with:
    build-logic-cache-path: build-logic/convention/build
    free-disk-space: 'true'
```

## See also

- [`prune_build_outputs`](../prune_build_outputs/README.md)
- [`clean_gradle_caches`](../clean_gradle_caches/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
