# Contributing to Local PDF

Thanks for helping make private PDF compression easier to use.

## Development setup

Local PDF requires macOS 14 or later and a Swift 6.2 toolchain. The mobile
project additionally requires XcodeGen 2.45.4 and Xcode 26.6 or a compatible
newer release.

```bash
swift test
./script/build_and_run.sh --verify

brew install xcodegen
./script/mobile_build.sh
```

`Mobile/project.yml` is the source of truth for the generated Xcode project.
When it changes, run `./script/generate_mobile_project.sh` and include the
updated `Mobile/LocalPDFMobile.xcodeproj` in the same pull request.

For installation on a physical iPhone, use your own development team. If the
default bundle identifier is unavailable to that team, generate a local project
without changing the source spec:

```bash
LOCAL_PDF_IOS_BUNDLE_ID=com.example.localpdf \
  ./script/generate_mobile_project.sh
```

## Pull requests

- Keep compression local. Do not add uploads, analytics, tracking, or a network
  dependency without an explicit public design discussion.
- Preserve the original PDF and the exclusive, non-overwriting output contract.
- Add focused tests for core behavior and verify both macOS and unsigned iOS
  Simulator builds when your change touches shared code.
- Never commit real personal documents, provisioning profiles, certificates,
  device identifiers, or Xcode user data. Generate synthetic PDF fixtures.
- Explain user-visible privacy or document-fidelity tradeoffs in the pull
  request and UI copy.

By contributing, you agree that your contribution is licensed under the MIT
License.
