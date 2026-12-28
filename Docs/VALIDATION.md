# Validation record

This source snapshot has received the following local checks:

- Every `.swift` source file passes `swiftc -frontend -parse` syntax parsing with Swift 6.2.1.
- `project.yml` parses as YAML and declares the iOS app target.
- The app deployment target is iOS 16.0.
- The signing dependency is pinned to RorkSign 0.6.6 and ZIPFoundation 0.9.20.

Not yet verified in this environment:

- Full Xcode/iOS SDK type-check and link. This Linux environment does not contain Xcode or the iOS SDK.
- GitHub Actions build of this source snapshot.
- Real-device signing and installation using an Apple-issued certificate and a representative IPA.

Do not treat the syntax check as a successful Xcode build. The first macOS GitHub Actions run is a required acceptance gate before distributing this app as a tested build.
