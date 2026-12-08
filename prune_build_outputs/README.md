# `prune_build_outputs`

Deletes the `build` folders of the workspace. Run it at the end of a job, so the cache save of `setup` has disk space.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `keep` | no | `build-logic/convention/build` | Included build output path that is not deleted. Use the same value as `build-logic-cache-path` of `setup`. |

## Outputs

None.

## Secrets and permissions

None.

## Notes

- It keeps `~/.gradle`, the root `.gradle` folder (configuration cache) and the path in `keep`.
- Without free space, the cache save can fail with `No space left on device`.
- It works on the current directory, so check out the repo first.

## Example

```yaml
- uses: raxden/android-github-actions/prune_build_outputs@master
  with:
    keep: build-logic/convention/build
```

## See also

- [`setup`](../setup/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
