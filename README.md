# Arabic Font Pro — الخط العربي الاحترافي

Native iOS typography studio by **iRaMzi © 2026**. Arabic and English UI, offline-first, iOS 17+ with original iOS 26 Liquid Glass controls.

## Features
- 8 bundled Noto font faces (OFL 1.1), Arabic-capable Apple system fonts, search, favorites and preview; import TTF/OTF from Files.
- Layered editable designs (text, photo and shapes), background photos/colors/gradients, transparency, native text shaping, Arabic diacritics, gradients, stroke, shadows, alignment and spacing.
- Canvas drag, pinch and rotate; duplicate, hide, lock, reorder, undo/redo; local autosaved JSON projects.
- Editable template collection and custom canvas sizes; export PNG, high quality JPEG, PDF and transparent 512×512 sticker PNG.
- Sticker library, static WhatsApp pack transfer using WebP, Messages extension with built-in stickers and local App Group access to custom stickers.
- No login, analytics or server. System Photos picker does not require access to the whole photo library. ProMotion minimum frame-duration opt-out is configured; actual refresh rate depends on the OS/device.
 
## Version 1.1.0
- Native document picker imports and copies font files before registering, with success/error feedback and immediate selection. Actual Apple system text weights available.
- Editable text badges (capsule, rounded or rectangle), gradients, padding, borders, shadows, board colors and photo backgrounds.
- Four-color editable remembrance sticker template and a starter pack; edit, favorite, share, copy or select saved stickers.
- Automatic transparent content crop, adjustable sticker size, 512×512 preview, proper WhatsApp static WebP payload, and single-sticker PNG sharing. Existing designs remain readable.

## Build
Use macOS with **Xcode 26+** and XcodeGen (`brew install xcodegen`). 
```sh
xcodegen generate
open ArabicFont.xcodeproj
```
Select an iOS simulator to run and test (scheme ArabicFont). To produce an unsigned device IPA:
```sh
bash scripts/build-ipa.sh
```
GitHub Actions is configured to run the simulator tests and publish a pre-release IPA only after passing the build and tests. See the **Actions** and **Releases** pages.

Unsigned IPA files cannot install until signed by a suitable certificate/profile. For iMessage custom sticker sharing, sign both the app and embedded extension with a provisioned App Group (`group.com.iramzi.arabicfont`). Change bundle identifiers and entitlement if using your own team; App Groups may be stripped or unsupported by some sideload tools. Built-in Messages stickers and PNG sharing are alternatives. WhatsApp must be installed and the user confirms adding the pack. Actual third-party interoperability and 120 Hz measurements require real-device testing.

## Fonts and licenses
Bundled Noto Kufi Arabic, Noto Naskh Arabic, Noto Sans Arabic and Noto Nastaliq Urdu (regular and bold) from the Debian Noto font distribution, under SIL OFL 1.1; source and license text in `ArabicFont/Resources/Fonts/LICENSE.txt`. Apple-installed fonts are not redistributed. The app depends on libwebp-Xcode 1.5.0 (BSD-style license). 
Imported fonts are the user's responsibility; distribution is not enabled by the app.

## Development checks
Simulator XCTest coverage includes persisted edits, undo/redo, bundled font registration, export signatures, WebP-size validation, sticker storage and layer hit testing. Manual checks: Arabic and English, light/dark, multi-touch and selection on real iPhone/iPad; import legitimate TTF/OTF; transfer a 3-sticker pack to an installed WhatsApp; verify iMessage on provisioned device; profile real ProMotion devices with Instruments.

All application source and original templates: iRaMzi © 2026. Third-party fonts and libraries retain their licenses.
