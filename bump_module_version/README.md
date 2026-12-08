# `bump_module_version`

Raises the version of one or more Gradle modules by editing their `version.properties`. It makes one commit per module and can push.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `modules` | yes | - | JSON array of module paths, for example `[":libraries:core", ":bom"]`. |
| `version` | no | `patch` | Part to raise: `patch`, `minor` or `major`. |
| `push` | no | `true` | Push the commits (and tags) to origin. |
| `git-user-name` | yes | - | Commit author name. |
| `git-user-email` | yes | - | Commit author email. |
| `git-branch` | yes | - | Remote branch to rebase on and push to. |
| `git-create-tag` | no | `false` | Create a Git tag for each bumped version. |

## Outputs

| Name | Meaning |
| --- | --- |
| `versions` | JSON array: `[{"module":":x","from":"1.0.0","to":"1.0.1"}]`. Empty if nothing was bumped. |
| `new-version` | Version of the last bumped module. Empty if nothing was bumped. |
| `committed` | `true` if at least one commit was made. |

## Secrets and permissions

Permission `contents: write` when `push` is `true`.

## Notes

- It edits the file in shell. Gradle is only a fallback, so JDK and Gradle setup is not needed when every module has a version file.
- With `git-create-tag: 'true'` and `push: 'true'`, tags and branch are pushed together.
- The checkout must have push credentials when `push` is `true`.

## Example

```yaml
- id: bump
  uses: raxden/android-github-actions/bump_module_version@master
  with:
    modules: '[":bom"]'
    version: minor
    git-branch: ${{ github.ref_name }}
    git-user-name: ${{ vars.CI_GIT_USER_NAME }}
    git-user-email: ${{ vars.CI_GIT_USER_EMAIL }}
```

## See also

- [`get_module_version`](../get_module_version/README.md)
- [`compute_changed_modules`](../compute_changed_modules/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
