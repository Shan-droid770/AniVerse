The Android release workflow downloads the extension plugin into this folder, so
it ships inside the app:

- `anymex_runtime_host.apk`: the plugin
- `runtime_host.json`: its version, for example `{"version": "v2.8.0"}`

Both files are git-ignored. Without them the app still builds, and offers the
plugin as a download instead.

Source code and license of the plugin:
https://github.com/RyanYuuki/AnymeXExtensionRuntimeBridge
