# Feedback - Gameplay Ruleset

## IMPORTANT NOTE

All proposed values need to be tested in the actual game once the test level is implemented and adjusted so that they "feel right".

## 1. Design principles

The gameplay should revolve around mastering a single mechanic: parrying. It should serve three purposes:

1. **Defence:** Neutralizing enemy attacks and avoiding damage.
2. **Offence:** Redirecting enemy projectiles and using enemy attacks against enemies or environmental objects.
3. **Movement:** Manipulating the player's momentum to perform advanced platforming manoeuvres.

The parry system should reward precise timing and directional input. It should not become a continuously active shield.

The initial implementation should support eight-directional parrying and two categories of parry targets:

- Enemy attacks (projectiles and physical attacks).
- Solid environmental surfaces (walls, ceilings and floors).

## 2. Parry

### 2.1. Directions

The player can perform a parry in eight directions:

- Horizontal: left and right.
- Vertical: up and down.
- Diagonal: up-left, up-right, down-left and down-right.

The direction is determined by the directional input held at the moment the parry button is pressed.

The directional input is sampled once when the parry starts and remains locked throughout its active duration.

If no directional input is provided, the parry defaults to the direction the character is facing.

Diagonal directions are normalized to prevent diagonal parries from having a larger effective range.

### 2.2. Hitbox

The parry hitbox is directional rather than surrounding the entire character.

It should be implemented as an angular sector (arc) originating near the player's centre and extending in the selected direction.

Initial parameters:

| Parameter | Proposed value |
| --- | ---: |
| Number of directions | 8 |
| Hitbox range | 1.0 character heights |
| Angular coverage | ±22.5° |
| Direction changes during parry | Not allowed |

The hitbox should be sufficiently large to make parrying reliable while still requiring the player to face the incoming attack.

### 2.3. Activation and input behaviour

Parrying is activated by pressing a dedicated button.

Rules:

- Pressing the parry button starts the parry window immediately.
- Holding the button does not extend the active duration.
- Holding the button does not automatically trigger another parry after the cooldown.
- A new parry requires releasing and pressing the button again.
- Pressing the button during cooldown has no effect.
- Parrying is available both on the ground and in the air.

This makes the mechanic dependent on timing rather than button holding.

### 2.4. Active duration and cooldown

The parry has two distinct time intervals:

**Active duration:** The period during which the directional hitbox can interact with attacks or surfaces.

**Cooldown:** The period after the active window during which another parry cannot be initiated.

The length of the cooldown depends on the outcome of the parry:

- **Successful parry** (an attack or surface was parried during the active window): a short cooldown. Consecutive attacks can be parried with only a brief pause, and surface-parry chains (wall and ceiling bounces) stay fluid.
- **Missed parry** (the active window ended without a success): the full cooldown, which is noticeably longer, so spamming the parry button is punished.

Initial parameters:

| Parameter | Proposed value |
| --- | ---: |
| Active duration | 0.20 s |
| Cooldown after a successful parry | 0.10 s |
| Cooldown after a missed parry | 0.35 s |
| Total time between activations (success) | 0.30 s |
| Total time between activations (miss) | 0.55 s |

The active window begins immediately upon button activation. There is no startup animation that delays the hitbox.

The cooldown starts when the active window ends. Its length is decided at that moment: a success anywhere in the window earns the short cooldown.

### 2.5. Successful parry resolution

A parry is successful when a valid attack or surface intersects the directional parry hitbox during the active window.

Different interactions produce different results.

#### A. Projectile parry

When an enemy projectile enters the active parry hitbox:

- The projectile is successfully parried.
- Its velocity is reversed by 180 degrees, preserving its original speed.
- The projectile can damage enemies and activate environmental mechanisms.
- The projectile can still damage the player if it subsequently collides with them.

Projectile lifecycle: a projectile (parried or not) is removed as soon as its flight path contacts static world geometry (floors, walls, platforms) or leaves the level's world bounds. Contact with characters follows the rules in Sections 2.5 and 4 instead.

#### B. Physical attack parry

When an enemy's physical attack intersects the active parry hitbox:

- The attack is neutralized.
- The player receives an impulse based on the incoming attack direction that launches them at the same speed however they were moving, even while falling (Section 3.4).
- The resulting velocity can be used to perform movement manoeuvres, such as crossing gaps or reaching elevated platforms.

#### C. Environmental surface parry

The player can also parry solid surfaces without requiring an enemy attack.

When the player activates a parry directed towards a solid surface and the surface intersects the active parry hitbox:

- The player receives an impulse directed opposite to the parry direction: the player pushes off the surface the way they parried into it.
- For a straight parry this is the direction away from the contacted surface (the surface normal). A diagonal parry launches diagonally: a down-left parry launches the player up-right, whether the surface hit was the floor or a wall.
- Existing tangential velocity is preserved.
- The resulting movement allows the player to bounce off walls, ceilings and floors.

