# `write-gradle-secrets`

Writes the `KEY=VALUE` lines you give it to a properties file that Gradle reads.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `properties` | no | - | Lines of `KEY=VALUE`. |
| `properties-file` | no | `config/secrets.properties` | Path of the file to write. |

## Outputs

None.

## Secrets and permissions

The secrets you put in `properties`.

## Notes

- Only the pairs you pass are written. Use secrets for the values.
- The default file is `config/secrets.properties`.

## Example

```yaml
- uses: raxden/android-github-actions/write-gradle-secrets@master
  with:
    properties: |
      MAPS_API_KEY=${{ secrets.MAPS_API_KEY }}
```

## See also

- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
