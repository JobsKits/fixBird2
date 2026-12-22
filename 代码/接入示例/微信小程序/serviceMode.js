function parse(data) {
  if (!data || data.status !== 'ok' || data.version !== '3.8' || !['production', 'synthetic_demo'].includes(data.mode)) {
    throw new Error('服务未就绪或版本不匹配')
  }
  return data.mode
}

function serviceMode(origin) {
  return new Promise((resolve, reject) => {
    wx.request({
      url: origin.replace(/\/+$/, '') + '/api/v38/healthz',
      method: 'GET',
      timeout: 5000,
      success({ statusCode, data }) {
        if (statusCode !== 200) return reject(new Error('HTTP ' + statusCode))
        try {
          resolve(parse(data))
        } catch (error) {
          reject(error)
        }
      },
      fail: reject
    })
  })
}

module.exports = { serviceMode }
