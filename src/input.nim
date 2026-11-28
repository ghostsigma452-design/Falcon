import sdl2

type
  KeyList* = seq[Scancode]

{.push warning[HoleEnumConv]: off.}
proc getPressedKeys*(): KeyList =
  result = @[]
  var numKeys: int = 0
  let state = getKeyboardState(addr numKeys)
  if state == nil:
    return
  let count = if numKeys > 0: min(numKeys, SDL_NUM_SCANCODES.int + 1) else: SDL_NUM_SCANCODES.int + 1
  for i in 0 ..< count:
    if state[i] != 0:
      result.add(Scancode(i))
{.pop.}