# `create_version_tag`

Creates the next `MAJOR.MINOR.PATCH` annotated tag on the current commit and pushes it. If the commit already has such a tag, it reuses it.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `title` | yes | - | PR title or commit subject. Decides the bump and is the tag text. Passed through `env`. |
| `pr-number` | no | - | PR number added to the tag text as `(#N)`. |
| `git-user-name` | no | `github-actions[bot]` | Tagger name. |
| `git-user-email` | no | `41898282+github-actions[bot]@users.noreply.github.com` | Tagger email. |
| `dry-run` | no | `false` | `true`: compute and log the version. Create no tag. |

## Outputs

| Name | Meaning |
| --- | --- |
| `version` | The tag, or the reused tag. In a dry run: the tag that would be made. |
| `reused` | `true` if the commit already had a version tag. |
| `previous` | Tag the new version came from. Empty if reused. |
| `bump` | `major`, `minor` or `patch`. Empty if reused. |
| `skipped` | `true` if no tag was made because a newer commit is already tagged. |

## Secrets and permissions

Permission `contents: write`.

## Notes

- Bump rule from the leading `[Type]` of the title: `[Major]` is major, `[Feature]` is minor, anything else is patch. The `bump` output of `pr_info` is not used (it also reads the words major/minor anywhere in the title).
- The next version comes from the highest existing tag (`sort -V`). If the push loses a race, the action fetches the tags and tries again (up to 5 times).
- Tags must follow commit order. If a newer commit is already tagged, it creates nothing, prints a warning and sets `skipped` to `true`. `version` is empty then, so do not deploy.
- If the highest tag is not on the pushed branch, the step fails. It also fails when no base tag exists.
- The annotation is the title. ` (#N)` is added when `pr-number` is set.
- Needs `fetch-depth: 0`. A shallow clone fails the ancestry check.
- Tags pushed with `GITHUB_TOKEN` do not start other workflows.

## Example

```yaml
- uses: actions/checkout@v6
  with:
    fetch-depth: 0
- id: pr
  uses: raxden/android-github-actions/pr_info@master
- id: tag
  uses: raxden/android-github-actions/create_version_tag@master
  with:
    title: ${{ steps.pr.outputs.title }}
    pr-number: ${{ steps.pr.outputs.number }}
```

## See also

- [`pr_info`](../pr_info/README.md)
- [`app_version`](../app_version/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
