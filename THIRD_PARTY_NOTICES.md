# Third-party notices

This application links the following open-source packages at build time:

## RorkSign 0.6.6
- Repository: https://github.com/rorkai/rork-sign
- License: Apache License 2.0
- Used for: PKCS#12 identity parsing, provisioning-profile parsing, certificate/profile matching and IPA/Mach-O code signing.
- The package is fetched by Swift Package Manager at the exact version declared in `project.yml`; its source is not vendored in this repository.

## ZIPFoundation 0.9.20
- Repository: https://github.com/weichsel/ZIPFoundation
- License: MIT
- Used for: reading IPA ZIP archives and extracting the embedded app Info.plist for inspection.
- The package is fetched by Swift Package Manager at the exact version declared in `project.yml`; its source is not vendored in this repository.

Each dependency retains its own license and copyright notices in its upstream distribution. Consult the linked repositories for the full license texts.
