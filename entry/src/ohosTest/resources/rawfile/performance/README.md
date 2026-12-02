# Performance fixture

`animated-640.gif` is a synthetic FFmpeg test pattern: 640×640, three frames,
200 ms per frame, infinite loop. No user image is included. Twenty separate
file paths exercise the first-frame cache across scrolling; only visible
thumbnails play. A 512×512 RGBA first frame is about 1 MiB.

Recreate with FFmpeg (encoding bytes may vary with FFmpeg version):

```sh
ffmpeg -f lavfi -i 'testsrc2=s=640x640:r=5:d=0.6' \
  -filter_complex 'split[x][y];[x]palettegen[p];[y][p]paletteuse' \
  -frames:v 3 -loop 0 animated-640.gif
```
