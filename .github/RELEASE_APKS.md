# Signed release APK workflow

The workflow in [`workflows/release-apks.yml`](workflows/release-apks.yml) builds
the `app:assembleRelease` variant and publishes one signed APK artifact for each
ABI currently enabled by `app/build.gradle`:

- `armeabi-v7a`
- `arm64-v8a`
- `x86_64`

The APK filenames are generated from the APK manifest and have this form:

```text
<application-id>-<version-name>-<version-code>-<abi>.apk
```

The current `release` build type resolves to application ID
`org.mozilla.firefox`. The workflow reads the actual application ID, version
name, and ABI-specific version code from each generated APK rather than
duplicating those values in CI.

## Required repository secrets

Configure these in **Settings → Secrets and variables → Actions → Repository
secrets**:

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Base64-encoded contents of the user release `.jks`/`.keystore` file. Encode it without line wrapping, for example `base64 -w 0 release.keystore`. |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password. |
| `ANDROID_KEY_ALIAS` | Alias of the release key inside the keystore. |
| `ANDROID_KEY_PASSWORD` | Password for that key alias. |

Never commit the keystore, passwords, or a generated `local.properties` file.
The keystore is written only to the runner's temporary directory, removed after
signing, and is not uploaded as an artifact.

## Workflow configuration

The workflow is manual or tag-triggered (`v*`). It uses Java 21 and the Android
SDK/build tools already present on `ubuntu-latest`; it does not invoke
`sdkmanager` or install SDK packages. Change these top-level environment values
only when the source baseline requires it:

```yaml
FIREFOX_SOURCE_REPOSITORY: mozilla-firefox/firefox
FIREFOX_SOURCE_REF: main
JAVA_VERSION: '21'
```

This repository is an intentionally incomplete checkout of only
`mobile/android/fenix`; it is not used as build input. The workflow clones a
disposable sparse checkout of the complete Firefox source tree, including the
root `gradlew`, root Gradle configuration, `gradle/`, `android-components/`,
`third_party/`, and the upstream `mobile/android/fenix` source. The build runs
from `mobile/android/fenix` using the root wrapper at `../../../gradlew`. The
disposable tree is not committed or uploaded.

The workflow signs the ABI split APKs after Gradle builds them. This is needed
because this checkout intentionally has no source-level user-keystore signing
configuration; no files outside `.github` are changed.
