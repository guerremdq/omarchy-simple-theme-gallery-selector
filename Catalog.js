// One theme per line from bin/gallery: name, repository, slug, commit.
// The list comes from the internet, so anything of the wrong shape is dropped.
function parse(raw) {
  var themes = []
  var lines = String(raw || "").split("\n")
  for (var i = 0; i < lines.length && themes.length < 10000; i++) {
    var f = lines[i].split("\t")
    if (f.length !== 4 || !f[0]) continue
    if (!/^https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/.test(f[1])) continue
    if (!/^[a-z0-9_][a-z0-9._+-]*$/.test(f[2]) || !/^[0-9a-f]{40,64}$/.test(f[3])) continue
    themes.push({ name: f[0].slice(0, 80), url: f[1], slug: f[2], commit: f[3] })
  }
  return themes
}

// Every word typed has to appear in the name or the GitHub user.
function filter(themes, text) {
  var words = String(text || "").toLowerCase().split(/\s+/).filter(function(w) { return w })
  if (words.length === 0) return themes
  return themes.filter(function(t) {
    var where = (t.name + " " + t.url.split("/")[3]).toLowerCase()
    return words.every(function(w) { return where.indexOf(w) !== -1 })
  })
}

if (typeof module !== "undefined") module.exports = { parse: parse, filter: filter }
