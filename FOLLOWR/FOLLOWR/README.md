# FOLLOWR
Lists TikTok accounts you follow that don't follow you back, from your own data export. iOS 17+, SwiftUI.

## Layout
`Import/` (ZIP reading, parsing), `Storage/` (comparison model, local JSON file), `App/` (entry, view model), `Views/`, `FOLLOWRTests/`.
Needs Xcode 16+ (GitHub provides it). On a Mac, open `FOLLOWR.xcodeproj`. On Windows you don't need to.

## Build on GitHub
1. Create a repository (default branch `main`). With GitHub Desktop, copy **everything inside** this folder, including `.github`, into it, commit and push.
2. Open the **Actions** tab → **iOS build** → **Run workflow** (pushes to `main` also run it).
3. When it is green, download the **FOLLOWR-ipa** artifact from the run page and unzip it. If it fails, download **build-logs**.

## Settings (Settings → Secrets and variables → Actions)
Without secrets you get an **unsigned** IPA: sign it with your own tool before installing.
For signing in CI add secrets `P12_BASE64`, `P12_PASSWORD`, `PROFILE_BASE64` and variables `TEAM_ID`, `PROFILE_NAME`, `BUNDLE_ID`.
Optional variables: `XCODE_VERSION`, `SCHEME`, `CONFIGURATION`, `EXPORT_METHOD` (e.g. `debugging`, `release-testing`), `SIGN_IDENTITY` (`Apple Development` for development profiles).

## Importing
Request your data in TikTok (JSON preferred), save the ZIP to Files, tap Import. FOLLOWR reads follower/following sections (`FansList`, `Following`, `UserName`) or `Follower.txt`/`Following.txt`. TikTok documents the categories but not an exact file layout, so check the totals against your profile. Re-importing replaces old data.

## Reset and privacy
Settings → Reset App Data → confirm. It deletes all imported data. Nothing is uploaded; the data file stays in the app's sandbox (and may be included in your iPhone backup). Only "Open Profile" leaves the app. There is no automatic unfollowing.
