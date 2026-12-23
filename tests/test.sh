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
repo() { git init -q "$T/repos/acme/$1"; echo x >"$T/repos/acme/$1/$2"; git -C "$T/repos/acme/$1" add .; git -C "$T/repos/acme/$1" commit -qm x; }
repo omarchy-dune-theme colors.toml; repo omarchy-mine-theme colors.toml; repo omarchy-empty-theme README
c=$(printf 'a%.0s' {1..40})
mkdir -p "$T/site/previews/dune/$c"; echo img >"$T/site/previews/dune/$c/1200.webp"
jq -n --arg c "$c" '{themes: ([["dune","Dune\t<b>x</b>\nx"],["mine","Mine"],["empty","Empty"],["gone","Gone"]] | map({slug:.[0],name:.[1],repo:"https://github.com/acme/omarchy-\(.[0])-theme",commit:$c}))
  + [{slug:"../x",name:"a",repo:"https://github.com/a/b",commit:$c},{slug:"b",name:"b",repo:"ext::sh -c id",commit:$c},
     {slug:"c",name:"c",repo:"https://github.com/a/b\nx",commit:$c},{slug:"d",name:"d",repo:"https://github.com/a/b",commit:"../../x"},{slug:7}]}' >"$T/site/catalog.min.json"

g list >"$T/list"
check "lists only well-formed themes" '[[ $(cut -f3 "$T/list" | sort | xargs) == "dune empty gone mine" ]]'
check "names stay on one line" '[[ $(grep -c "^Dune <b>x</b> x	" "$T/list") == 1 ]]'
echo broken >"$T/site/catalog.min.json"; touch -d '3 days ago' "$XDG_CACHE_HOME/omarchy-simple-theme-gallery-selector/themes.tsv"
check "keeps the old list when the site is broken" '[[ $(g list | wc -l) == 4 ]]'
check "no list and no site is an error" '! XDG_CACHE_HOME=$T/none g list'
check "downloads a preview" '[[ $(cat "$(g preview dune $c)") == img ]]'
check "missing preview is an error" '! g preview mine $c'
check "refuses a path as a preview" '! g preview ../dune $c && ! g preview dune ../x'
check "leaves no temporary files" '[[ -z $(find "$XDG_CACHE_HOME" -name ".*new*" -o -name ".img*") ]]'
D=$HOME/.config/omarchy/themes
check "installs and applies" 'g install dune && [[ -f $D/dune/colors.toml && $(cat "$T/set") == dune ]]'
echo edited >"$D/dune/colors.toml"
check "applies an installed theme without replacing it" 'g install dune && [[ $(cat "$D/dune/colors.toml") == edited ]]'
mkdir "$D/mine"; echo precious >"$D/mine/colors.toml"
check "never touches your own theme" '! g install mine && [[ $(cat "$D/mine/colors.toml") == precious ]] && grep -q "different theme" "$T/err"'
rm -r "$D/mine"; ln -s "$T/nowhere" "$D/mine"
check "never replaces a link" '! g install mine && [[ -L $D/mine ]]'
check "refuses a repository without colours" '! g install empty && [[ ! -e $D/empty ]]'
check "reports a failed download" '! g install gone && grep -q "Download failed" "$T/err"'
check "refuses a theme that is not listed" '! g install nope && ! g install "" && ! g install ../x'
touch "$T/setfails"; check "reports when Omarchy can't apply" '! g install dune && grep -q "apply" "$T/err"'
check "cleans up after itself" '[[ -z $(find "$D" -maxdepth 1 -name ".new*") ]]'
if command -v node >/dev/null; then
  check "search and parsing" 'node -e "
    const C=require(process.argv[1]),c=\"a\".repeat(40),a=require(\"assert\");
    const t=C.parse([\"Tokyo Night\thttps://github.com/x/y\ttn\t\"+c,\"Bad\tfile:///etc\tb\t\"+c,\"\",\"x\"].join(\"\n\"));
    a.equal(t.length,1);a.equal(C.filter(t,\"night TOK\").length,1);a.equal(C.filter(t,\"x tokyo\").length,1);a.equal(C.filter(t,\"dawn\").length,0)" "$here/Catalog.js"'
fi
exit $failed
