# FEEDBACK — website

Static showcase site for the game. Plain HTML + CSS + JS, no frameworks, no build step.

## Preview

```sh
python3 -m http.server 8080
# open http://localhost:8080
```

Any static file server works; opening `index.html` directly also works in most browsers.

## Layout

```
index.html          the whole page (single page, anchor navigation)
css/styles.css      design tokens, 9-slice frames, the hero diorama, responsive rules
js/script.js        mobile menu, scroll-spy, reveal-on-scroll, lightbox and trailer dialogs
js/translations.js  localization dictionaries keyed by semantic IDs
assets/img/         game art copied from assets/ (sprite sheets, UI frames, environment, items)
assets/fonts/       Cinzel and Chakra Petch (SIL OFL, licence texts included)
assets/media/       screenshots, trailer poster, trailer
.gdignore           keeps Godot from importing this folder
```

The palette, type and frame textures come from the game's UI theme; see `../docs/ui.md`.
Changes to the game's theme should be mirrored in the `:root` block of `css/styles.css`.

## Localization

The English source text lives in `index.html`, and the explicit English values
live in `window.FEEDBACK_TRANSLATIONS.en` in `js/translations.js`. Polish values
live in `window.FEEDBACK_TRANSLATIONS.pl`.

Every translated element has a semantic `data-i18n-key`, for example
`hero_tagline` or `copyright`. Attribute translations use `data-i18n-attr`,
such as `alt`, `aria-label`, or `content`.

To add another language:

1. Add a new object such as `fr` to `window.FEEDBACK_TRANSLATIONS`.
2. Add translated values for every semantic key already present in `en`.
3. Add an `EN`/`FR` button with `data-language="fr"` to the navigation.
4. Verify every `data-i18n-key` in `index.html` exists in the new dictionary.

The switcher persists the selected language in localStorage.

## Replacing the placeholders

| What | Where | Notes |
| --- | --- | --- |
| Screenshots | `assets/media/screenshot-01.jpg` … `screenshot-06.jpg` | 16:9; update the English `alt` in `index.html` and the matching `en`/`pl` dictionary values |
| Trailer | `assets/media/trailer.mp4` + `trailer-poster.jpg` | the poster is shown until play |
| Download button | `index.html` | two links, in the nav and the hero; currently point to GitHub Releases |

## Deploying

Upload the folder to any static host. For GitHub Pages, publish the `website/`
directory (for example with a workflow that uploads it as the Pages artifact).
