# `detect_code_changes`

Sorts the changed files of a pull request or push into code and non-code. Use it to skip heavy jobs.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `non-code-paths` | no | `docs/*, marketing/*, .devin/*, app/src/main/play/*, *.md, .gitignore, LICENSE` | Glob patterns (one per line) of files that are not code. Default: `docs/*`, `marketing/*`, `.devin/*`, `app/src/main/play/*`, `*.md`, `.gitignore`, `LICENSE`. |
| `base-ref` | no | - | Revision to compare with HEAD. Empty: `HEAD^1` on pull requests, `github.event.before` on push. |

## Outputs

| Name | Meaning |
| --- | --- |
| `code` | `true` if at least one changed file is code (or the diff is empty or not available). `false` if all changed files are non-code. |
| `files` | Changed files, one per line. |

## Secrets and permissions

None.

## Notes

- Needs `actions/checkout` with `fetch-depth: 0` (or at least 2).
- It is safe by default: if the diff is empty or not available, `code` is `true`.
- Patterns are bash globs. `*` also matches `/`. Empty lines and lines that start with `#` are ignored.

## Example

```yaml
- uses: actions/checkout@v6
  with:
    fetch-depth: 0
- id: changes
  uses: raxden/android-github-actions/detect_code_changes@master
- if: steps.changes.outputs.code == 'true'
  run: echo "Run the build"
```

## See also

- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
