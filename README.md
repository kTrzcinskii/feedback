# Feedback

2D puzzle-action platformer.

## Merchant playtest

Find the merchant to the right of spawn in progression room 01 or to the left in The Proving Hall.
Approach the merchant and choose **Talk** to pause and read their greeting.
Click anywhere, press Space or press Enter to advance the text and open the shop.
Merchants without dialogue offer **Trade** directly, as do merchants you’ve already spoken to during this visit.
Select an item to see its effect, price and stock. **Buy** spends a credit and replaces
any stack of a different item. You return to the item grid after buying unless the
merchant sells out. **Cancel** returns to the same square without spending.
Click the held item beside the HP squares to use it.

Tab or the arrow keys move focus in the shop. Enter activates the focused button and Esc goes back.
Page Up and Page Down scroll longer monologues. F interacts with the merchant and Q uses the held item during play.

Each attempt grants four temporary credits. One credit buys a tonic (+1 HP) or shield (2 seconds of invulnerability).
The held stack carries into the next room. Restarting or dying restores the stack you entered with and restocks merchants.

Place `scenes/shop/merchant.tscn` in a room and edit **Tonics**, **Shields** and optional **Dialogue**
in the Inspector. The default merchant carries three tonics and one shield and disappears when sold out.
The player's `max_stack_size` defaults to 3. Set it to 1 to disable stacking.

For a different appearance, drag a scene from `scenes/shop/merchants/` into the room.
Feathercap, Bone Peddler, Kit the Collector and Prism Moth inherit the base merchant's
trading, dialogue and sold-out effect. Their single-frame textures in `assets/sheets/`
come from the SVG pipeline's `generated/sheets/merchant-*-idle.svg` exports.
