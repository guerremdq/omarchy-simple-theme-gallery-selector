# Simple Theme Gallery Selector for Omarchy

A simple theme browser: a list on the left, a screenshot on the right, Enter to use it.
It shows the community themes on [themes.omarchy.org](https://themes.omarchy.org).

![Simple Theme Gallery Selector](preview.png)

Want filters, collections and theme updates? Use the fuller
[Theme Marketplace](https://github.com/tahayvr/omarchy-theme-marketplace-plugin) plugin instead.

## Install

```bash
omarchy plugin add https://github.com/guerremdq/omarchy-simple-theme-gallery-selector --enable
```

This puts a palette icon on the bar.

## Usage

Click the icon to open the gallery. You can also bind a key to:

```bash
omarchy-shell shell toggle guerremdq.simple-theme-gallery-selector '{}'
```

| Key | Action |
| --- | --- |
| Type | Search by name or GitHub user |
| Up, Down, Page Up, Page Down, Home, End | Move |
| Enter, or double-click | Install the theme and switch to it |
| Esc | Clear the search, then close |

## Dependencies

Nothing extra to install. It uses `bash`, `curl`, `git` and `jq`, and Omarchy's own `omarchy-theme-set` and `omarchy-git-url-check`.
No sudo is required.

## Good to know

- **It never overwrites a theme you have.** If you already have a different theme with the same folder name, it stops and says so.
  A theme you installed earlier is only switched to, not downloaded again.
- Themes are cloned from their GitHub repositories at their latest version. They are made by many people, and nobody reviews every change.
  Omarchy itself skips the files in an installed theme that could run code.
- Themes are ordinary Omarchy themes: `omarchy theme update` and `omarchy theme remove` work on them.
- The list and screenshots come from `cdn.themes.omarchy.org`. They are fetched only while the gallery is open, the list at most once a day,
  and kept in `~/.cache/omarchy-simple-theme-gallery-selector`.

## Remove

```bash
omarchy plugin remove guerremdq.simple-theme-gallery-selector
```

The themes you installed stay.

## Development

`tests/test.sh` runs the helper against a made-up catalog in a temporary home. It needs `git` and `jq`, and `node` for the search test.

MIT licensed. Not affiliated with Omarchy.

The screenshot shows the [Argentina](https://github.com/santiagoei/omarchy-argentina) theme, Copyright (c) 2026 santiagoei, also under the MIT license.
