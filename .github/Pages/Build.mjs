import { lstatSync, mkdirSync, readFileSync, realpathSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('../../', import.meta.url))
const site = join(root, '.官网')
const output = resolve(process.argv[2])
// 从空目录开始，只有公开资源可以进入 Pages 制品。
mkdirSync(output)
const files = [
  'index.html',
  'diagrams.html',
  'technician.jpg',
  'styles.css',
  'scene.js',
  'page-jump.js',
  'page-jump.css',
  'diagram-viewport.js',
  'diagram-architecture.js',
  'diagram-assets.js',
  'diagrams.js',
]

for (const file of files) {
  const path = join(site, file)
  if (realpathSync(path) !== path || !lstatSync(path).isFile()) throw new Error('Invalid site file ' + file)
  const destination = join(output, file)
  mkdirSync(dirname(destination), { recursive: true })
  let data = readFileSync(path)
  if (!data.length) throw new Error('Empty site file ' + file)

  // 仅修改发布副本。自托管版继续使用原有的服务端路由。
  if (file === 'index.html') {
    data = data.toString('utf8')
      .replaceAll('href="/admin/">管理后台', 'href="#roles">查看管理角色')
      .replaceAll('href="/">进入维修工作台', 'href="#workflow">查看维修流程')
      .replaceAll('href="/">维修工作台', 'href="#workflow">维修流程')
    if (/(?:href|src)=["']\//.test(data)) throw new Error('Root-relative link in Pages output')
  }
  writeFileSync(destination, data, { flag: 'wx' })
}
