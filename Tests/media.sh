#!/bin/bash
set -euo pipefail
scratch=$(mktemp -d)
root=$PWD
sed -n '/^void YMFFmpegMuxTracks(/,/^}/p' Files/YMFFmpeg.x > "$scratch/mux.inc"
clang -fobjc-arc -framework Foundation -I "$scratch" Tests/Mux.m -o "$scratch/mux"
sed -n '/^NSArray.*YMAudioTracksForCodec(/,/^}/p; /^NSArray.*YMAudioTracksInFormats(/,/^}/p' Files/YMFormats.x > "$scratch/tracks.inc"
sed -n '/^static YMFormat \*YMPickAudio(/,/^}/p' Files/DownloadQueue.x > "$scratch/pick.inc"
clang -fobjc-arc -framework Foundation -I "$scratch" Tests/Music.m -o "$scratch/music"
"$scratch/music"
cd "$scratch"
ffmpeg -v error -f lavfi -i color=blue:s=160x90:d=1 -c:v mpeg4 video.mp4
ffmpeg -v error -f lavfi -i anullsrc=r=44100:cl=stereo -t 1 -c:a aac audio.m4a
ffmpeg -v error -f lavfi -i color=red:s=320x180 -frames:v 1 cover.jpg
./mux
for f in result.*; do
  ffprobe -v error -show_streams -of json "$f" > streams.json
  python3 - "$f" <<'PY'
import sys, json
streams = json.load(open("streams.json"))["streams"]
assert any(s["codec_name"] == "aac" for s in streams), streams
assert sum(s["codec_name"] == "mpeg4" for s in streams) == sys.argv[1].endswith(("mp4", "mkv")), streams
assert any(s.get("codec_name") == "mjpeg" and s["disposition"]["attached_pic"] for s in streams), streams
print(sys.argv[1], "media streams and artwork verified")
PY
done
clang -fobjc-arc -framework Foundation -framework AVFoundation "$root/Tests/Artwork.m" -o artwork
./artwork
