# MEDS release guide (Android)

The Android app ID is **`com.mirulfiz.meds`**. It is permanent once uploaded to
Google Play, so never change it after that.

## 1. Create the upload keystore (once)

The keystore signs every release. **If you lose the file or its passwords you
can never update the app on Play.** Keep a backup somewhere safe, such as a
password manager, and never commit it (`*.jks` and `key.properties` are gitignored).

On Windows, with Android Studio installed (PowerShell):

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -v -keystore "$env:USERPROFILE\meds-upload-keystore.jks" -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

keytool asks for a password and your name or organisation. Type them yourself.

## 2. Sign local release builds (optional)

Copy the keystore to `android/upload-keystore.jks` and create
`android/key.properties`:

```properties
storeFile=upload-keystore.jks
storePassword=<your keystore password>
keyAlias=upload
keyPassword=<your key password>
```

`flutter build apk --release` then signs with it. Without `key.properties`,
release builds fall back to the debug key (fine for demos, not accepted by Play).

**If the build fails with just `25.0.4`** (#63): Flutter picked Android
Studio's JDK 25, which this Gradle setup can't read. Build with JDK 17
through Gradle instead; the APK lands in the same place
(`build/app/outputs/flutter-apk/app-release.apk`):

```powershell
$env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-17.0.21.10002-hotspot"
cd android; .\gradlew.bat assembleRelease; cd ..
```

## 3. Add the GitHub secrets (once)

Repo → **Settings → Secrets and variables → Actions → New repository secret**:

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | The keystore file, base64-encoded (command below) |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_ALIAS` | `upload` (or the alias you chose) |
| `ANDROID_KEY_PASSWORD` | Key password (the same as the keystore password unless you set a different one) |

Base64 for the first secret (PowerShell; copies it to the clipboard):

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$env:USERPROFILE\meds-upload-keystore.jks")) | Set-Clipboard
```

Without these secrets, CI still builds, but signs with the debug key and shows a warning.

These are repo-level secrets for now. The proposed setup moves them into a
`production` GitHub Environment (see [ENVIRONMENTS.md](ENVIRONMENTS.md), §5 and §8 step 4).

## 4. Cut a release

1. Bump `version:` in `pubspec.yaml` (e.g. `1.0.1+2`). The number after `+`
   must go up for every Play upload.
2. Merge to `main`, then tag and push:

```powershell
git tag v1.0.1
```

```powershell
git push origin v1.0.1
```

The **CI/CD** workflow builds the APK and AAB and creates a GitHub Release
`v1.0.1` with `meds-v1.0.1.apk` attached. Share that Release link with testers
(Android: download it, allow "install unknown apps", then install). The `.aab`
for Google Play is in the run's **meds-android** artifact.

Every push to `main` also builds both files as a run artifact, with no Release.

## 5. Before testers arrive: backend checklist

- [ ] **Claude spend limit:** platform.claude.com → Billing → Limits. Any
      signed-in user can trigger AI calls (see `AI_SETUP.md`).
- [ ] **`supabase_setup_hardening.sql`** has been run in the Supabase SQL
      Editor. Without it, AI requests fail with "rate limit is not set up".
- [ ] **`ANTHROPIC_API_KEY`** is set as an Edge Function secret, and `ai-proxy`
      is deployed.
- [ ] **Supabase Auth email settings:** Authentication → Providers → Email.
      Decide whether testers must confirm their email. The built-in mailer
      sends very few emails per hour, so either turn confirmation off for
      testing or set up custom SMTP (Authentication → SMTP Settings).
- [ ] **Auth URL configuration:** add any web or redirect URLs you use
      (Authentication → URL Configuration).

For the proposed dev/test/staging/production setup (separate backends, flavors, pipeline), see [ENVIRONMENTS.md](ENVIRONMENTS.md).
