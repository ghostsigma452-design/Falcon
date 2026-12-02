import falcon


var fg = newEngine("Falcon Engine", 1000, 1000)

var cubeModel = parseOBJ("Assets/Gun.obj").format()
var skyModel = parseOBJ("Assets/sky.obj").format()

var cam = newCamera(aspectRatio = 1000.0'f32 / 1000.0'f32)

var player = newPlayer(cam.transform.pos, cam)

discard fg.createPipeline("shaders/vert.spv", "shaders/frag.spv")
discard fg.createPipeline("shaders/skyv.spv", "shaders/skyf.spv", cullmode = cast[VkCullModeFlags](VK_CULL_MODE_NONE))

discard fg.loadTexture("Assets/grass.png", 0)
discard fg.loadTexture("Assets/sky.png", 1)


var cube1 = fg.spawnModel(cubeModel, pos = [-1.2'f32, 0.0'f32, -3.0'f32], textureID = 0'u32, mat = GoldPBR)   
var cube2 = fg.spawnModel(cubeModel, pos = [2.1'f32, 2.0'f32, -3.0'f32], textureID = 0'u32, mat = PlasticPBR)
var skySphere = fg.spawnModel(skyModel, textureID = 1'u32, add = false)
discard cube1

# 5. Main Render Loop
while fg.running:
  fg.processEvents()

  var deltaTime = fg.getDeltaTime()

  if SDL_SCANCODE_ESCAPE in getPressedKeys():
    player.disable()
  if SDL_SCANCODE_P in getPressedKeys():
    player.enable()

  cube2.transform.rotateX(5.0 * deltaTime)


  player.update(cam, deltaTime)

  fg.update(cam.transform.pos, cam.getViewProjectionMatrix(), skySphere.mesh)

fg.destroy()