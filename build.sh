#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bundle="${DOT_BUILD_BUNDLE:-Дот.app}"
app="$bundle/Contents"
mkdir -p .build/Dot.iconset "$app"/{MacOS,Resources}
python3 Assets/draw.py
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    suffix=""
    if [[ $scale == 2 ]]; then suffix="@2x"; fi
    sips -z "$((size*scale))" "$((size*scale))" .build/art/icon.png --out ".build/Dot.iconset/icon_${size}x${size}${suffix}.png" >/dev/null
  done
done
python3 Assets/icon.py
cp .build/Dot.icns "$app/Resources/"
cp .build/art/mark.png "$app/Resources/"
cp Info.plist "$app/"
arches=(x86_64 arm64)
if [[ "${1:-}" == "--native" ]]; then arches=("$(uname -m)"); fi
for arch in "${arches[@]}"; do
  flags=(-target "$arch-apple-macos14.0" -module-cache-path .build/modules -whole-module-optimization)
  if [[ ! -x "$app/Resources/dotctl" || "${REBUILD_CLI:-0}" == "1" ]]; then
    swiftc "${flags[@]}" Sources/{Store,CLI}.swift -o ".build/dotctl-$arch"
  fi
  swiftc "${flags[@]}" Sources/{Store,App,Lists,Editor,Workshop,Orbit,Desk}.swift -o ".build/Dot-$arch"
done
if [[ "${#arches[@]}" == 1 ]]; then
  cp ".build/Dot-${arches[0]}" "$app/MacOS/Dot"
  if [[ ! -x "$app/Resources/dotctl" || "${REBUILD_CLI:-0}" == "1" ]]; then cp ".build/dotctl-${arches[0]}" "$app/Resources/dotctl"; fi
else
  lipo -create .build/Dot-{x86_64,arm64} -output "$app/MacOS/Dot"
  if [[ ! -x "$app/Resources/dotctl" || "${REBUILD_CLI:-0}" == "1" ]]; then lipo -create .build/dotctl-{x86_64,arm64} -output "$app/Resources/dotctl"; fi
fi
codesign --verify "$app/Resources/dotctl" 2>/dev/null || codesign --force --sign - "$app/Resources/dotctl"
codesign --force --sign - "$bundle"
codesign --verify --deep --strict "$bundle"
