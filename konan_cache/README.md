# `konan_cache`

Caches the Kotlin/Native compiler and its dependencies (`~/.konan`, over 1 GB), with one entry for each Kotlin version. Call it after `actions/checkout`, in jobs that compile iOS code.

The Kotlin version is read from `gradle/libraries.versions.toml` (the `kotlin = "..."` line). The run fails when there is none: an empty version would give a cache key that never changes.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `save` | no | `false` | `true`: restore, and save at the end of the job. `false`: only restore. |

Set `save: 'true'` in one `master` job only. The other jobs restore. After a new Kotlin version, jobs download the compiler until `master` saves the new cache.

The cache key is `konan-v1-<os>-<arch>-<kotlin version>`.

## Outputs

None.

## Secrets and permissions

None.

## Example

```yaml
- uses: actions/checkout@v7
- uses: raxden/android-github-actions/setup@master
- uses: raxden/android-github-actions/konan_cache@master
```

In the `master` job that saves the cache:

```yaml
- uses: raxden/android-github-actions/konan_cache@master
  with:
    save: 'true'
```

## Notes

- Offline tests: `konan_cache/tests/run_tests.sh`.

## See also

- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