This mechanic is intended to provide an alternative to conventional wall jumping.

For example, a player approaching a vertical wall can perform a right-facing parry to propel themselves to the left. Similarly, a downward-facing parry against the floor can produce an upward impulse, and a down-left parry produces an up-right one.

Ordinary surface collisions must not produce this effect. The player must explicitly perform a successful surface parry.

### 2.6. Same-tick parry and death priority

A successful parry must take priority over death caused by the specific attack being parried.

If an enemy attack and the player's parry hitbox collide during the same physics tick, the parry is resolved first.

The following rules apply:

1. Check whether the parry is active.
2. Check whether the incoming attack intersects the directional hitbox.
3. If successful, neutralize or redirect the attack.
4. Apply the corresponding momentum effect, if applicable.
5. Resolve any remaining collisions and damage.

A successfully parried attack cannot decrease player hp during the same tick.

However, independent hazards are still lethal. For example, successfully parrying an enemy projectile does not protect the player from simultaneously touching spikes.

This ordering prevents ambiguous situations in which a visually successful parry still results in death.

Note: I didn't check whether it's possible in godot to enforce such order of colission resolving, need to be checked in development.

## 3. Movement and collision rules

### 3.1. Ordinary horizontal movement

Horizontal movement is controlled using left (A/left arrow) and right(D/ right arrow) directional input.

Initial rules:

- Pressing a horizontal movement key immediately sets the player's ordinary horizontal velocity to the configured movement speed in the corresponding direction.
- Releasing the movement key immediately stops ordinary horizontal movement.
- Pressing the opposite direction immediately changes the direction of ordinary horizontal movement.
- Ordinary horizontal movement does not introduce additional inertia or acceleration.

An important exception is momentum obtained through parrying.

Parry-generated momentum should not be discarded simply because the player releases the movement button.

On the ground, however, it is not kept forever: an impulse that does not lift the player off the floor (a wall parry or a physical attack parry while standing) produces a slide that bleeds off through friction until the player stops, or settles into ordinary running speed when a direction is held. Jumping during the slide carries the remaining momentum into the air.

### 3.2. Jumping and gravity

The player can perform a conventional jump while standing on a solid surface.

Initial rules:

- Jumping is only available while grounded.
- Jumping applies an upward velocity impulse.
- The player cannot perform another conventional jump while airborne.
- Gravity continuously accelerates the player downwards.
- Gravity is not disabled during ordinary parrying.

The parry mechanic provides an additional way to generate upward momentum, meaning the player can reach heights that would not be accessible through conventional jumping alone.

### 3.3. Air control

The player retains limited directional control while airborne.

Air control should be weaker than ground movement to preserve the importance of momentum.

Rules:

- Left/right input applies horizontal acceleration while airborne.
- Air control does not immediately overwrite the player's velocity.
- Parry-generated momentum is preserved and can be adjusted through air control.
- The player cannot completely cancel a strong parry impulse instantaneously through ordinary movement input.

This distinction is important because movement should feel responsive without making parry-generated momentum irrelevant.

### 3.4. Momentum and impulse application

The player's movement is represented by a velocity vector:

`v = (vx, vy)`

A successful physical attack parry sets the player's speed along the impulse direction, so its strength does not depend on how they were moving:

`v_new = v_old + u * max(0, J - dot(v_old, u))`

Where:

- `v_old` is the velocity before the parry.
- `u` is the unit direction of the impulse and `J` its speed.
- `v_new` is the resulting velocity.

Falling therefore never weakens an upward launch, and rising never strengthens it. Velocity perpendicular to `u` is kept, and a player already moving faster than `J` along `u` is not slowed down. Surface parries follow Section 3.5 instead.

Gravity and air control continue to influence the player after the impulse is applied.

The player retains the resulting momentum while airborne until another force or collision modifies it. On the ground it decays at the ground momentum drag rate (Section 3.1).

### 3.5. Surface collision and bouncing

Ordinary surface collisions and parry-based surface interactions must be treated as different operations.

**Ordinary collision:**

- The player cannot pass through solid surfaces.
- Velocity directed into the surface is cancelled.
- Contact with a floor establishes the grounded state.
- Contact with a wall does not automatically propel the player in the opposite direction.

**Parry-based collision:**

When a successful surface parry occurs, the player's velocity is modified using the surface normal.

The surface normal determines the direction away from the contacted surface.

The interaction consists of two components:

1. Momentum redirection: If the player is moving towards the surface, the velocity component perpendicular to the surface is reflected. The tangential component is preserved.

2. Momentum generation: An additional impulse is applied opposite to the locked parry direction, allowing the player to generate momentum even when standing still or moving away from the surface.

For a surface with outward unit normal `n` and the locked parry direction `d`, the resulting velocity can be expressed as:

`v_new = clamp_length(v_reflected - modifier * J * d, 2 * ground_movement_speed_ch * character_height)`

