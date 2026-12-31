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
assets/img/         game art copied from assets/ (sprite sheets, UI frames, environment, items)
assets/fonts/       Cinzel and Chakra Petch (SIL OFL, licence texts included)
assets/media/       screenshots, trailer poster, trailer
.gdignore           keeps Godot from importing this folder
```

The palette, type and frame textures come from the game's UI theme; see `docs/ui.md`.
Changes to the game's theme should be mirrored in the `:root` block of `css/styles.css`.

## Replacing the placeholders

| What | Where | Notes |
| --- | --- | --- |
| Screenshots | `assets/media/screenshot-01.jpg` … `screenshot-06.jpg` | 16:9; update the `alt` text in `index.html` |
| Trailer | `assets/media/trailer.mp4` + `trailer-poster.jpg` | the poster is shown until play |
| Download button | search for `TODO` in `index.html` | two links, in the nav and the hero |

## Deploying

Upload the folder to any static host. For GitHub Pages, publish the `website/`
directory (for example with a workflow that uploads it as the Pages artifact).
