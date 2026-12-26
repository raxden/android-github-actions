# `trigger_convention_update`

Sends a `repository_dispatch` event to a repo of the owner `raxden`. It is used to update the BOM version in `android-convention`.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `repository` | yes | - | Repository name, for example `android-convention`. The owner is always `raxden`. |
| `event-type` | yes | - | Event type, for example `update-commons-bom`. |
| `version` | yes | - | Version to update to. |
| `token` | yes | - | Personal access token with read and write access to the target repo. |

## Optional environment variables

Set them with `env:` on the step if you need other values. The action does not take them as inputs.

| Name | Default | Meaning |
| --- | --- | --- |
| `DISPATCH_MAX_ATTEMPTS` | `4` | How many times the request is tried (whole number from 1 to 999). |
| `DISPATCH_RETRY_SLEEP_SECONDS` | `5` | Base wait in seconds. Before try N+1 the script waits N times this value. |

## Checks and retries

- `repository` must match `^[A-Za-z0-9._-]+$` (a bare name, no owner), `event-type` must match `^[a-z0-9-]+$` and `version` must be `MAJOR.MINOR.PATCH`. Anything else fails before any call.
- The version is sent as a JSON string (`client_payload.version`).
- Transient errors are retried: network errors (no HTTP status), HTTP 5xx, 429 and a 403 whose message says "rate limit". Each failed try prints a `::warning::` with the try number and the status.
- Permanent errors fail at once with `::error::`: 401 (bad token), 404 (wrong repo), 422 (bad payload) and any other 4xx.
- After the last try the step fails with `::error::`. The step summary line is written only on success.

## Tests

`bash trigger_convention_update/tests/run_tests.sh` (offline, fake `gh`).

## Outputs

None.

## Secrets and permissions

Secret with a personal access token (for example `CI_CONVENTION_PAT`).

## Example

```yaml
- uses: raxden/android-github-actions/trigger_convention_update@master
  with:
    repository: android-convention
    event-type: update-commons-bom
    version: ${{ steps.v.outputs.version }}
    token: ${{ secrets.CI_CONVENTION_PAT }}
```

## See also

- [`get_module_version`](../get_module_version/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
