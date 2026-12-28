# Sticker Pro — استوديو الملصقات والمخطوطات
Native independent iOS app by iRaMzi © 2026. This branch is separate from Arabic Font Pro (main). Bundle ID: `com.iramzi.stickerpro`; version 1.0.5.

- Create an editable sticker from a phrase, independent words, or independent lines. Select any part on the canvas or in the part strip. Add text, emoji, shapes and artwork; move, resize, rotate, arrange, lock, duplicate, undo and redo.
- Per-layer font (including imported TTF/OTF/TTC and ZIP font packs), color, gradient, badge shape, background padding, border, shadow, opacity, letter and line spacing. Colorful preset styles.
- 30 original editable typographic compositions for Ramadan, Eid, prayers, greetings and everyday expressions. Search, categories and favorites. Built from bundled OFL Noto fonts and system glyphs, not copied illustrations.
- Import PNG/JPEG and other iOS-readable image formats, and first page of PDF. Import from Files or Photos. Recolor a flattened imported artwork by its alpha mask, apply gradient and border/shadow, remove light/white background, position or resize. Imported image art is a raster layer (not editable original text or independently segmented glyphs); the built-in templates are fully editable text/emoji layers.
- Save local editable designs and stickers; trim and maximize transparent stickers; export 512 x 512 PNG/WebP; static WhatsApp pack of 3–30 stickers (installed WhatsApp must accept it); share single PNG; Messages app extension with App Groups entitlement for custom stickers.
- Arabic/English, RTL, native Liquid Glass on iOS 26+ with earlier iOS fallback, no accounts or network needed for editing.

## Build
Xcode 26+ and XcodeGen, macOS. Run `xcodegen generate` and choose ArabicFont scheme (internal module name retained for test compatibility). Run `bash scripts/build-ipa.sh` for `dist/StickerPro-1.0.5-unsigned.ipa`.
The branch workflow publishes a pre-release only after simulator unit tests and device build pass.
Unsigned IPA requires signing; for custom iMessage stickers use App Group `group.com.iramzi.stickerpro` in both signed targets.
WhatsApp transfer, iMessage entitlement, imported external font compatibility and gesture UX still require physical-device testing.

## Licensing
Original source/templates/icon © iRaMzi 2026. Noto fonts SIL OFL 1.1 (see bundled LICENSE.txt). libwebp-Xcode BSD-style. Apple system fonts remain on the device. Import only assets authorized for your use.

## 1.0.1
Adaptive WebP compression for complex transparent artwork, including alpha precision fallback within the fixed 512 × 512 canvas; auto-maximize existing saved stickers, optional white contrast outline, and per-sticker preparation progress. Added regression coverage for dense alpha and maximum content size.

## 1.0.3
New matching sticker-stack icon. Persistent local WhatsApp pack with a stable identifier, name and tray image, ordered sticker membership, management/removal and update handoff. Select a new sticker and resend the existing complete pack. Minimum pack size remains three; ready-made artwork fills the gap only when needed. The WhatsApp app decides whether to replace an existing imported pack or create a new copy; no public API confirms replacement. Earlier versions generated random pack IDs and cannot recover those IDs.

## 1.0.5 — Color Pop
Eight editable colorful templates, double outline and glossy text effects, stitched badges, seven editable vector decoration shapes, and optional native emoji cutout outlines; add surrounding ornaments to any selected layer. Persistent WhatsApp pack feature retained.
