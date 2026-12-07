# Build VoiceDeck online (Apple Silicon M2)

This repository includes a GitHub Actions workflow. It builds VoiceDeck on a cloud macOS runner; Xcode does not need to be installed on your Mac.

1. Create a GitHub repository. Keep it **Private** if you do not want your source code public.
2. Upload the contents of this folder to the repository root (including the hidden `.github` folder).
3. Open the repository's **Actions** tab.
4. Select **Build VoiceDeck DMG** in the left sidebar.
5. Click **Run workflow** and confirm.
6. When the run finishes successfully, open that workflow run and download the `VoiceDeck-macOS-arm64-DMG` artifact.
7. Extract the downloaded artifact ZIP. It contains `VoiceDeck.dmg`.
8. Open the DMG and drag VoiceDeck into Applications.

Notes:
- The build targets Apple Silicon arm64 and requires macOS 14 or later.
- This build uses ad-hoc signing, not an Apple Developer ID certificate or notarization. macOS may show a security warning. For an app you built yourself, you can remove the quarantine flag after copying it to Applications with: `xattr -dr com.apple.quarantine /Applications/VoiceDeck.app` and then open it. Only do this for the build you trust.
- GitHub-hosted macOS runners are cloud machines. Private-repository usage consumes the included Actions allowance and may incur charges after the allowance is exhausted. Public-repository standard runner use is free, but the source code is public. Check your Actions billing before running if you want to avoid charges.
