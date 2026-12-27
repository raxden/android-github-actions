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

The script then reads the shell variable. This stops script injection from untrusted text, such as PR titles and commit messages. Inputs that need this rule say so in their page (for example `title` and `message`).

## Keep `action.yml` thin: logic lives in scripts

An `action.yml` holds only the wiring: `inputs`, `outputs`, and steps with `uses:`, `if:`, `env:` and a one-line `run:`. Any logic longer than about 3 shell lines goes into a script next to the action:

```text
<action>/
  action.yml
  README.md
  scripts/
    <verb>.sh     # shell logic
    <name>.py     # embedded Python programs
```

The step calls the script and passes every input through `env:`:

```yaml
- shell: bash
  env:
    INPUT_VERSION: ${{ inputs.version }}
  run: bash "$GITHUB_ACTION_PATH/scripts/compute.sh"
```

Rules for the scripts:

- Shell scripts start with `#!/usr/bin/env bash` and `set -euo pipefail`. A header comment lists the env vars they read.
- They check that their env vars are set, and write outputs to `"$GITHUB_OUTPUT"` and summaries to `"$GITHUB_STEP_SUMMARY"`.
- Python scripts run with `python3 -I` and use only the standard library. The exception is `get_fcm_access_token`: it installs packages in the user site, so it runs `python3` without `-I`.
- A script that needs a sibling script finds it with `here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"`.
- Keep one-liners inline, for example `echo "x=y" >> "$GITHUB_OUTPUT"`.
- Moving logic into a script must not change behaviour: same inputs, outputs, exit codes and log text.

Test a script on your machine with fake inputs and a temporary output file:

```bash
INPUT_VERSION=1.2.3 GITHUB_OUTPUT=/tmp/out bash app_version/scripts/compute.sh
```

Run `shellcheck <action>/scripts/*.sh` and `python3 -m py_compile <action>/scripts/*.py` before you open a PR.

## Use `set -euo pipefail`

Shell scripts start with `set -euo pipefail`, so an error stops the step. Short inline steps follow the same rule.

## Check workflows with actionlint

- Run [`actionlint`](../actionlint/README.md) on every workflow change.
- To update the actionlint version, change `ACTIONLINT_VERSION`, `ACTIONLINT_SHA256_LINUX_AMD64` and `ACTIONLINT_SHA256_DARWIN_ARM64` together in `actionlint/action.yml`.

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

## CI

`.github/workflows/ci.yml` runs on every pull request and on pushes to `master`. This repo has no Gradle build, so the checks are small and fast.

| Job | What it checks | Run it locally |
|---|---|---|
| `Shellcheck` | `shellcheck` on every tracked `*.sh` file, with no severity filter | `bash .github/scripts/run_shellcheck.sh` |
| `Offline tests` | Every `<action>/tests/run_tests.sh` (no network, no credentials) | `bash .github/scripts/run_offline_tests.sh` |
| `Actions and workflows` | Every `<action>/action.yml` (valid YAML, `name`, `description`, `composite`, `shell` on every `run` step, no `${{ }}` inside `run`) and `actionlint` on the workflows | `ruby .github/scripts/check_actions.rb` and `actionlint .github/workflows/*.yml` |
| `Status` | Fails unless the three jobs above succeed. Use this one check name if you need a required check | - |

- The tools need `shellcheck`, `actionlint`, `ruby`, `jq`, `openssl`, `curl`, `python3` and bash 4 or newer (`brew install shellcheck actionlint bash`).
- Add a new offline test as `<action>/tests/run_tests.sh`: the CI finds it by name.
- Old `${{ }}` uses inside `run` can be listed in `.github/scripts/run-expression-allowlist.txt` (`<path>|<step name>`). The list is empty today. The check fails on new violations and on entries that are no longer needed.
- A `shellcheck` finding that is on purpose gets an inline `# shellcheck disable=SCxxxx # reason`.
