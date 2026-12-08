# `compute_changed_modules`

Reads `settings.gradle.kts`, finds the modules that changed, and returns a JSON array you can use as a job matrix.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `modules` | no | - | Optional JSON array that replaces the detection, or `all` for every module. |

## Outputs

| Name | Meaning |
| --- | --- |
| `value` | JSON array of changed module paths. |
| `hasModules` | `true` if at least one module changed. |

## Secrets and permissions

None.

## Notes

- On a pull request it compares the PR base with the head. Use `fetch-depth: 0`, or the step fails.
- Ignores Markdown files (`.md`). A change with only `.md` files gives an empty array and `hasModules` is `false`.
- Writes the result to the job summary.

## Example

```yaml
jobs:
  changed:
    runs-on: ubuntu-latest
    outputs:
      modules: ${{ steps.changed.outputs.value }}
    steps:
      - uses: actions/checkout@v6
        with:
          fetch-depth: 0
      - id: changed
        uses: raxden/android-github-actions/compute_changed_modules@master
  build:
    needs: changed
    strategy:
      matrix:
        module: ${{ fromJson(needs.changed.outputs.modules) }}
```

## See also

- [`bump_module_version`](../bump_module_version/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
