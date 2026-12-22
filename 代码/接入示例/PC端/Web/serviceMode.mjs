export async function serviceMode(origin = location.origin) {
  const response = await fetch(new URL('/api/v38/healthz', origin), {
    cache: 'no-store',
    signal: AbortSignal.timeout(5000)
  })
  if (!response.ok) throw new Error('HTTP ' + response.status)
  const data = await response.json()
  if (data?.status !== 'ok' || data.version !== '3.8' || !['production', 'synthetic_demo'].includes(data.mode)) {
    throw new Error('服务未就绪或版本不匹配')
  }
  return data.mode
}
