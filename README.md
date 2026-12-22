# Visit Logger

A small Flutter app for recording visits and syncing them when a network connection is available.

## Offline saving

Visits are written to a local Hive box on the device as soon as they are saved. The list is loaded from that box on startup, so visits remain available after closing and reopening the app without an internet connection. New visits start with a `pending` sync status.

## Sync and retry

Use the sync button to POST pending and failed visits to `https://jsonplaceholder.typicode.com/posts`. Successful requests are marked `synced`; requests that fail are marked `failed` and have their retry count incremented. Tap the retry icon on a failed visit to send that visit again. This endpoint is a placeholder and does not provide durable server storage.

## Run

```sh
flutter pub get
flutter run
```
