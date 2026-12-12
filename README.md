# Feedback

2D puzzle-action platformer.

## Merchant playtest

Find the merchant to the right of spawn in progression room 01 or to the left in The Proving Hall.
Click **Trade** nearby to pause, then click an item to buy it. Switching items requires confirmation
and discards the previous stack. Click the held item beside the HP squares to use it.

Tab or the arrow keys move focus in the shop. Enter activates the focused button and Esc goes back.
Page Up and Page Down scroll longer monologues. F opens trade and Q uses the held item during play.

Each attempt grants four temporary credits. One credit buys a tonic (+1 HP) or shield (2 seconds of invulnerability).
The held stack carries into the next room. Restarting or dying restores the stack you entered with and restocks merchants.

Place `scenes/shop/merchant.tscn` in a room and edit **Tonics**, **Shields** and optional **Dialogue**
in the Inspector. The default merchant carries three tonics and one shield and disappears when sold out.
The player's `max_stack_size` defaults to 3. Set it to 1 to disable stacking.

For a different appearance, drag a scene from `scenes/shop/merchants/` into the room.
Feathercap, Bone Peddler, Kit the Collector and Prism Moth inherit the base merchant's
trading, dialogue and sold-out effect. Their single-frame textures in `assets/sheets/`
come from the SVG pipeline's `generated/sheets/merchant-*-idle.svg` exports.
