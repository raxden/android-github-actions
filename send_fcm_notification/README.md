# `send_fcm_notification`

Sends one complete FCM message through the Firebase Cloud Messaging HTTP v1 API.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `access_token` | yes | - | OAuth2 access token for the FCM API. |
| `firebase_project_id` | yes | - | Firebase project ID. |
| `message` | yes | - | FCM message as JSON. |

## Outputs

None.

## Secrets and permissions

Secret with the Firebase project ID (for example `FIREBASE_PROJECT_ID`).

## Notes

- To send to many targets, use `send_fcm_to_targets`.

## Example

```yaml
- uses: raxden/android-github-actions/send_fcm_notification@master
  with:
    access_token: ${{ steps.auth.outputs.access_token }}
    firebase_project_id: ${{ secrets.FIREBASE_PROJECT_ID }}
    message: '{"message":{"topic":"news","data":{"type":"hello"}}}'
```

## See also

- [`get_fcm_access_token`](../get_fcm_access_token/README.md)
- [`send_fcm_to_targets`](../send_fcm_to_targets/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
