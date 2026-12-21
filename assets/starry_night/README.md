# 星空 · The Starry Night

Vincent van Gogh, 1889, public domain. [Google Art Project reproduction via Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Van_Gogh_-_Starry_Night_-_Google_Art_Project.jpg).

`painting.jpg` is a resized source. `wind.png` (velocity and mask), `light.png` (core, halo and phase) and `sweep.png` (highlight direction) are registered data textures for `shaders/starry_night.frag`; do not color-grade or lossily recompress them. `header.webp` extends the sky above the painting. The renderer crops the layers together; preserve the texture coordinates. No runtime downloads.