where `J` is the configured additional surface-parry impulse, including any surface-specific override or multiplier. The impulse is scaled by `modifier`, and the final velocity magnitude is capped at twice ordinary ground movement speed. The speed cap applies only after a surface parry; other movement and impulses are unaffected. For a straight parry `-d` equals `n`; a diagonal `d` launches diagonally.

If the player is moving towards the surface (`dot(v, n) < 0`), the reflected velocity is calculated as:

`v_reflected = v - (1 + e) * dot(v, n) * n`

where `e` is the coefficient of restitution.

Otherwise, the existing velocity is preserved before applying the additional impulse.

We can have different type of surfaces with different values of `J` and `e` giving us more content for level design.

### 3.6. Collision with hazards and damage handling

#### Ordinary damage

The following interactions decrease player HP:

- Contact with an un-parried enemy attack.
- Contact with an enemy body.
- Contact with an enemy projectile that has not been successfully parried.
- Contact with spikes or other lethal environmental hazards decreases player hp.
- A successful parry only neutralizes the specific attack or interaction that was successfully parried.

After receiving non-lethal damage, the player becomes temporarily invulnerable (0.75 seconds). During this time parrying is still possible.

#### Instant-death hazards

Certain environmental hazards, such as spikes and bottomless pits, kill the player immediately, regardless of remaining HP or active invulnerability.

These hazards cannot be neutralized through ordinary parrying unless explicitly specified otherwise.

Upon death, the level is restarted according to the existing project requirements.

### 3.7. Ranged enemies

Ranged enemies can use one of three movement modes:

- **Patrol:** Move horizontally between configurable bounds relative to their spawn position, reversing direction at either bound.
- **Chase:** Move horizontally toward the player's position and stop within a configurable distance. This mode does not navigate platforms or obstacles.
- **Stationary:** Remain in place and act as a turret.

All modes can fire parryable projectiles at the player. An enemy only fires while the player is within its configured attack range. Shots are aimed at the player's current position when launched and travel in a straight line. The time between shots, first-shot delay, projectile speed, and attack range are configurable per enemy.

Reflected projectiles damage enemies. Enemy maximum HP and damage taken per reflected projectile are configurable; an enemy is defeated when its HP reaches zero. Enemy contact remains harmful to the player according to Section 3.6.

## 3.8. Credits and coin rewards

Credits are stored on the player and are used by the shop. A `CoinPickup` grants its configured value when collected by a living player. A `CoinReward` node can be attached to a gameplay source and connected to one of that source's signals; it spawns a single pickup carrying the configured reward amount.

The ranged-enemy scene uses its `enemy_defeated` signal as an example, and the projectile-puzzle room configures a reward for opening its door. Doors emit `door_opened` after the gate finishes opening, and rooms emit `room_entered` when initialized. Attach a `CoinReward` node to any of these sources, set its trigger source/signal, amount, and pickup parent, or connect it to another gameplay signal for a different action.

Room transitions continue carrying the player's current credits. Room resets restore the room-entry balance and remove previously spawned reward pickups. Resetting the room re-emits `room_entered`; enemies and other reset sources can create fresh drops when their reward signals fire again.

## 4. Initial tunable parameters

The following table collects the parameters that should be exposed for testing and balancing.

| Parameter | Initial value | Unit |
| --- | ---: | --- |
| Parry active duration | 0.20 | s |
| Parry cooldown after a successful parry | 0.10 | s |
| Parry cooldown after a missed parry | 0.35 | s |
| Parry hitbox range | 1.0 | CH |
| Parry angular coverage | ±22.5 | degrees |
| Ground movement speed | TBD | CH/s |
| Ground acceleration | TBD | CH/s² |
| Jump velocity | TBD | CH/s |
| Gravity | TBD | CH/s² |
| Air control acceleration | TBD | CH/s² |
| Ground momentum drag | 30 | CH/s² |
| Physical attack impulse | TBD | CH/s |
| Surface parry impulse | TBD | CH/s |
| Surface parry impulse multiplier | 0.5 | multiplier |
| Surface parry maximum speed | 2 × ground movement speed | multiplier |

where CH is character height. I guess it would be convenient to make units dependent on player size, but we will figure it out during development.

Initial ranged-enemy values are also exposed for balancing:

| Parameter | Initial value | Unit |
| --- | ---: | --- |
| Patrol movement speed | 100 | px/s |
| Patrol bounds | ±160 | px from spawn |
| Chase movement speed | 100 | px/s |
| Chase stop distance | 18 | px |
| Gravity | 1200 | px/s² |
| Attack range | 600 | px |
| Initial shot delay | 0.5 | s |
| Shot interval | 1.5 | s |
| Projectile speed | 340 | px/s |
| Enemy maximum HP | 2 | HP |
| Damage per reflected projectile | 1 | HP |
