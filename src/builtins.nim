import camera, cglm, sdl2, input, entity, transform, helper

type
  GPUVertex* = object
    pos*: array[4, float32]      # 16 bytes (Position)
    normal*: array[4, float32]   # 16 bytes (Normal)
    texCoord*: array[4, float32] # 16 bytes (UV coordinates packed into vec4)

type 
  fpsPlayer* = ref object of entity
    enabled: bool

proc newPlayer*(pos: Vec3, cam: var Camera): fpsPlayer =
  new(result)
  result.components = @[component(transform: Transform(pos: pos, scale: [1.0'f32, 1.0'f32, 1.0'f32]))]
  result.enabled = true
  discard setRelativeMouseMode(true.Bool32)
  result.transform.pos = pos
  
proc update*(p: fpsPlayer, cam: var Camera, deltaTime: float) =
  if p.enabled == false:
    discard setRelativeMouseMode(false.Bool32)
    return
  let m = mouseNorm()
  cam.transform.rot[0] += m[1] # pitch
  cam.transform.rot[1] += m[2] # yaw

  # Build horizontal forward/right from camera yaw so looking up/down doesn't slow walking
  var flatTransform = Transform(rot: [0.0'f32, cam.transform.rot[1], 0.0'f32], scale: [1.0'f32, 1.0'f32, 1.0'f32])
  let forward = flatTransform.getForward()
  let right = flatTransform.getRight()
  let speed = (5.0 * deltaTime).float32

  if SDL_SCANCODE_W in getPressedKeys():
    p.transform.move(forward * speed)
  if SDL_SCANCODE_S in getPressedKeys():
    p.transform.move(forward * -speed)
  if SDL_SCANCODE_D in getPressedKeys():
    p.transform.move(right * speed)
  if SDL_SCANCODE_A in getPressedKeys():
    p.transform.move(right * -speed)

  cam.transform.pos = p.transform.pos
  discard setRelativeMouseMode(true.Bool32)

proc enable*(p: var fpsPlayer) =
  p.enabled = true

proc disable*(p: var fpsPlayer) =
  p.enabled = false




    
