#!/bin/bash
# Packs dist/StarlessDawn.x86_64 into an AppImage and, on Arch, a pacman package. Installs nothing.
set -e
P=$(cd "$(dirname "$0")/../.." && pwd); W=$(mktemp -d /tmp/sdpkg.XXXX); trap 'rm -rf "$W"' EXIT
cat > $W/starless-dawn.desktop <<D
[Desktop Entry]
Type=Application
Name=Starless Dawn
Comment=Co-op roguelike about stranded astronauts
Exec=starless-dawn
Icon=starless-dawn
Terminal=false
Categories=Game;ActionGame;
StartupWMClass=Starless Dawn
D
cp $P/dist/StarlessDawn.x86_64 $P/icon.png $W/; cp $P/tools/linux/OFL.txt $W/; mv $W/StarlessDawn.x86_64 $W/starless-dawn
VER=$(sed -n 's/^config\/version="\(.*\)"/\1/p' $P/project.godot | tr -d '\r')
cat > $W/PKGBUILD <<'D'
pkgname=starless-dawn
replaces=(dom-za-4-planety)
conflicts=(dom-za-4-planety)
pkgver=@VER@
pkgrel=1
pkgdesc="Co-op roguelike about stranded astronauts"
arch=(x86_64)
license=(custom)
depends=(glibc libx11 libxcursor libxinerama libxrandr libxi libxext libxrender libglvnd libxkbcommon fontconfig hicolor-icon-theme)
optdepends=('libpulse: sound via PulseAudio or PipeWire' 'alsa-lib: sound via ALSA' 'wayland: Wayland support')
options=(!strip !debug)
package() {
  install -Dm755 "$startdir/starless-dawn" "$pkgdir/usr/bin/starless-dawn"
  install -Dm644 "$startdir/starless-dawn.desktop" "$pkgdir/usr/share/applications/starless-dawn.desktop"
  install -Dm644 "$startdir/icon.png" "$pkgdir/usr/share/icons/hicolor/256x256/apps/starless-dawn.png"
  install -Dm644 "$startdir/OFL.txt" "$pkgdir/usr/share/licenses/$pkgname/CascadiaMono-OFL.txt"
}
D
sed -i "s/@VER@/$VER/" $W/PKGBUILD
A=$W/AppDir; mkdir -p $A/usr/bin
install -m755 $W/starless-dawn $A/usr/bin/starless-dawn; cp $W/starless-dawn.desktop $A/; cp $W/icon.png $A/starless-dawn.png; ln -s starless-dawn.png $A/.DirIcon; cp $W/OFL.txt $A/
printf '#!/bin/sh\nexec "$(dirname "$(readlink -f "$0")")/usr/bin/starless-dawn" "$@"\n' > $A/AppRun; chmod 755 $A/AppRun
SQ=$P/tools/appimage/sq/usr/bin/mksquashfs; [ -x $SQ ] || SQ=mksquashfs
RT=$P/tools/appimage/runtime-x86_64
if [ -f $RT ]; then
$SQ $A $W/fs -root-owned -noappend -comp zstd -Xcompression-level 15 -quiet -no-progress
cat $RT $W/fs > $P/dist/StarlessDawn.AppImage; chmod 755 $P/dist/StarlessDawn.AppImage; echo "Linux: dist/StarlessDawn.AppImage"
else echo "AppImage: skipped, put runtime-x86_64 from github.com/AppImage/type2-runtime into tools/appimage/"; fi
command -v makepkg >/dev/null || exit 0
cd $W; AS=; [ $(id -u) = 0 ] && { chown -R nobody $W; AS="runuser -u nobody --"; }
$AS env HOME=$W PACKAGER="Starless Dawn" PKGDEST=$W PKGEXT=.pkg.tar.zst BUILDDIR=$W/b makepkg -f --nodeps --noconfirm 2>&1 | tail -4
# makepkg lists every program of the build machine in .BUILDINFO: keep it out of the package
for f in $W/*.pkg.tar.zst; do [ -f "$f" ] || { echo "pacman package: FAILED"; exit 1; }; bsdtar --zstd --exclude .BUILDINFO -cf $P/dist/$(basename $f) @$f; echo "Linux: dist/$(basename $f)"; done
