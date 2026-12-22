import { serviceMode } from '../../PC端/Web/serviceMode.mjs'

// 只提供环境提示，管理员权限仍由服务端校验。
export async function environmentLabel(origin = location.origin) {
  const mode = await serviceMode(origin)
  return mode === 'synthetic_demo' ? '演示环境' : '正式环境'
}
