# `get_fcm_access_token`

Creates a short-lived OAuth2 access token from a Firebase service account. Use it for FCM HTTP v1 calls.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `service_credentials` | yes | - | Base64 Firebase service account JSON. |

## Outputs

| Name | Meaning |
| --- | --- |
| `access_token` | OAuth2 token for the FCM API. |

## Secrets and permissions

Secret with the service account (for example `SERVICE_FIREBASE_CREDENTIALS`).

## Notes

- The token is a secret. Give it to the next action as input and do not print it.

## Example

```yaml
- id: auth
  uses: raxden/android-github-actions/get_fcm_access_token@master
  with:
    service_credentials: ${{ secrets.SERVICE_FIREBASE_CREDENTIALS }}
```

## See also

- [`send_fcm_notification`](../send_fcm_notification/README.md)
- [`send_fcm_to_targets`](../send_fcm_to_targets/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
