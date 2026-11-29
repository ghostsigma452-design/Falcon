import falcon


var fg = newEngine("Falcon Engine", 1000, 1000)

var cubeModel = parseOBJ("Assets/Gun.obj").format()

var cam = newCamera(aspectRatio = 1000.0'f32 / 1000.0'f32)

discard fg.createPipeline("shaders/vert.spv", "shaders/frag.spv")

discard fg.loadTexture("Assets/grass.png", 0)


var cube1 = spawnModel(fg, cubeModel, pos = [-1.2'f32, 0.0'f32, -3.0'f32], textureID = 0'u32)   
var cube2 = fg.spawnModel(cubeModel, pos = [2.1'f32, 2.0'f32, -3.0'f32], textureID = 0'u32)
discard cube1

# 5. Main Render Loop
while fg.running:
  fg.processEvents()


  
  discard setRelativeMouseMode(true.Bool32)
  var deltaTime = fg.getDeltaTime()
  if SDL_SCANCODE_W in getPressedKeys():
    cam.transform.moveZ(-3 * deltaTime)

  if SDL_SCANCODE_S in getPressedKeys():
    cam.transform.moveZ(3 * deltaTime)

  if SDL_SCANCODE_A in getPressedKeys():
    cam.transform.moveX(-3 * deltaTime)

  if SDL_SCANCODE_D in getPressedKeys():
    cam.transform.moveX(3 * deltaTime)

  cube2.transform.rotateX(5.0 * deltaTime)

  let m = mouseNorm()
  cam.transform.rot[0] += m[1]  # yaw
  cam.transform.rot[1] += m[2] # pitch   



  fg.update(cam.transform.pos, cam.getViewProjectionMatrix())

fg.destroy()