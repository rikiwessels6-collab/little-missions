# Getting Little Missions onto TestFlight (no Mac needed)

The Swift Playgrounds version runs on one iPad. The TestFlight version is the same app with **family sharing** switched on: parents' phones link to the child's iPad with a QR code, can change jobs, and get an alert when a job is ticked off. That needs iCloud and push permissions, which only a TestFlight build can have.

GitHub's Mac servers build, sign and upload the app. You do the one-off setup below in Safari, then press one button each time you want a new build.

## One-off setup

### 1. Create the iCloud container
- developer.apple.com → Certificates, Identifiers & Profiles → **Identifiers**.
- Change the filter at the top right to **iCloud Containers**, then tap **+**.
- Description: `Little Missions`. Identifier: `iCloud.com.boundaryline.littlemissions`.

### 2. Register the app ID
- Identifiers → **+** → App IDs → App.
- Description `Little Missions`, Bundle ID (Explicit) `com.boundaryline.littlemissions`.
- Under Capabilities, tick **iCloud** (choose "Include CloudKit support") and **Push Notifications**. Save.
- Open the new app ID again, tap **Configure** next to iCloud, tick `iCloud.com.boundaryline.littlemissions`, and save.

### 3. Create the app record
- appstoreconnect.apple.com → **Apps → + → New App**. Platform iOS, name *Little Missions*, pick the bundle ID above, any SKU (for example `littlemissions`).

### 4. Set up the iCloud data
TestFlight builds use iCloud's live ("Production") data, which needs its record types set up once.
- Go to icloud.developer.apple.com → **CloudKit Console** → pick `iCloud.com.boundaryline.littlemissions`.
- Make sure **Development** is selected. Open **Schema → Record Types** and add:
  - `Board` with fields `json` (Bytes) and `updated` (Date/Time)
  - `Tick` with fields `title` (String) and `date` (Date/Time)
- Then choose **Deploy Schema Changes…** and deploy to Production.

### 5. App Store Connect API key and GitHub secrets
If you already made these for Swotty, you can reuse the same key.
- App Store Connect → **Users and Access → Integrations → App Store Connect API → +**. Access **Admin**. Download the `.p8` file and note the **Key ID** and **Issuer ID**.
- In this repository on GitHub: **Settings → Secrets and variables → Actions → New repository secret**:

| Secret | Value |
| --- | --- |
| `APPLE_TEAM_ID` | 10-character Team ID (developer.apple.com → Membership details) |
| `ASC_KEY_ID` | Key ID |
| `ASC_ISSUER_ID` | Issuer ID |
| `ASC_KEY_P8` | The full text of the `.p8` file, including the BEGIN and END lines |

Don't paste the key into any website or chat other than the GitHub secret box.

### 6. Widget (one-off, before the first build with the widget)

The "Next job" widget needs a shared folder (an App Group) so it can read today's jobs from the app. Apple only lets you set this up on the website, once:

1. On developer.apple.com, open **Certificates, Identifiers & Profiles**, then **Identifiers**.
2. Tap **+**, choose **App Groups**, and register `group.com.boundaryline.littlemissions` (description: Little Missions).
3. Tap **+** again, choose **App IDs**, then **App**. Description: Little Missions Widget. Bundle ID (explicit): `com.boundaryline.littlemissions.widget`. Tick **App Groups**, then Continue and Register.
4. Open the new widget app ID, tap **Configure** next to App Groups, tick `group.com.boundaryline.littlemissions` and save.
5. Open the main app ID `com.boundaryline.littlemissions`, tick **App Groups**, tap **Configure**, tick the same group and save. Leave iCloud and Push as they are.

If a build stops with a message about the widget's app ID or the App Group, one of these steps is missing.

## Each build
The "Run workflow" button only appears once this workflow is on the main branch (after the pull request is merged).

1. GitHub → **Actions → Upload to TestFlight → Run workflow**.
2. Wait about 15 minutes. The build appears in App Store Connect → Little Missions → **TestFlight** after Apple's processing.
3. Add yourself and Emily under **Internal Testing**, then install from the TestFlight app on the iPad and on your phones.

## Linking phones
1. On the child's iPad: hold the lock for 3 seconds → **Family sharing → Share this board with parents' phones**. A QR code appears.
2. On a parent's iPhone (with Little Missions installed from TestFlight): scan the QR code with the Camera app and tap the link. The phone joins and opens the parent view.
3. Allow alerts when asked, to hear when a job is ticked off.

Each device needs to be signed in to iCloud. Photos added to tiles stay on the device they were added on.

## How signing works
Apple's automatic signing can't set up an iCloud app with an API key. So each run makes a temporary distribution certificate and App Store profile with the API key, signs and uploads, then deletes both. That's why the key needs Admin access. Builds already on TestFlight are not affected when the certificate is deleted.

## If it fails
Open the failed run in Actions and read the step that went red. Common causes: a missing secret, the app ID without iCloud or Push Notifications ticked, the iCloud container not linked to the app ID, or the API key not having Admin access.
