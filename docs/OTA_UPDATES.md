# Over-the-air updates (Shorebird)

Steeped ships Dart changes to phones without a store review through
[Shorebird](https://shorebird.dev) code push. Store builds are made with
`shorebird release` (they carry Shorebird's engine and are registered with
Shorebird). A later `shorebird patch` replaces the app's compiled Dart code on
phones running that release.

## What can go over the air

- **Patch:** anything under `lib/`: screens, logic, fixes, strings.
- **Store release:** native changes (a new plugin or one that changes its native
  side, a permission, an Info.plist or AndroidManifest entry, entitlements),
  new or changed assets (`assets/`), a Flutter version change, and anything
  that changes `pubspec.yaml`'s `version:`. Shorebird checks this: `shorebird patch`
  stops when it finds native or asset differences.

A patch only reaches phones running the release it targets. Phones on an older
store build keep what they have until they update from the store.

### New icons in a patch

Release builds keep only the Material icon glyphs their code uses, and a patch
cannot change that font, so an icon that is new in a patch draws as an empty
box. `shorebird patch` reports this as an asset change in
`fonts/MaterialIcons-Regular.otf`. Two guards:

- `test/core/release_icon_font_test.dart` fails when `lib/` uses an `Icons.x`
  that the targeted release's font lacks. Its list is that release's glyphs.
- For a new icon, run `python3 tool/gen_patch_icons.py <names>` (needs
  `pip install fonttools`) and use `PatchIcon(PatchIcons.x)`, which draws the
  same outline as code (lib/core/patch_icons.dart).

After a store release, refresh the test's list: download the release run's
`steeped-release-aab` artifact, take
`base/assets/flutter_assets/fonts/MaterialIcons-Regular.otf` out of the .aab
(it is a zip), and list the icon names whose code points are in its cmap
(fontTools `getBestCmap()`, codes from Flutter's `material/icons.dart`).

### Features with a native half

Dart code that calls native code a release does not have (a method channel
with no Kotlin/Swift handler, a missing permission) fails at runtime, and
Shorebird cannot catch that because the native side did not change. Such
features sit behind a flag in `lib/core/native_features.dart`, off until the
store release that adds their native code. Precise sync and streak reminders were
off for 1.0.1 patches and are on from 1.1.0. Turn a flag on in the same change
that adds its native code, never in a patch.

## Shipping

**Store release** (unchanged habit): push to `main`. `.github/workflows/release.yml`
runs the tests, makes a Shorebird release for Android and iOS with build
number `1000 + run number`, uploads to Play (closed testing - Alpha, published to testers at once; set the
repository variable `PLAY_RELEASE_STATUS` to `draft` to hold it instead) and App Store
Connect, and submits the iOS build for review. Its version in Shorebird is
`<pubspec version>+<build number>`, for example `1.0.1+1012`; the run's summary
page shows it. Bump `version:` in `pubspec.yaml` for each new App Store
version: one that is already live can't be submitted again.

**TestFlight beta:** push to `preview`. The same workflow builds iOS only,
uploads it, and hands it to the TestFlight groups "Steeped Alpha Testers" and
"Public Beta" (external testers wait for Apple's Beta App Review, usually
quick for a version that has passed it before). These builds are Shorebird
releases too, so beta testers can be patched like everyone else.

**Patch:** after the change is merged to `main`, open GitHub, Actions, **Shorebird
patch**, Run workflow:

- `release_version`: the release to patch, such as `1.0.1+1012` (from the
  Release run's summary, or `shorebird releases list`). There is no `latest`
  here on purpose: the newest release may be a `preview` beta build rather
  than the App Store one. To reach everyone, patch every release that is
  still widely installed; each needs its own run.
- `platforms`: both, or one.
- `xcode`: the Xcode the release was built with (the Release run summary
  says). `27.2` for releases from now on; `26.6` for `1.0.1+1001`, the one
  release built before the switch to Xcode 27.
- `track`: `staging` first if you want to try it on your own phone (see
  below), else `stable`.

From this machine instead (needs `shorebird login`):

```bash
shorebird patch android --release-version=1.0.1+1012 --track=stable
```

```bash
shorebird patch ios --release-version=1.0.1+1012 --track=stable --no-codesign
```

**When phones get it:** on launch the app checks for a patch and downloads it in
the background. The next launch runs it. So allow two launches; a phone that
keeps the app running for days gets it later.

**Check it landed:** Settings, last line **App updates** shows `Patch N`.
`Store build, no patch installed` means it's running the code it shipped with;
`patch N applies on next launch` means it's downloaded. `Built without
Shorebird` means a `flutter run`/`flutter build` build, which never updates.
`shorebird metrics` (or the Shorebird console) shows installs.

**Roll back:** `shorebird patches rollback` (or the console) withdraws a patch;
phones drop it on their next launch and go back to the previous patch or the
store build. To fix forward, patch again.

**Try a patch first:** publish to `staging`, then
`shorebird preview --track=staging` installs that release plus the staging
patch on a connected device. Promote it with `shorebird patches promote` once it
looks right.

## Notes

- `flutter run` and `flutter build` builds contain no Shorebird engine and
  never update: fine for development, never upload one to a store.
- Patched code runs at full speed on Android. On iOS, changed functions run in
  an interpreter, so a heavy change to a hot path (audio, large lists) can be
  slower until the next store release.
- Pricing: the free plan covers 5,000 patch installs a month
  (`shorebird usage` shows where you are).
- The Flutter version is pinned in `release.yml` (`FLUTTER_VERSION`); patches
  are always built with their release's own Flutter version.
- **Never put an iOS patch for 1.0.1+1001 on stable.** That release was built
  with Flutter 3.44.8, and Shorebird's Flutter version notes say iOS releases
  built with 3.44.0-3.44.8 can crash once a patch installs. Android 1.0.1 is
  unaffected. Releases from 1.1.0 use Flutter 3.50.2. Check Shorebird's
  version notes (docs.shorebird.dev, Flutter versions) before changing it.
- iOS builds run on GitHub's `xcode-27` runner with Xcode 27.2
  (`XCODE_VERSION` in `release.yml`). Apple requires the iOS 27 SDK for
  uploads from April 2027 (ITMS-90725). When moving to a newer Xcode, add it
  to `patch.yml`'s `xcode` choices and keep the old one while its releases
  still need patches.

## One-time setup

1. Create a Shorebird account at <https://console.shorebird.dev>, then on this
   machine: `shorebird login`.
2. In the repo: `shorebird init`. It writes `shorebird.yaml` (the app id,
   commit it; it is not a secret) and adds it to `pubspec.yaml`'s assets.
   Keep `auto_update: true` (the default).
3. CI signs in as the Shorebird service account `steeped-ci` (organization
   CodeNeedsCoffee, created 2026-12-11). Make it an API key in the console
   (Settings, Service accounts, steeped-ci) and store the key as the
   repository secret `SHOREBIRD_TOKEN` (GitHub, Settings, Secrets and
   variables, Actions). Signing in with GitHub's OIDC token instead, with no
   stored key (`shorebird service-accounts trust add`), needs a paid
   Shorebird plan.
4. An App Store Connect API **team key** with the **Admin** role (it also signs
   the build with Apple's cloud-managed certificates). Users and Access,
   Integrations, App Store Connect API; the Account Holder first has to
   request API access there. Store it as the repository secrets `ASC_KEY_ID`,
   `ASC_ISSUER_ID` and `ASC_PRIVATE_KEY` (the whole `.p8` file; Apple lets you
   download it once).
5. **Deactivate both Xcode Cloud workflows** ("Default" for `main`, "Preview"
   for `preview`) in App Store Connect (Steeped, Xcode Cloud, Manage
   Workflows, `...`, Deactivate) once `release.yml` has delivered a build for
   each branch. Until then they are the fallback. Left on, they upload a
   second build per push without Shorebird's engine, and their low build
   numbers (around 26) would be refused for a version that already has a
   1000+ build. `ios/ci_scripts/` stays only for reference.
