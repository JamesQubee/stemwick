#!/bin/bash
# Cuts tool/icon/*.png (drawn by render_icon_test.dart) into every size the stores and browsers want.
# Needs ffmpeg. Run from mobile/.
set -e
cut() { ffmpeg -y -v error -i "tool/icon/$1.png" -vf "scale=$2:$2:flags=lanczos${4:+,$4}" "$3"; }
R=android/app/src/main/res
mkdir -p $R/mipmap-anydpi-v26
for d in mdpi:48:108 hdpi:72:162 xhdpi:96:216 xxhdpi:144:324 xxxhdpi:192:432; do
  IFS=: read -r name legacy adaptive <<< "$d"
  cut icon "$legacy" "$R/mipmap-$name/ic_launcher.png"
  cut flower "$adaptive" "$R/mipmap-$name/ic_flower.png"
  cut ground "$adaptive" "$R/mipmap-$name/ic_ground.png" "format=rgb24"
done
S=ios/Runner/Assets.xcassets/AppIcon.appiconset
for f in $S/*.png; do
  px=$(ffprobe -v error -show_entries stream=width -of csv=p=0 "$f")
  # The App Store refuses icons with transparency.
  cut icon "$px" "$f" "format=rgb24"
done
cut icon 192 web/icons/Icon-192.png
cut icon 512 web/icons/Icon-512.png
cut icon 192 web/icons/Icon-maskable-192.png
cut icon 512 web/icons/Icon-maskable-512.png
cut icon 32 web/favicon.png
cut flower 450 web/splash.png
L=ios/Runner/Assets.xcassets/LaunchImage.imageset
cut flower 168 "$L/LaunchImage.png"
cut flower 336 "$L/LaunchImage@2x.png"
cut flower 504 "$L/LaunchImage@3x.png"
