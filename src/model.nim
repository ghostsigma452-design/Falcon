import command, cglm, entity, transform, buffer, vk14, materials

type
  model* = ref object of entity
    mesh*: RenderModel
    material*: material

type
  GPUSceneData* = object
    viewProj*: Mat4

proc updateMVP*(m: var model, viewProj: Mat4) =
  # Update and store model matrix and material on mesh
  var modelMat = m.transform.getModelMatrix()
  copyMem(addr m.mesh.matrix[0][0], unsafeAddr modelMat[0][0], sizeof(m.mesh.matrix))
  if m.material.len > 0:
    m.mesh.material = m.material

  # Copy viewProj to SSBO
  var sceneData = GPUSceneData(viewProj: viewProj)
  m.mesh.sceneSSBO.copyData(addr sceneData, sizeof(GPUSceneData).VkDeviceSize)

proc setMaterial*(m: var model, mat: material) =
  m.material = mat
  m.mesh.material = mat

proc cleanup*(m: model) =
  m.mesh.cleanup()