# Development Setup Guide

Looking to contribute? Great! Here's some actions that are required to get started.

## Flutter

The bread and butter! Flutter is an open source framework for building beautiful, natively compiled, multi-platform applications from a single codebase. It's also how we make AniVerse.  
Follow the installation guide based on your development platform: [Install | Flutter](https://docs.flutter.dev/get-started/install)

> [!NOTE]  
> This project is built in CI with Flutter SDK 3.50.0.  
> If you'd like to use multiple versions on your machine, a suggestion is to use [fvm](https://fvm.app/) to manage your different versions

## Java JDK

At the time of writing, you need to install the Java 19 JDK.  
If you maintain multiple versions, you can specify the path directly for Flutter with `flutter config --jdk-dir=/path/to/jdk`.

> [!NOTE]  
> For users of Homebrew (MacOS), you'll need to install the JDK manually  
> This is because Java 19 is EoL and the cask has been pruned  
> If you'd like to use multiple versions on your machine, a suggestion is to use [jEnv](https://github.com/jenv/jenv) to manage your different versions

## Simulators

If you're looking to test your changes on a virtual device, we recommend you get set up with [Android Studio (Android)](https://developer.android.com/studio) and/or [Xcode (iOS)](https://developer.apple.com/xcode/).

> [!NOTE]  
> Xcode and the iOS simulator is only available on MacOS (or via. VM)

## .env file

Flutter will not run/build the app if the environment file is missing.  
You can stub these values for local development purposes.  
To do so, create a `.env` file with the following content:

```env
AL_CLIENT_ID=0
AL_CLIENT_SECRET=0
MAL_CLIENT_ID=0
MAL_CLIENT_SECRET=0
SIMKL_CLIENT_ID=0
SIMKL_CLIENT_SECRET=0
CALLBACK_SCHEME=aniverse://callback
```

Every other key is optional; the feature behind it stays off until you set it.

### Getting the keys

Create an app on each site and register **`aniverse://callback`** as its redirect URL, exactly as written.

| `.env` keys | Turns on | Where to create it |
| --- | --- | --- |
| `AL_CLIENT_ID`, `AL_CLIENT_SECRET` | AniList login | https://anilist.co/settings/developer |
| `MAL_CLIENT_ID`, `MAL_CLIENT_SECRET` | MyAnimeList login and data | https://myanimelist.net/apiconfig |
| `SIMKL_CLIENT_ID`, `SIMKL_CLIENT_SECRET` | Simkl login and data | https://simkl.com/settings/developer |
| `TRAKT_CLIENT_ID` | Trakt | https://trakt.tv/oauth/applications |
| `MANGABAKA_CLIENT_ID` | MangaBaka login | https://mangabaka.org/developers → New application, type *Native App*, **Public application** on |
| `GIT_CLIENT_ID`, `GIT_CLIENT_SECRET`, `GIT_CALLBACK_SCHEME` | Cloud sync through GitHub Gists | https://github.com/settings/developers → OAuth Apps |
| `TMDB_API_KEY` | Extra artwork and metadata | https://www.themoviedb.org/settings/api |
| `UPDATE_URL` | Update notices inside the app | Only without a [public repository](#publish-to-a-public-repository): a JSON file on your website |
| `DISCORD_APP_ID` | Shows "AniVerse" in Discord on desktop | https://discord.com/developers/applications |
| `COMMENTS_BASE_URL` | Comments | A comments server you run |
| `BOT_BASE_URL`, `BOT_API_SECRET` | Push notification registration | A notification server you run |
| `WATCHIUM_SERVER_URL`, `WATCHIUM_API_TOKEN` | Watch Together | A Watchium server you run |

Anything in `.env` is packed into the app and can be extracted from it. Never put a password or a server admin key there.

### Firebase (push notifications)

Firebase is off until you connect your own project:

```sh
dart pub global activate flutterfire_cli
flutterfire configure --android-package-name=com.sahanofc.aniverse --ios-bundle-id=com.sahanofc.aniverse
```

This replaces `lib/firebase_options.dart` and adds `android/app/google-services.json`.

### App name, credits and links

Name, developer credit, community links and donation details are in `lib/config/app_info.dart`. An empty link hides its button.

## Run the App

Time to see your changes come to life? If you've made any changes to the packages it's best to run `clean` and then `pub get`.

```sh
flutter clean
flutter pub get
flutter run
```

## Build the App

Release builds need the `.env` file above. Each platform must be built on its own OS (macOS for iOS/macOS, Windows for Windows, Linux for Linux).

### Android

Release builds are signed with the key in `android/key.properties` (git-ignored, never commit it):

```properties
storeFile=C:/path/to/your-release.jks
storePassword=your-store-password
keyAlias=your-key-alias
keyPassword=your-key-password
```

No keystore yet? Create one with `keytool -genkey -v -keystore release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias aniverse`.

```sh
flutter build apk --release                                  # universal APK
flutter build apk --release --split-per-abi                  # one APK per CPU (smaller)
flutter build apk --release --target-platform android-arm64  # modern phones only
```

Output: `build/app/outputs/flutter-apk/`.

> [!NOTE]  
> Android only lets you update an app signed with the same key. Switching keys means uninstalling first, which wipes app data.

### Windows

Needs Visual Studio with the **Desktop development with C++** workload, plus [Inno Setup 6](https://jrsoftware.org/isinfo.php) for the installer.

```sh
flutter build windows --release            # app in build/windows/x64/runner/Release
dart run inno_bundle:build --release       # generates the installer script
```

### Linux

```sh
sudo apt-get install ninja-build cmake clang mpv libgtk-3-dev libblkid-dev liblzma-dev pkg-config libmpv-dev webkit2gtk-4.1
flutter build linux --release              # app in build/linux/x64/release/bundle
```

### macOS / iOS

Needs Xcode.

```sh
flutter build macos --release
flutter build ios --release --no-codesign  # unsigned; sign or sideload the .ipa yourself
```

### Build every platform with GitHub Actions

The **Build and Release AniVerse** workflow (`.github/workflows/build.yml`) builds Android, iOS, Linux, Windows and macOS, then publishes a GitHub Release.

1. On a fork, enable Actions first: **Actions** tab → *I understand my workflows, go ahead and enable them*.
2. Add repository secrets under **Settings → Secrets and variables → Actions**:

   | Secret | Purpose |
   | --- | --- |
   | `KEYSTORE_BASE64` | Android keystore, base64-encoded (`base64 -w0 release.jks`) |
   | `KEYSTORE_PASSWORD` | Keystore password (also used as the key password) |
   | `KEY_ALIAS` | Key alias |
   | `AL_CLIENT_ID`, `AL_CLIENT_SECRET` | AniList login |
   | `MAL_CLIENT_ID`, `MAL_CLIENT_SECRET` | MyAnimeList login |
   | `SIMKL_CLIENT_ID`, `SIMKL_CLIENT_SECRET` | Simkl login |
   | `CALLBACK_SCHEME` | `aniverse://callback` |
   | `PUBLIC_REPO_TOKEN` | Publishes releases, see [below](#publish-to-a-public-repository) |
   | Any other key from the `.env` table above | Same value as your `.env` |

   The Android build fails without the three keystore secrets; missing login secrets only disable those logins.
3. To test, run **Actions → Build and Release AniVerse → Run workflow** and pick `android` or `all`. Test builds make the 64-bit (`arm64-v8a`) APK only; tags make all four. The files appear under **Artifacts** on the run page; nothing is published.
4. To publish a release:
   1. Raise **both** numbers in `pubspec.yaml`, for example `version: 1.0.1+2`, and `version` under `inno_bundle` in the same file. Android refuses an APK whose second number is lower than the installed one.
   2. Add a `## 1.0.1` section to `RELEASE_NOTES.md`. People see it on the release page and in the app's update message.
   3. Push the tag `v1.0.1`. This builds every platform and creates the GitHub Release. The workflow stops right away when the tag, versions and notes do not match.

   For a test version, use `-alpha`, `-beta` or `-rc`, such as `0.6.0-beta+2`, and leave it out of the `inno_bundle` version. Raise the numbers for the next one; the app does not recognise `beta2`. The tag may leave out a final zero: `v0.6-beta`.

In a private repository, builds use up the account's free Actions allowance, and macOS minutes cost about ten times as much as Linux ones. Set the repository variable `SKIP_APPLE` to `true` to leave out macOS and iOS.

The AUR/Scoop/Chocolatey step is off unless you set the repository variable `PUBLISH_PACKAGES` to `true`.

### Publish to a public repository

Builds can run in a private repository while everyone downloads from a public one, even on another account:

1. Create the public repository with a README. GitHub allows no release in an empty repository.
2. On the account that owns it, open **Settings → Developer settings → Personal access tokens → Fine-grained tokens → Generate new token**. Choose *Only select repositories* and that repository, and give it **Contents: Read and write**.
3. In the private repository, under **Settings → Secrets and variables → Actions**, add the token as the secret `PUBLIC_REPO_TOKEN`. On the **Variables** tab, add `PUBLIC_REPO` with the value `owner/name`.

Every tag then puts the installers and `update.json` in a release there, and the app looks for updates in that repository's latest release. Until the first stable version is out, everyone gets the betas. After that, a version such as `1.1.0-beta` becomes a pre-release that is offered only to people who turned on beta updates. Create a new token before the old one expires.

Set the variable `PUBLISH_SOURCE` to `true` to add the source code as a `.tar.gz`. The bundled extension plugin is under GPLv3 with an extra term: the source of an app that ships it has to be public.

## App updates

The app reads a JSON file every time it starts. When the file lists a newer version, the app shows the notes and installs the file for that device. With `PUBLIC_REPO` set, the workflow creates this file and the app knows where it is, so there is nothing to do here.

To use your own website instead, leave `PUBLIC_REPO` out and put the address of the file in the `UPDATE_URL` secret; it has to start with `https://`:

```json
{
  "version": "1.0.1",
  "notes": "### What's new\n- Faster start\n- Bug fixes",
  "url": "https://example.com/files/AniVerse-1.0.1-arm64.apk"
}
```

`notes` accepts Markdown. `url` has to download the APK directly, without a page in between. Optional fields:

| Field | Purpose |
| --- | --- |
| `downloads` | One link per device type: `arm64`, `arm32`, `x86_64`, `windows`, `macos`, `linux`, `ios`. On Android, `url` is used when the CPU has no link here |
| `beta` | A second `version`, `notes`, `url` and `downloads`, only for people who turned on beta updates |
| `plugin` | `version`, `notes` and `url` of the extension plugin. Without it the app checks the plugin's own releases |

Upload the APK first and change the JSON file last, once the APK link works.

Keep giving people the same kind of APK. Per-CPU APKs carry a higher internal number than the universal one, so Android refuses to replace an `arm64` install with the universal APK.

### Extension plugin and repositories

The Android build downloads the current stable plugin into `assets/runtime/`, so Aniyomi extensions work right after installing. When a newer plugin appears, the app shows an update sheet for it. The repositories every install starts with are in `lib/services/default_extension_repos.dart`.

## Troubleshooting

### Flutter Related

Your first course of action should always be `flutter doctor`.  
We'd also recommend reading and parsing the error output, as Flutter is quite verbose and helpful when it comes to the stack trace.

## Community

Questions and ideas are welcome in [Issues](https://github.com/Shan-droid770/AniVerse/issues).
