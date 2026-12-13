import command, device, swapchain, vkLoader, vk14, window, pipeline, model, cglm, helper, entity, transform, depth, materials, descriptors, sdl2

type
  vulkanContext* = ref object 
    window*: VulkanWindow
    instance*: VkInstance
    surface*: VkSurfaceKHR
    physicalDevice*: VkPhysicalDevice
    queueIndices*: QueueFamilyIndices
    device*: VulkanDevice
    swapchain*: VulkanSwapchain
    depthResources*: DepthResources
    renderer*: VulkanRenderer
    globalLayout*: VkDescriptorSetLayout
    bindlessTextures*: BindlessTextures # Stored centrally in context

proc createGlobalDescriptorLayout(device: VkDevice): VkDescriptorSetLayout =
  var bindings: array[2, VkDescriptorSetLayoutBinding]

  # Binding 0: Vertex Buffer SSBO
  bindings[0].binding = 0
  bindings[0].descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER
  bindings[0].descriptorCount = 1
  bindings[0].stageFlags = VK_SHADER_STAGE_VERTEX_BIT.VkShaderStageFlags

  # Binding 1: Scene Matrix SSBO
  bindings[1].binding = 1
  bindings[1].descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER
  bindings[1].descriptorCount = 1
  bindings[1].stageFlags = VK_SHADER_STAGE_VERTEX_BIT.VkShaderStageFlags

  var layoutInfo: VkDescriptorSetLayoutCreateInfo
  layoutInfo.sType = VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO
  layoutInfo.bindingCount = bindings.len.uint32
  layoutInfo.pBindings = addr bindings[0]

  if vkCreateDescriptorSetLayout(device, addr layoutInfo, nil, addr result) != VK_SUCCESS:
    raise newException(Exception, "Failed to create Global Descriptor Set Layout!")

proc newVk*(win: VulkanWindow): vulkanContext =
  new(result)

  let instance = win.vkInstance
  let surface = win.vkSurface
  loadPhysicalDeviceProcs(instance)
  let (physicalDevice, queueIndices) = pickPhysicalDevice(instance, surface)
  let dev = newVulkanDevice(instance, physicalDevice, queueIndices)
  loadLogicalDeviceProcs(win.vkInstance, dev.logicalDevice)
  result.window = win
  result.instance = instance
  result.surface = surface
  result.physicalDevice = physicalDevice
  result.queueIndices = queueIndices
  result.device = dev

proc newSwapchain*(ctx: vulkanContext, width: int, height: int): VulkanSwapchain =
  return newVulkanSwapchain(ctx.physicalDevice, ctx.device.logicalDevice, ctx.surface, ctx.queueIndices, width, height)

proc createPipeline*(
    ctx: vulkanContext,
    vertPath, fragPath: string,
    extraLayouts: openArray[VkDescriptorSetLayout] = [],
    depthWrite: bool = true,
    cullMode: VkCullModeFlags = cast[VkCullModeFlags](VK_CULL_MODE_BACK_BIT)
): VulkanPipeline =
  var allLayouts = @[ctx.globalLayout, ctx.bindlessTextures.setLayout]
  for l in extraLayouts:
    allLayouts.add(l)

  var pushRange = VkPushConstantRange(
    stageFlags: VkShaderStageFlags(VK_SHADER_STAGE_VERTEX_BIT.uint32 or VK_SHADER_STAGE_FRAGMENT_BIT.uint32),
    offset: 0'u32,
    size: 128'u32
  )

  var pipelineLayoutInfo = VkPipelineLayoutCreateInfo(
    sType: VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO,
    setLayoutCount: allLayouts.len.uint32,
    pSetLayouts: if allLayouts.len > 0: addr allLayouts[0] else: nil,
    pushConstantRangeCount: 1'u32,
    pPushConstantRanges: addr pushRange
  )
  return newVulkanPipeline(
    ctx.device.logicalDevice,
    ctx.swapchain.extent,
    pipelineLayoutInfo,
    vertPath,
    fragPath,
    ctx.swapchain.format,
    VK_FORMAT_D32_SFLOAT,  # ← was ctx.swapchain.format (color format!)
    depthWrite,
    cullMode
  )

