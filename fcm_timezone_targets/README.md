# `fcm_timezone_targets`

Finds the FCM topics for a notification that is sent at a given local hour. Topics are named by UTC offset.

## Inputs

| Name | Required | Default | Meaning |
| --- | --- | --- | --- |
| `topic-prefix` | yes | - | Topic name prefix, for example `radio_daily`. |
| `start-hour` | yes | - | First local hour (0-23) of the window. |
| `end-hour` | no | - | Last local hour (0-23), inclusive. Empty: same as `start-hour`. |
| `utc-offset` | no | - | Forced UTC offset (-12 to 14). It replaces the window. |
| `max-topics-per-condition` | no | `5` | Maximum topics in one FCM condition. FCM allows 5. |

## Outputs

| Name | Meaning |
| --- | --- |
| `targets` | JSON array of `{"label","kind","value"}`. |
| `count` | Number of targets. |
| `description` | One-line description of the run. |

## Secrets and permissions

None.

## Notes

- Topic names: `<topic-prefix>_utc_p<N>`, `<topic-prefix>_utc_m<N>` and `<topic-prefix>_utc_0`, for offsets -12 to 14.
- A scheduled run targets each offset whose local hour (UTC hour + offset, modulo 24) is inside `start-hour`..`end-hour`.
- With `utc-offset` set, only that offset is used.
- Topics are grouped in FCM conditions of at most `max-topics-per-condition`. A group of one stays a plain topic.
- It fails if the forced offset is not valid or no target is found. It needs `jq` (on Ubuntu runners). No checkout needed.
- It does not send anything. Give `targets` to `send_fcm_to_targets`.

## Example

```yaml
- id: plan
  uses: raxden/android-github-actions/fcm_timezone_targets@master
  with:
    topic-prefix: radio_daily
    start-hour: 10
    end-hour: 15
```

## See also

- [`send_fcm_to_targets`](../send_fcm_to_targets/README.md)
- [`get_fcm_access_token`](../get_fcm_access_token/README.md)
- [All actions](../README.md)
- [Conventions](../docs/conventions.md)
