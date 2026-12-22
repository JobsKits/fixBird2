import { http } from '@kit.NetworkKit'

interface ResponseBody {
  status: string
  version: string
  mode: string
}

export async function serviceMode(origin: string): Promise<string> {
  const request = http.createHttp()
  try {
    const response = await request.request(origin.replace(/\/+$/, '') + '/api/v38/healthz', {
      method: http.RequestMethod.GET,
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 5000,
      readTimeout: 5000
    })
    if (response.responseCode !== 200 || typeof response.result !== 'string') {
      throw new Error('HTTP ' + response.responseCode)
    }
    const body = JSON.parse(response.result) as ResponseBody
    if (body.status !== 'ok' || body.version !== '3.8' ||
      (body.mode !== 'production' && body.mode !== 'synthetic_demo')) {
      throw new Error('服务未就绪或版本不匹配')
    }
    return body.mode
  } catch (error) {
    throw new Error('读取服务数据失败 ' + (error as Error).message)
  } finally {
    request.destroy()
  }
}
