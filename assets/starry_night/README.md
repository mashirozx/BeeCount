# 星夜 · The Starry Night

Vincent van Gogh, 1889, public domain. [Google Art Project reproduction via Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Van_Gogh_-_Starry_Night_-_Google_Art_Project.jpg).

The V8 plates come from `.docs/design/starry-motion-v8/site/`. The complete 960 × 1076 coordinate space has 316 units of extra sky above the 960 × 760 painting.

- `background.webp`: the new repaired V8 color plate, 1920 × 2152; WebP quality 90 with sharp YUV conversion. The old tree is not baked into this plate.
- `tree.webp`: lossless WebP of `tree.png`'s `(220, 700)–(900, 2152)` pixel window, retaining every nontransparent pixel and padding the upper and side edges. The shader maps the cropped storage back to the identical logical coordinates, then warps only that foreground layer. Alpha is premultiplied by Flutter when decoded.
- `wind.png` (velocity and its mask), `light.png` (core, halo, and phase), `sweep.png` (highlight direction), and `moon-mask.png` (crescent classification and painted halo) match the V8 PNGs byte-for-byte. All four cover the full atlas at 480 × 538. Do not color-grade or lossily recompress these control plates.
- `still.webp`: V8 background and unmoved tree alpha-composited, then downsampled with Lanczos to 1440 × 1614 (same aspect and UVs) and encoded as WebP quality 92. This is both the shader fallback and the thumbnail source. The compact geometry omits only the added sky; there are no inset or zoom corrections.
- `header.webp` remains the separate static tab-bar decoration. No runtime downloads.
