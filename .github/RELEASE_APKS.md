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

Run **Fetch Firefox source required for Fenix builds** first. It synchronizes
the complete Firefox source tree into this repository and commits the
result. The APK workflow then checks out this repository only; it does not
clone or use a remote source repository.

The APK workflow is manual or tag-triggered (`v*`). It uses Java 25 and the
Android SDK/build tools already present on `ubuntu-latest`. It installs the
missing Android emulator package through the runner's existing `sdkmanager`,
because this Firefox revision requires the emulator directory during
configuration even for an APK-only build. It also downloads the source-pinned
Bundletool JAR to the runner's temporary directory and builds the in-tree
`embedded-uniffi-bindgen` and `nimbus-fml` host tools from the locked Cargo
workspace. Change this top-level value only when the source baseline requires
it:

```yaml
JAVA_VERSION: '25'
```

This Firefox revision expects its Android command-line tool at
`cmdline-tools/24.0/bin/android`. The workflow creates that runner-local
compatibility link to the already-installed `sdkmanager` when the hosted SDK
uses a different versioned directory.

The fetch workflow stores the complete upstream Firefox source tree. This is
intentional: Fenix's Gradle configuration invokes the root `mach` program to
read Mozilla build configuration, and Mach requires the Firefox `build/`,
`python/`, `testing/`, and `third_party/` modules in addition to
`mobile/android/gradle/`, `mobile/android/android-components/`, and
`mobile/android/fenix/`. The build runs from `mobile/android/fenix` using the
root `mach` command. Before the Firefox build runs, the APK workflow creates a
temporary Android mozconfig and runs `./mach configure`, which generates the
required `config.status.json` object-directory configuration.

Each workflow run targets one ABI, configured by `RELEASE_ABI` near the top of
`release-apks.yml`. It defaults to `arm64-v8a`; change it to `armeabi-v7a` or
`x86_64` to build that ABI instead. The job builds its native GeckoView artifact
from the checked-out Firefox tree, publishes it into the local object-directory
Maven repository, and assembles the matching Fenix ABI split. This avoids
resolving an unpublished timestamped GeckoView artifact from Mozilla's Maven
repository.

The workflow also exposes the NDK compiler-rt builtins archive as a temporary
`libgcc.a`. This is a compatibility shim for this Firefox revision's configure
checks, which still pass `-lgcc` although NDK r30 no longer provides that legacy
filename.

The job installs the matching Rust standard-library target required by the
Firefox native build and installs the host `cbindgen` tool required by Firefox
configure.

The temporary mozconfig disables optional WASM-sandboxed libraries because the
workflow does not install a separate WASI SDK; this is accepted by the Firefox
configure system for Android builds.

The fetch workflow also vendors Firefox's pinned Breakpad Linux Syscall Support
dependency. The release workflow checks for it and downloads the same pinned
revision when an older checkout does not contain it.

It also restores the pinned `aa-stroke` workflow file when it is absent. Cargo's
vendored checksum manifest requires that file even though the source snapshot
does not always include hidden workflow files.

It restores any other missing checksum-listed files from each crate's exact
versioned crates.io package and verifies every restored file against Cargo's
recorded SHA-256.

The workflow signs the ABI split APK after Gradle builds it. This is needed
because this checkout intentionally has no source-level user-keystore signing
configuration; no files outside `.github` are changed.
