import cglm, helper

type
  Transform* = object 
    pos*: Vec3
    rot*: Vec3    
    scale*: Vec3

proc getModelMatrix*(t: Transform): Mat4 =
  glm_mat4_identity(result)
  glm_translate(result, t.pos)
  glm_rotate(result, t.rot[0], [1.0'f32, 0.0'f32, 0.0'f32])
  glm_rotate(result, t.rot[1], [0.0'f32, 1.0'f32, 0.0'f32])
  glm_rotate(result, t.rot[2], [0.0'f32, 0.0'f32, 1.0'f32])
  glm_scale(result, t.scale)
  return result

proc getForward*(t: Transform): Vec3 =
  let m = t.getModelMatrix()
  # Column 2 of a column-major Mat4 is the local +Z axis; negate it for -Z forward
  result = [-m[2][0], -m[2][1], -m[2][2]]
  glm_vec3_normalize(result)

proc getRight*(t: Transform): Vec3 =
  let m = t.getModelMatrix()
  # Column 0 is local +X
  result = [m[0][0], m[0][1], m[0][2]]
  glm_vec3_normalize(result)

proc getUp*(t: Transform): Vec3 =
  let m = t.getModelMatrix()
  # Column 1 is local +Y
  result = [m[1][0], m[1][1], m[1][2]]
  glm_vec3_normalize(result)

proc setPos*(t: var Transform, v: Vec3)=
  t.pos = v

proc setRot*(t: var Transform, v: Vec3)=
  t.rot = v

proc setScale*(t: var Transform, v: Vec3)=
  t.scale = v

proc move*(t: var Transform, v: Vec3)=
  t.setPos(v + t.pos)

proc moveX*(t: var Transform, v: float)=
  t.setPos(vec3(v, 0f, 0f) + t.pos)

proc moveY*(t: var Transform, v: float)=
  t.setPos(vec3(0f, v, 0f) + t.pos)

proc movez*(t: var Transform, v: float)=
  t.setPos(vec3(0f, 0f, v) + t.pos)

proc rotate*(t: var Transform, v: Vec3)=
  t.setRot(v + t.rot)

proc rotateX*(t: var Transform, v: float)=
  t.setRot(vec3(v, 0f, 0f) + t.rot)

proc rotateY*(t: var Transform, v: float)=
  t.setRot(vec3(0f, v, 0f) + t.rot)

proc rotateZ*(t: var Transform, v: float)=
  t.setRot(vec3(0f, 0f, v) + t.rot)

proc scale*(t: var Transform, v: Vec3)=
  t.setScale(v + t.scale)

proc scale*(t: var Transform, v: float)=
  t.setScale(t.scale * v)