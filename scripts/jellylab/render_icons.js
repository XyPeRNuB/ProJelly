const { chromium } = require('playwright'); const fs = require('fs')
;(async () => {
  const b = await chromium.launch()
  for (const [src, out, size, transparent] of JSON.parse(process.argv[2])) {
    const p = await b.newPage({ viewport: { width: size, height: size } })
    const svg = fs.readFileSync('/w/' + src, 'utf8').replace('<svg ', `<svg width="${size}" height="${size}" `)
    await p.setContent(`<html><body style="margin:0;background:transparent">${svg}</body></html>`)
    await p.screenshot({ path: '/w/' + out, omitBackground: transparent })
    await p.close()
  }
  await b.close()
})()
