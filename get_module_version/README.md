# `get_module_version`

Reads the version of a module from its `version.properties`, in shell. The Gradle `getVersion` task is only a fallback.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `module` | yes | - | Gradle module path, for example `:bom`. |

## Outputs

| Name | Meaning |
| --- | --- |
| `version` | Version of the module, `MAJOR.MINOR.PATCH`. |
| `version-code` | Android `versionCode`. |

## Secrets and permissions

None.

## Notes

- It reads the same file as the `android-plugins` versioning plugin.
- `version-code` formula: `MAJOR*1000000 + MINOR*10000 + PATCH*100 + DEV`. `DEV` comes from the version file (0 if missing).
- `version-code` is empty if the Gradle fallback was used and the version is not `MAJOR.MINOR.PATCH`.

## Example

```yaml
- id: v
  uses: raxden/android-github-actions/get_module_version@master
  with:
    module: ':bom'
```

## See also

- [`bump_module_version`](../bump_module_version/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
