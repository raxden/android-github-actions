# Conventions

Rules for changing the actions in this repo. They keep the actions safe and the consumer repos stable.

## Shared actions reach every repo at once

- Consumers use `@master`. A merged change applies to all repos at once.
- To test a risky change, open a draft PR in a consumer repo that uses `@my-branch`. Switch back to `@master` after the merge.
- Pin a tag or a commit SHA when you need a fixed version.

## Pass expressions through `env`

Never write `${{ ... }}` inside a `run:` script. Put the value in `env:` and read it as a shell variable.

```yaml
- shell: bash
  env:
    TITLE: ${{ inputs.title }}
  run: echo "$TITLE"
```

This stops script injection from untrusted text, such as PR titles and commit messages. Inputs that need this rule say so in their page (for example `title` and `message`).

## Use `set -euo pipefail`

Shell steps start with `set -euo pipefail`, so an error stops the step.

## Check workflows with actionlint

- Run [`actionlint`](../actionlint/README.md) on every workflow change.
- To update the actionlint version, change `ACTIONLINT_VERSION` and `ACTIONLINT_SHA256` together in `actionlint/action.yml`.

## Keep version tags in commit order

[`create_version_tag`](../create_version_tag/README.md) makes tags in commit order:

- The new tag is the highest `MAJOR.MINOR.PATCH` tag, raised by one.
- The commit must come after the commit of the highest tag. Otherwise no tag is made and `skipped` is `true`.
- A deploy job must not run when `version` is empty.

## Keep secrets out of logs

- Pass secrets as inputs from the caller. Do not write secret values in docs or logs.
- Actions that write credential files remove them at the end (for example `publish_play_listing`).

## Save time and space

- Skip the artifact download when the same job built the files: `download-artifact: 'false'` or `download: 'false'`, and `upload-files: 'false'`.
- Run [`prune_build_outputs`](../prune_build_outputs/README.md) at the end of a job, so the cache save has space.
- Run [`clean_gradle_caches`](../clean_gradle_caches/README.md) to delete old cache entries.

## One page per action

Each action has a `README.md` in its folder. Check inputs and outputs against `action.yml` when you change them.

## See also

- [README](../README.md)
