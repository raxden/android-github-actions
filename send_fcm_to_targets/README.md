# `send_fcm_to_targets`

Sends one data-only, high-priority FCM message to each target (token, topic or condition). It writes a table of results to the job summary.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `access_token` | yes | - | OAuth2 token from `get_fcm_access_token`. |
| `firebase-project-id` | yes | - | Firebase project ID. |
| `targets` | yes | - | JSON array of targets. `kind` is `token`, `topic` or `condition`. |
| `payload` | yes | - | JSON string sent as `data.payload`. |
| `priority` | no | `HIGH` | Android message priority. |
| `ttl` | no | - | Android TTL, for example `3600s`. Empty: no TTL. |
| `title` | no | `FCM notifications` | Heading of the job summary. |

## Outputs

| Name | Meaning |
| --- | --- |
| `sent` | Messages accepted by FCM (HTTP 200). |
| `failed` | Number of messages that failed. |

## Secrets and permissions

Secret with the Firebase project ID (for example `FIREBASE_PROJECT_ID`).

## Notes

- `targets` has the format made by `fcm_timezone_targets`: `[{"label", "kind", "value"}]`.
- `data.payload` of every message is the `payload` input.
- One failed send does not stop the others. The step fails at the end if any send failed.
- The access token and device tokens are masked in the logs.
- Needs `jq` (on Ubuntu runners). No checkout needed.

## Example

```yaml
- uses: raxden/android-github-actions/send_fcm_to_targets@master
  with:
    access_token: ${{ steps.auth.outputs.access_token }}
    firebase-project-id: ${{ secrets.FIREBASE_PROJECT_ID }}
    targets: ${{ steps.plan.outputs.targets }}
    payload: '{"type":"inactivity_reminder"}'
```

## See also

- [`fcm_timezone_targets`](../fcm_timezone_targets/README.md)
- [`get_fcm_access_token`](../get_fcm_access_token/README.md)
- [`send_fcm_notification`](../send_fcm_notification/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
