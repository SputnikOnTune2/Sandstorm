# Android Builds (GitHub Actions)

The workflow `.github/workflows/android.yml` builds an APK with Godot 4.4.1 on GitHub's servers.

| When | What you get |
|---|---|
| Pull request | APK attached to the workflow run: *Actions* tab → the run → *Artifacts* (zip with the APK), kept for 3 days |
| Push to `main` (e.g. merging a PR) | Also the **snapshot** prerelease on the *Releases* page (tag `snapshot`, title shows the version `0.2.<build number>`; the Android version code is 1000 + build number). Every build **overwrites** it: the tag moves to the new commit and `sandstorm-snapshot.apk` is replaced, so the download link never changes: `https://github.com/<owner>/<repo>/releases/download/snapshot/sandstorm-snapshot.apk`. Any other prereleases are deleted |
| Manually | *Actions* tab → *Android build* → *Run workflow* (same as a push to `main`) |

Storage: only the snapshot prerelease is kept, and run artifacts expire after 3 days (`RETENTION_DAYS` in the workflow). Full (non-pre) releases are never deleted, so to keep a build for good, edit its release and untick *Set as a pre-release*.

Only 64-bit ARM phones are built for (`arm64-v8a`): practically every Android phone from the last ~7 years.

## Installing on a phone
1. Open the release (or download the artifact zip and unzip it) on the phone.
2. Tap the APK. Android asks to allow installs from this source (browser or Files app): allow it.
3. Without your own signing key (see below), every build has a different key, so **uninstall the previous build first**.

## Your own signing key (recommended)
> **Step-by-step checklist:** [`signing-key-setup.md`](signing-key-setup.md). It's also the fix for "package conflicts with an existing package" when installing an update.

With a fixed key, new builds install as updates over the old one, and the same key can later be used for the Play Store. Create it once on your Mac:

```
keytool -genkeypair -v -keystore sandstorm.keystore -alias sandstorm \
  -keyalg RSA -keysize 2048 -validity 10000
```

`keytool` comes with Java. If it's missing, `brew install openjdk`.
It asks for a password; remember it. **Keep `sandstorm.keystore` and the password safe and out of the repo.** If you lose them, you can't update the app on the Play Store later.

Then add three repository secrets on GitHub (*Settings → Secrets and variables → Actions → New repository secret*):

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | Output of `base64 -i sandstorm.keystore` (on the Mac) |
| `ANDROID_KEYSTORE_PASSWORD` | The password you chose |
| `ANDROID_KEY_ALIAS` | `sandstorm` |

The next build is signed with it automatically.

How it works: Godot exports the APK unsigned, then the workflow aligns it and signs it with `apksigner`. The password goes in through an environment variable, so any characters are fine (an earlier version passed it through a shell command line and failed on characters like `` ` `` or `$`).

## Package and version
- Package name: `org.sandstorm.game` (in `export_presets.cfg`). Changing it later makes Android treat it as a different app.
- Version name `0.1.<build number>`; the version code is the build number, so every build counts up.
