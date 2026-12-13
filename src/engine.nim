import vulkanContext, window, pipeline, sdl2, cglm, model, builtins, command, descriptors, texture, vk14, materials, entity

type 
  falconEngine* = object 
    ctx*: vulkanContext
    window*: VulkanWindow
    models*: seq[model]
    pipelines*: seq[VulkanPipeline]
    activePipeline*: VulkanPipeline
    bindlessTextures*: BindlessTextures # Global bindless texture pack (Set 1)
    textureSampler*: VkSampler            # Shared texture sampler
    event*: Event
    running*: bool
    framebufferResized*: bool
    lastTime*: uint32
    deltaTime*: float64

proc newEngine*(title: string, width: int, height: int): falconEngine =
  var win = newVulkanWindow(title, width, height)
  var ctx = newVk(win)
  ctx.initVk()

  # Use the bindless descriptor pack already created by initVk on ctx
  let sampler = createTextureSampler(ctx.device.logicalDevice)

  result.ctx = ctx
  result.window = win
  result.models = @[]
  result.pipelines = @[]
  result.bindlessTextures = ctx.bindlessTextures  # Share the same descriptor set
  result.textureSampler = sampler
  result.running = true

# Pipeline Management

proc addPipeline*(fg: var falconEngine, pipe: VulkanPipeline) =
  fg.pipelines.add(pipe)
  if fg.pipelines.len == 1:
    fg.activePipeline = pipe

proc setActivePipeline*(fg: var falconEngine, index: int) =
  if index >= 0 and index < fg.pipelines.len:
    fg.activePipeline = fg.pipelines[index]

proc setActivePipeline*(fg: var falconEngine, pipe: VulkanPipeline) =
  fg.activePipeline = pipe

proc createPipeline*(
    fg: var falconEngine,
    vertPath, fragPath: string,
    extraLayouts: openArray[VkDescriptorSetLayout] = [],
    depthWrite: bool = true,
    cullMode: VkCullModeFlags = cast[VkCullModeFlags](VK_CULL_MODE_BACK_BIT)
): VulkanPipeline =
  let pipe = fg.ctx.createPipeline(vertPath, fragPath, extraLayouts, depthWrite, cullMode)
  fg.addPipeline(pipe)
  result = pipe

# Model Spawning

proc spawnModel*[V, I](
  fg: var falconEngine,
  vertices: openArray[V],
  indices: openArray[I],
  pos: Vec3 = [0.0'f32, 0.0'f32, 0.0'f32],
  rot: Vec3 = [0.0'f32, 0.0'f32, 0.0'f32],
  scale: Vec3 = [0.25'f32, 0.25'f32, 0.25'f32],
  textureID: uint32 = 0,
  mat: material = PlasticPBR
): model =
  var m = fg.ctx.spawnModel(vertices, indices, pos, rot, scale, mat)
  m.mesh.textureIndex = textureID
  fg.models.add(m)
  result = m

proc spawnModel*(
  fg: var falconEngine,
  model: tuple[vertices: seq[GPUVertex], indices: seq[uint32]],
  pos: Vec3 = [0.0'f32, 0.0'f32, 0.0'f32],
  rot: Vec3 = [0.0'f32, 0.0'f32, 0.0'f32],
  scale: Vec3 = [0.25'f32, 0.25'f32, 0.25'f32],
  textureID: uint32 = 0,
  mat: material = PlasticPBR,
  add: bool = true
): model =
  var m = fg.ctx.spawnModel(model[0], model[1], pos, rot, scale, mat)
  m.mesh.textureIndex = textureID
  if add == true:
    fg.models.add(m)
  result = m

# Engine Update Loop
proc update*(engine: var falconEngine, camPos: Vec3, viewProj: Mat4, skySphere: var model) =
  if engine.framebufferResized:
    engine.framebufferResized = false
    engine.ctx.recreateSwapchain()


  var renderBatch = newSeq[RenderModel](engine.models.len)
  for idx in 0 ..< engine.models.len:
    var m = engine.models[idx]
    m.updateMVP(viewProj)
    renderBatch[idx] = m.mesh

  engine.ctx.drawFrame(
    engine.activePipeline,
    engine.pipelines[1],    # ← new
    skySphere.mesh,      # ← new
    viewProj,
    renderBatch,
    camPos
  )

  var currentTime = getTicks()
  var deltaTime = float64(currentTime - engine.lastTime) / 1000.0   

  engine.lastTime = currentTime
  engine.deltaTime = deltaTime

proc loadTexture*(fg: falconEngine, path: string, id: uint32): Texture =
  var textureSampler = createTextureSampler(fg.ctx.device.logicalDevice)
  var myTexture = loadTexture(
  fg.ctx.device.logicalDevice,
  fg.ctx.physicalDevice,
  fg.ctx.renderer.commandPool,
  fg.ctx.renderer.graphicsQueue,
  fg.bindlessTextures.descriptorSet,
  textureSampler,
  path,
  id # Bindless Array Index 0
  )
  return myTexture

# Event Handling & Main Loop Control

proc processEvents*(fg: var falconEngine) =
  pumpEvents()
  while pollEvent(fg.event):
    case fg.event.kind
    of QuitEvent:
      fg.running = false
    of WindowEvent:
      if fg.event.window.event == WindowEvent_Close:
        fg.running = false
      elif fg.event.window.event == WindowEvent_Resized or fg.event.window.event == WindowEvent_SizeChanged:
        fg.framebufferResized = true
    else:
      discard

proc getDeltaTime*(fg: falconEngine): float64 =
  return fg.deltaTime

# Cleanup & Teardown

proc destroy*(fg: var falconEngine) =
  for pipe in fg.pipelines:
    pipe.cleanup()
  fg.pipelines.setLen(0)

  fg.ctx.destroy()
  fg.window.cleanup()
  fg.running = false