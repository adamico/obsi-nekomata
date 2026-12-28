# The game runs in fixed steps, and counts in seconds

A display can refresh 50 times a second or 240 times. The game must run at the same speed on all of them, and what moves must look smooth.

So the rules always advance in steps of 1/60 s. `src/clock.lua` adds up the time that each drawn frame took and says how many steps to run: none, one or more. What is left over counts for the next frame. The game draws on every refresh, up to 240 a second, and shows what moves between its places before and after the last step.

Balance numbers are in seconds and in pixels per second, and every step is told how many seconds it lasts. A number then says what a player sees, whatever the length of a step, and slow motion only has to pass fewer seconds.

## Considered Options

- **One step per drawn frame, as long as the frame**: no clock, no drawing between steps and no presses to keep. But it needs a limit on the length of a step, such as 1/30 s, or fast shots jump over Enemies when a frame takes long. Timers that repeat would have to carry over what is left, or the rate of fire would depend on the display. And collisions and acceleration would still vary slightly between displays.
- **Fixed steps, with frame times close to 1/60 s rounded to it**: the first version did this, drawing at most 60 frames a second. In a browser, where frames wait for a refresh, the game ran at 87% of its speed at 100 Hz, 115% at 75 Hz and 110% at 144 Hz.

## Consequences

- Each step first keeps the places of what moves on the field, and the drawing uses `View.position`. A thing that jumps to another place calls `View.forget`, or it would be drawn on the way there. What moves is drawn up to one step late.
- A frame can run no step at all, so `src/input.lua` keeps a press until a step has read it.
- One frame runs at most four steps, and the rest of its time is dropped. After a stall the game goes on from where it was instead of racing to catch up. Below 15 frames a second it slows down.
- Slow motion doesn't skip steps. `game.time_scale` says how many seconds a step lasts for the ship, the Enemies, the shots and the effects, each on its own. The time of a Run, the Combo's time limit, the sky, the field's shake and the white flash before a break-up get the whole step.
- Steps of 1/60 s don't add up exactly. Code that compares times allows for a tiny difference, or things would end a step late.
- The engine's `util.stepper`, in a version that has it, can do the work of `src/clock.lua`. That wouldn't change this decision.
