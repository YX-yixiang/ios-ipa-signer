# 艺祥签 iOS IPA Signer

Native iOS IPA manager and on-device signing app. Product name: 艺祥签. Bundle identifier: `com.yxdz.sign`.

## Features
- Main tab is 软件源. Import an HTTPS JSON feed and download IPA files directly into the local app library.
- Import IPA from Files and inspect app display name, bundle ID, version, build number, executable, minimum iOS version, platform, device family, package type and file size.
- Open an imported app to see detailed parameters and enter signing or package mode.
- Import P12 and matching mobile provisioning profile; store P12 password in Keychain.
- Local IPA signing integration through RorkSign and export.
- UI follows the iPhone light/dark appearance.

## Software source JSON format
```json
{
  "name": "Example Source",
  "apps": [
    {
      "name": "Example App",
      "bundleIdentifier": "com.example.app",
      "version": "1.2.3",
      "downloadURL": "https://example.com/app.ipa",
      "iconURL": "https://example.com/icon.png",
      "description": "Optional app summary"
    }
  ]
}
```
Aliases `bundleId`, `downloadUrl`, `url`, and `iconUrl` are also accepted. Feed and IPA download links must use HTTPS. Software sources are imported and stored locally.

## UDID
A real UDID cannot be read through public iOS APIs. The IDFV is not a UDID. Real device identification requires a deployed HTTPS Profile Service which sends a configuration profile, receives the device-signed response and validates its CMS signature and one-time challenge. This server-side flow is not yet implemented/deployed; the app must not claim UDID retrieval is available until it is completed and tested on a physical iPhone.

## Build
GitHub Actions builds an unsigned IPA. Product name and bundle identifier are configured in `project.yml`.
