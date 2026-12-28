# iOS IPA Signer 0.2.0

A native iOS 16+ IPA import, inspection, certificate management and on-device re-signing app.

## Current implementation

- Import IPA files into the app's private library and keep the original untouched.
- Read app name, bundle identifier, version, build number and archive size.
- Import a `.p12` plus matching `.mobileprovision` pair.
- Validate the P12 password, private-key/certificate match, profile authorization and profile expiry.
- Store P12 passwords in the iOS Keychain (`ThisDeviceOnly`).
- Re-sign an IPA locally with the RorkSign Swift signing library.
- Export the signed IPA through the iOS share sheet.
- GitHub Actions builds an unsigned IPA on a macOS runner.

## Build on GitHub Actions

1. Upload the complete source tree to your GitHub repository.
2. Open **Actions** and enable workflows if GitHub asks.
3. Run **Build iOS IPA** (or push a commit to `main`).
4. Download the `IPA-Signer-unsigned` artifact from the completed run.
5. Sign/install that app with your existing signing method. The app itself can then re-sign imported IPA files locally.

## Build locally on macOS

Requires Xcode 16+, XcodeGen and Swift 6.0+.

```bash
brew install xcodegen
xcodegen generate
xcodebuild -resolvePackageDependencies -project IPASigner.xcodeproj -scheme IPASigner
xcodebuild -project IPASigner.xcodeproj -scheme IPASigner -sdk iphoneos -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

## Signing engine

The app uses [rorkai/rork-sign](https://github.com/rorkai/rork-sign) 0.6.6 through its Swift API. It is an Apache-2.0 licensed, ZSign-compatible implementation. The library provides IPA/Mach-O signing, PKCS#12 identity import, provisioning-profile parsing, profile/certificate matching, resource sealing and signing reports. The package's own unit tests should be run when updating the pinned dependency.

The app does not claim to bypass Apple's certificate, profile, device-registration or installation rules. Signing and installation are separate operations. This version exports the signed IPA; OTA and paired-device installation are not implemented.

## References and licenses

- [Feather](https://github.com/claration/feather) — feature and architecture reference (GPL-3.0; no source copied into this project).
- [ABox](https://github.com/SWING1993/ABox_iOS) — feature checklist reference; public repository currently does not contain its app source.
- [SwiftIPA](https://github.com/xsxs18-dev/SwiftIPA) — on-device signer workflow reference (MIT; no source copied into this project).
- [RorkSign](https://github.com/rorkai/rork-sign) — signing engine dependency (Apache-2.0).
- [ZIPFoundation](https://github.com/weichsel/ZIPFoundation) — ZIP inspection dependency (MIT).

See `THIRD_PARTY_NOTICES.md` for dependency notices.