proc getDrawableExtent*(ctx: vulkanContext): tuple[width, height: int] =
  var w, h: cint = 0
  if ctx.window != nil and ctx.window.sdlWindow != nil:
    vulkanGetDrawableSize(ctx.window.sdlWindow, addr w, addr h)
  if w <= 0 or h <= 0:
    return (0, 0)
  return (w.int, h.int)

proc initVk*(ctx: var vulkanContext) =
  let (w, h) = ctx.getDrawableExtent()
  let swapchain = newSwapchain(ctx, if w > 0: w else: 1000, if h > 0: h else: 1000)
  
  # Initialize bindless textures pack inside context
  ctx.bindlessTextures = newBindlessTextures(ctx.device.logicalDevice)

  let renderer = newVulkanRenderer(
    ctx.instance,
    ctx.device.logicalDevice,
    ctx.queueIndices.graphicsFamily.uint32,
    ctx.queueIndices.presentFamily.uint32
  )

  # Create Depth Buffer Resources
  let depthRes = createDepthResources(
    ctx.physicalDevice,
    ctx.device.logicalDevice,
    swapchain.extent
  )

  ctx.swapchain = swapchain
  ctx.depthResources = depthRes
  ctx.renderer = renderer

  ctx.globalLayout = createGlobalDescriptorLayout(ctx.device.logicalDevice)

proc spawnModel*[V, I](
    ctx: vulkanContext,
    vertices: openArray[V],
    indices: openArray[I],
    pos: Vec3 = [0.0'f32, 0.0'f32, 0.0'f32],
    rot: Vec3 = [0.0'f32, 0.0'f32, 0.0'f32],
    scale: Vec3 = [1.0'f32, 1.0'f32, 1.0'f32],
    mat: material = PlasticPBR
): model =
  new(result)

  result.mesh = newRenderModel(
    ctx.physicalDevice,
    ctx.device,
    ctx.globalLayout,
    vertices,
    indices,
    getMemFlags(),
    mat
  )
  result.material = mat

  result.components = @[
    component(transform: Transform(pos: pos, rot: rot, scale: scale))
  ]

proc recreateSwapchain*(ctx: vulkanContext) =
  let (w, h) = ctx.getDrawableExtent()
  if w <= 0 or h <= 0:
    return

  discard vkDeviceWaitIdle(ctx.device.logicalDevice)

  ctx.depthResources.cleanup(ctx.device.logicalDevice)
  ctx.swapchain.cleanup()

  ctx.swapchain = ctx.newSwapchain(w, h)
  ctx.depthResources = createDepthResources(
    ctx.physicalDevice,
    ctx.device.logicalDevice,
    ctx.swapchain.extent
  )

proc drawFrame*(
    ctx: vulkanContext,
    pipeline: VulkanPipeline,
    skyPipeline: VulkanPipeline,
    skySphere: RenderModel,
    viewProj: Mat4,
    models: openArray[RenderModel],
    cameraPos: Vec3
) =
  let (w, h) = ctx.getDrawableExtent()
  if w <= 0 or h <= 0:
    return

  let needsRecreate = drawFrame(
    ctx.renderer,
    ctx.swapchain,
    ctx.depthResources,
    pipeline,
    skyPipeline,
    skySphere,
    models,
    viewProj,
    cameraPos,
    ctx.bindlessTextures.descriptorSet
  )
  if needsRecreate:
    ctx.recreateSwapchain()

proc destroy*(ctx: vulkanContext) =
  ctx.renderer.cleanup()
  ctx.depthResources.cleanup(ctx.device.logicalDevice)
  ctx.swapchain.cleanup()
  ctx.device.cleanup()