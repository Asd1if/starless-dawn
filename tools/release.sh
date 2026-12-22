#!/bin/bash
# Prepares a signed release in dist/release: game files and version.json for the auto-updater.
# Raise config/version in project.godot and run build.sh first.
#   bash tools/release.sh            prepare only
#   bash tools/release.sh publish    prepare and publish on GitHub
set -eo pipefail
cd "$(dirname "$0")/.."; CFG=scripts/update_cfg.gd; KEY=tools/update-key/private.pem; OUT=dist/release
REPO=$(sed -n 's/^const REPO := "\([^"]*\)".*/\1/p' $CFG); VER=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
[ -n "$REPO" ] || { echo "Set REPO in $CFG: owner/repository"; exit 1; }
if [ ! -f $KEY ]; then
  if ! grep -q '^const KEY := ""' $CFG; then echo "Private key $KEY is missing, but the game expects its signature. Restore it from a backup."; exit 1; fi
  mkdir -p tools/update-key; openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out $KEY 2>/dev/null
  PUB=$(openssl pkey -in $KEY -pubout | tr -d '\r' | sed ':a;N;$!ba;s/\n/\\n/g')
  PUB="$PUB" node -e 'const fs=require("fs"),f=process.argv[1];fs.writeFileSync(f,fs.readFileSync(f,"utf8").replace("const KEY := \"\"",()=>"const KEY := \""+process.env.PUB+"\\n\""))' $CFG
  echo "Signing key created. Back up $KEY somewhere safe and rebuild the game: ./build.sh"; exit 0
fi
rm -rf $OUT; mkdir -p $OUT
for f in StarlessDawn.exe StarlessDawn.AppImage StarlessDawn.apk; do
  [ -f dist/$f ] || { echo "no dist/$f, skipping"; continue; }
  [ dist/$f -nt project.godot ] && [ dist/$f -nt $CFG ] || { echo "dist/$f is older than the project, rebuild"; exit 1; }
  cp dist/$f $OUT/
done
cp dist/starless-dawn-$VER-1-x86_64.pkg.tar.zst $OUT/ 2>/dev/null || echo "no pacman package, skipping"
VER=$VER node -e '
const fs=require("fs"),c=require("crypto"),d=process.argv[1],files={};
for(const[k,n]of[["windows","StarlessDawn.exe"],["linux","StarlessDawn.AppImage"],["android","StarlessDawn.apk"]])if(fs.existsSync(d+"/"+n)){const b=fs.readFileSync(d+"/"+n);files[k]={name:n,size:b.length,sha256:c.createHash("sha256").update(b).digest("hex")}}
const data=JSON.stringify({version:process.env.VER,files});
fs.writeFileSync(d+"/version.json",JSON.stringify({data,sig:c.sign("sha256",Buffer.from(data),fs.readFileSync(process.argv[2])).toString("base64")}));
console.log("Release "+process.env.VER+": "+Object.keys(files).join(", "));' $OUT $KEY
[ "$1" = publish ] || { echo "Ready in $OUT. Nothing was published."; exit 0; }

# The GitHub login is taken from git itself (git credential); the token is never printed.
TOK=$(printf 'protocol=https\nhost=github.com\n\n' | git credential fill | sed -n 's/^password=//p')
[ -n "$TOK" ] || { echo "git has no GitHub login: run git push once"; exit 1; }
api(){ printf 'header = "Authorization: Bearer %s"\n' "$TOK" | curl -sS --fail-with-body -K - -H "Accept: application/vnd.github+json" "$@"; }
field(){ node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>console.log(JSON.parse(s)[process.argv[1]]))' "$1"; }
API=https://api.github.com/repos/$REPO/releases
NOTES=$(cat tools/release-notes.md)
# stays a draft until every file is uploaded, so players never see half a release
BODY=$(VER=$VER NOTES=$NOTES node -p 'JSON.stringify({tag_name:"v"+process.env.VER,target_commitish:"main",name:"Starless Dawn "+process.env.VER,body:process.env.NOTES,draft:true})')
ID=$(api -X POST -d "$BODY" $API | field id); [ -n "$ID" ] && [ "$ID" != undefined ]
for f in $OUT/*; do
  echo "uploading $(basename "$f")"
  api -X POST -H "Content-Type: application/octet-stream" -T "$f" "https://uploads.github.com/repos/$REPO/releases/$ID/assets?name=$(basename "$f")" > /dev/null
done
api -X PATCH -d '{"draft":false,"make_latest":"true"}' "$API/$ID" | field html_url
