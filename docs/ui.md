# UI

All interface art comes from one theme, `assets/ui/hud_theme.tres`. It is registered project-wide
(`gui/theme/custom` in `project.godot`), so no scene assigns it by hand.

## Palette

The colours are taken from the world and character art.

| Token | Hex | Used for |
| --- | --- | --- |
| Ink | `#0b0f14` | outlines, the darkest edge of every frame |
| Deep | `#141c26` | inset wells |
| Slate | `#1a2430` | panel fills |
| Steel | `#647588` | borders, muted lines |
| Violet | `#c3a1ff` | focus rings, primary buttons, ornaments (the parry aura) |
| Amber | `#ffda93` | credits and the merchant UI |
| Teal | `#82d8c6` | corner studs on merchant frames |

## Type

Both families are bundled under the SIL Open Font License (see `assets/fonts/README.md`).

| Role | Face | Theme variations |
| --- | --- | --- |
| Body | Chakra Petch Regular | the theme's `default_font` |
| Emphasis | Chakra Petch Medium, SemiBold, Bold | buttons, `KeyLabel`, `CreditLabel`, `HeadingLabel` |
| Display | Cinzel Bold | `TitleLabel`, `TitleCardLabel` |

## Textures

Frames are nine-slice SVGs. The first line of each file states its margins, and the matching
`StyleBoxTexture` in the theme repeats them. Edit the SVG and Godot reimports it.

| Texture | Style | Used by |
| --- | --- | --- |
| `assets/ui/panel.svg` | slate panel, steel border, corner rivets | `Panel`, `HudPanel`, pause menu |
| `assets/ui/panel_inset.svg` | recessed well | `InsetPanel`, portrait, item details |
| `assets/ui/button.svg` | raised button | `Button`, `MenuEntry` (hover and pressed tint it) |
| `assets/ui/button_primary.svg` | raised violet button | `PrimaryButton` |
| `assets/ui/slot.svg` | item well | `SlotButton` |
| `assets/ui/keycap.svg` | key cap with a side band | `Keycap` |
| `assets/ui/pip.svg` | diamond, tinted by the theme | health pips |
| `assets/ui/divider.svg` | violet diamond rule | headings |
| `assets/ui/vignette.svg` | soft screen-edge shade | full-screen menus |
| `assets/shop/dialogue-rule.svg` | amber-framed dialogue panel | `DialoguePanel` |
| `assets/shop/frame.svg` | amber portrait frame | `PortraitFrame` |
| `assets/shop/prompt.svg` | speech bubble with a tail | `PromptButton` |

## Variations

| Variation | Extends | Use |
| --- | --- | --- |
| `HudPanel` | `PanelContainer` | translucent in-game panels |
| `InsetPanel` | `PanelContainer` | wells inside a panel |
| `DialoguePanel`, `PortraitFrame`, `PromptButton` | | merchant dialogue |
| `PrimaryButton`, `MenuEntry`, `SlotButton` | `Button` | call to action, menus, item slots |
| `Keycap` with a `KeyLabel` inside | | a key the player can press |
| `HeadingLabel`, `TitleLabel`, `TitleCardLabel` | `Label` | section heads, logo, room name |
| `HintLabel`, `CreditLabel`, `NoticeLabel` | `Label` | secondary text, money, warnings |

## Keys in the UI

Key hints come from `KeyHints` (`scripts/ui/key_hints.gd`), which reads the InputMap. To change a
binding, edit the action in `project.godot`; every hint and the controls screen follow.

## Debug overlay

`scenes/ui/debug_overlay.tscn` is the telemetry readout (HP, velocity, FPS, parry state). It is off by
default; `F3` (`ToggleDebugOverlay`) shows it, also while the game is paused. `GameHUD` loads it by
path only when `OS.is_debug_build()` is true, and the Release export presets exclude its scene,
script and theme, so release builds carry neither the code nor its mono font.
