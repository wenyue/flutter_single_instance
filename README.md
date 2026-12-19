# Flutter Single Instance

A simple way to check if your application is already running.

| Platform | Support |
| -------- | ------- |
| Android  | ⚠️      |
| iOS      | ⚠️      |
| Web      | ⚠️      |
| macOS    | ✅      |
| Windows  | ✅      |
| Linux    | ✅      |

✅ - Confirmed working. <br/>
⚠️ - Always reports as first instance.

> Note: In debug builds, this package will always report as the first instance to allow for easier testing. You can disable this behavior by setting `debugMode` to false.

## Installation

Add `flutter_single_instance` as a dependency in your `pubspec.yaml` file.

```bash
flutter pub add flutter_single_instance
```

### MacOS

Disable sandboxing and enable networking in `macos/Runner/DebugProfile.entitlements` and `macos/Runner/Release.entitlements` files.

```xml
<key>com.apple.security.app-sandbox</key>
<false/>

<key>com.apple.security.network.server</key>
<true/>

<key>com.apple.security.network.client</key>
<true/>
```

- `com.apple.security.app-sandbox`: Set to false to allow access to the filesystem.
- `com.apple.security.network.server`: Set to true to allow the app to act as a server and listen for incoming focus requests.
- `com.apple.security.network.client`: Set to true to allow the app to act as a client and send focus requests to the server (i.e. the main instance).

## Usage

A simple usage example:

```dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_single_instance/flutter_single_instance.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();

  if (await FlutterSingleInstance().isFirstInstance()) {
    runApp(const MyApp());
  } else {
    print("App is already running");

    final err = await FlutterSingleInstance().focus();

    if (err != null) {
      print("Error focusing running instance: $err");
    }

    exit(0);
  }
}
```

## Request a reply without focusing the window

Use a separate request when the launcher needs a result from the running app.
Both the request and the reply must be JSON objects.

```dart
final instance = FlutterSingleInstance();
if (await instance.isFirstInstance()) {
  FlutterSingleInstance.onRequest = (metadata) async {
    return {'pong': metadata['ping']};
  };
} else {
  final reply = await instance.request(
    {'ping': 42},
    timeout: const Duration(seconds: 5),
  );
  print(reply['pong']); // 42
}
```

The local server does not authenticate callers. Validate input and limit what
the handler can do. An older server or a missing handler returns the gRPC
`UNIMPLEMENTED` status. Handler failures return `INTERNAL`. The default timeout
is 30 seconds. A timeout can leave work in progress. The client never retries
the request or falls back to `focus()`.

## Advanced usage

Most applications only need `isFirstInstance()`. It acquires ownership and
starts listening in one step. Keep using its existing retry options and static
callbacks. Use `acquire()` instead when initialization must finish before other
processes can send work, or when a short-lived launch should never listen.

```dart
final instance = FlutterSingleInstance();
final result = await instance.acquire();
if (result == InstanceAcquisition.existing) {
  final error = await instance.focus();
  exit(error == null ? 0 : 1);
}

await initializeApplication();
await instance.listen();
```

Both `acquired` and `acquiredAfterWaiting` mean this process owns the instance.
The latter records contention on the discovery lock. A caller that cannot
continue after waiting can exit before initializing. A busy lock raises
`TimeoutException` after the configured timeout (30 seconds by default).

Call `listen(onFocus: handleFocus)` to receive data. Plain window activation
requires no callback. With deferred listening, undelivered metadata and
handler failures return an error. Never replay a call after a lost reply.

Call `beginShutdown()` before cleanup to reject new calls and withdraw the
endpoint permanently. Ownership lasts until process exit. Both APIs share
the same discovery protocol. Choose one entry point per process. Older
binaries that use whole-file locks cannot participate in deferred discovery.
The local endpoint does not authenticate callers.

## Web and other unsupported platforms

You can safely use this package in web and other unsupported platforms. It will always return `true` for `isFirstInstance` method.

## Limitations

- ~~Currently this package does not provide a way to bring the existing instance to the front. If you have any ideas on how to achieve this, please open an issue or a pull request.~~ This limitation has been resolved in version 1.2.0.
