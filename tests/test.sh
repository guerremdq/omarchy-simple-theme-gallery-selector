#!/bin/bash
# Runs the helper against a made-up catalog and local git repositories, in a temporary home.
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export HOME=$T/home XDG_CACHE_HOME=$T/cache THEME_GALLERY_URL=file://$T/site PATH=$T/bin:$PATH
export GIT_CONFIG_GLOBAL=$T/gitconfig GIT_CONFIG_NOSYSTEM=1
mkdir -p "$HOME" "$T/bin" "$T/site" "$T/repos/acme"
git config --global user.name t; git config --global user.email t@example.com
git config --global "url.file://$T/repos/.insteadOf" https://github.com/
printf '#!/bin/sh\necho "$1" >>%s/set\n[ ! -e %s/setfails ]\n' "$T" "$T" >"$T/bin/omarchy-theme-set"
printf '#!/bin/sh\nexit 0\n' >"$T/bin/omarchy-git-url-check"; chmod +x "$T"/bin/*
failed=0; check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; failed=1; fi; }
g() { "$here/bin/gallery" "$@" 2>"$T/err"; }
repo() { git init -q "$T/repos/acme/$1"; echo x >"$T/repos/acme/$1/$2"; git -C "$T/repos/acme/$1" add .; git -C "$T/repos/acme/$1" commit -qm "$1"; }
repo omarchy-dune-theme colors.toml; repo omarchy-mine-theme colors.toml; repo omarchy-empty-theme README; repo omarchy-moved-theme colors.toml
head() { git -C "$T/repos/acme/omarchy-$1-theme" rev-parse HEAD; }
u() { echo "https://github.com/acme/omarchy-$1-theme"; }
dune=$(head dune) mine=$(head mine) empty=$(head empty) moved=$(head moved)
# The repository moves on after the catalog was made
echo newer >"$T/repos/acme/omarchy-moved-theme/colors.toml"; git -C "$T/repos/acme/omarchy-moved-theme" commit -qam newer
c=$(printf 'a%.0s' {1..40})
shot() { mkdir -p "$T/site/previews/$1/$c"; magick "${@:2}" "$T/site/previews/$1/$c/1200.webp"; }
shot dune -size 1200x675 plasma:red-blue; shot anim -size 50x50 xc:red xc:blue; shot area -size 3000x3000 xc:red; shot wide -size 9000x100 xc:red
shot cut -size 1200x675 plasma:red-blue; truncate -s 9000 "$T/site/previews/cut/$c/1200.webp"
mkdir -p "$T/site/previews/"{png,text}"/$c"; magick -size 50x50 xc:red "png:$T/site/previews/png/$c/1200.webp"; echo img >"$T/site/previews/text/$c/1200.webp"
jq -n --arg c "$c" --arg dune "$dune" --arg mine "$mine" --arg empty "$empty" --arg moved "$moved" '{themes: ([["dune","Dune\t<b>x</b>\nx",$dune],["mine","Mine",$mine],["empty","Empty",$empty],["moved","Moved",$moved],["gone","Gone",$c],["lost","Lost",$c],["twin","Twin",$c],["twin","Twin 2",$c]]
    | map({slug:.[0],name:.[1],repo:"https://github.com/acme/omarchy-\(.[0])-theme",commit:.[2]}))
  + [{slug:"../x",name:"a",repo:"https://github.com/a/b",commit:$c},{slug:"b",name:"b",repo:"ext::sh -c id",commit:$c},
     {slug:"c",name:"c",repo:"https://github.com/a/b\nx",commit:$c},{slug:"d",name:"d",repo:"https://github.com/a/b",commit:"../../x"},{slug:7}]}' >"$T/site/catalog.min.json"

g list >"$T/list"
check "lists only well-formed themes" '[[ $(cut -f3 "$T/list" | sort | xargs) == "dune empty gone lost mine moved twin twin" ]]'
check "names stay on one line" '[[ $(grep -c "^Dune <b>x</b> x	" "$T/list") == 1 ]]'
echo broken >"$T/site/catalog.min.json"; touch -d '3 days ago' "$XDG_CACHE_HOME/omarchy-simple-theme-gallery-selector/themes.tsv"
check "keeps the old list when the site is broken" '[[ $(g list | wc -l) == 8 ]]'
check "no list and no site is an error" '! XDG_CACHE_HOME=$T/none g list'
check "downloads a preview" 'cmp -s "$(g preview dune $c)" "$T/site/previews/dune/$c/1200.webp"'
check "missing preview is an error" '! g preview mine $c'
for bad in anim area wide cut png text; do
  check "refuses an unsafe preview: $bad" '! g preview $bad $c && grep -q "not a safe image" "$T/err" && [[ -z $(find "$XDG_CACHE_HOME" -name "$bad-*") ]]'
done
echo img >"$XDG_CACHE_HOME/omarchy-simple-theme-gallery-selector/previews/dune-$c.webp"
check "checks saved previews too" '! g preview dune $c && g preview dune $c >/dev/null'
check "refuses a path as a preview" '! g preview ../dune $c && ! g preview dune ../x'
check "leaves no temporary files" '[[ -z $(find "$XDG_CACHE_HOME" -name ".*new*" -o -name ".img*") ]]'
D=$HOME/.config/omarchy/themes
check "installs and applies" 'g install dune $(u dune) $dune && [[ -f $D/dune/colors.toml && $(cat "$T/set") == dune ]]'
echo edited >"$D/dune/colors.toml"
M=$D/moved
check "installs the revision that was shown" 'g install moved $(u moved) $moved && [[ $(git -C "$M" rev-parse HEAD) == "$moved" && $(cat "$M/colors.toml") == x ]]'
check "omarchy theme update still works" 'git -C "$M" pull -q && [[ $(cat "$M/colors.toml") == newer ]]'
check "applies an installed theme without replacing it" 'g install dune $(u dune) $dune && [[ $(cat "$D/dune/colors.toml") == edited ]]'
mkdir "$D/mine"; echo precious >"$D/mine/colors.toml"
check "never touches your own theme" '! g install mine $(u mine) $mine && [[ $(cat "$D/mine/colors.toml") == precious ]] && grep -q "different theme" "$T/err"'
rm -r "$D/mine"; ln -s "$T/nowhere" "$D/mine"
check "never replaces a link" '! g install mine $(u mine) $mine && [[ -L $D/mine ]]'
check "refuses a repository without colours" '! g install empty $(u empty) $empty && [[ ! -e $D/empty ]] && grep -q colours "$T/err"'
check "reports a failed download" '! g install gone $(u gone) $c && grep -q "Download failed" "$T/err"'
mkdir "$T/repos/acme/omarchy-lost-theme"; repo omarchy-lost-theme colors.toml
check "refuses a revision the repository does not have" '! g install lost $(u lost) $c && [[ ! -e $D/lost ]]'
rm -rf "$D/moved"; no() { ! g install "$@" && grep -q "$why" "$T/err" && [[ ! -e $D/moved && ! -e $D/twin ]]; }
why="list has changed"
check "refuses another repository or revision than listed" 'no moved $(u dune) $moved && no moved $(u moved) $dune'
check "refuses two themes with the same slug" 'no twin $(u twin) $c'
check "refuses a theme that is not listed" 'no nope $(u dune) $dune'
why="Not a theme"
check "refuses malformed requests" 'no moved && no moved $(u moved) && no "" "" "" && no ../x $(u dune) $dune && no moved "ext::sh -c id" $moved && no moved $(u moved) main'
touch "$T/setfails"; check "reports when Omarchy can't apply" '! g install dune $(u dune) $dune && grep -q "apply" "$T/err"'
check "cleans up after itself" '[[ -z $(find "$D" -maxdepth 1 -name ".new*") ]]'
if command -v node >/dev/null; then
  check "search and parsing" 'node -e "
    const C=require(process.argv[1]),c=\"a\".repeat(40),a=require(\"assert\");
    const t=C.parse([\"Tokyo Night\thttps://github.com/x/y\ttn\t\"+c,\"Bad\tfile:///etc\tb\t\"+c,\"\",\"x\"].join(\"\n\"));
    a.equal(t.length,1);a.equal(C.parse([1,2].map(n=>\"T\\thttps://github.com/x/y\"+n+\"\\ttn\\t\"+c).join(\"\\n\")).length,0);a.equal(C.filter(t,\"night TOK\").length,1);a.equal(C.filter(t,\"x tokyo\").length,1);a.equal(C.filter(t,\"dawn\").length,0)" "$here/Catalog.js"'
fi
exit $failed
