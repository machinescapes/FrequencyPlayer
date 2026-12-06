import { createServer } from 'node:http'
import { readFileSync } from 'node:fs'

const port = Number(process.env.FREQUENCY_XC_FIXTURE_PORT ?? '44187')
const sample = readFileSync(new URL('../../test/fixtures/tv/segment.bin', import.meta.url))
const now = Math.floor(Date.now() / 1000)
const timestamp = seconds => new Date(seconds * 1000).toISOString().replace(/[^0-9]/g, '').slice(0, 14) + ' +0000'

createServer((request, response) => {
  const url = new URL(request.url, 'http://localhost')
  const action = url.searchParams.get('action')
  const send = (status, type, content) => response.writeHead(status, { 'Content-Type': type }).end(content)
  const json = value => send(200, 'application/json', JSON.stringify(value))
  const authenticated = url.searchParams.get('username') === 'demo' && url.searchParams.get('password') === 'demo-pass'
  if (url.pathname === '/player_api.php' && !authenticated) return json({ user_info: { auth: 0 } })
  if (url.pathname === '/player_api.php' && action === 'get_live_streams') {
    return json([
      { stream_id: '910', name: 'XC Fixture One', epg_channel_id: 'xc.fixture.one' },
      { stream_id: 911, name: 'XC Fixture Two', epg_channel_id: null }
    ])
  }
  if (url.pathname === '/player_api.php' && action === 'get_short_epg') {
    return json({ epg_listings: [{
      start_timestamp: String(now - 600), stop_timestamp: String(now + 600),
      title: Buffer.from('XC Now and Next').toString('base64')
    }] })
  }
  if (url.pathname === '/player_api.php') return json({ user_info: { auth: '1', status: 'Active' } })
  if (url.pathname === '/xmltv.php' && authenticated) {
    return send(200, 'application/xml', `<?xml version="1.0"?>
<tv><channel id="xc.fixture.one"><display-name>XC Fixture One</display-name></channel>
<programme channel="xc.fixture.one" start="${timestamp(now - 900)}" stop="${timestamp(now + 1800)}">
<title>XC Evening News &amp; Weather</title><desc>A test listing from the provider.</desc></programme>
</tv>`)
  }
  if (/^\/live\/demo\/demo-pass\/91[01]\.m3u8$/.test(url.pathname)) {
    return send(200, 'application/vnd.apple.mpegurl',
      '#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-TARGETDURATION:10\n#EXT-X-MEDIA-SEQUENCE:0\n#EXTINF:10,\n/fixture.ts\n#EXT-X-ENDLIST\n')
  }
  if (url.pathname === '/fixture.ts') return send(200, 'video/mp2t', sample)
  return send(404, 'text/plain', 'Not found')
}).listen(port, '127.0.0.1', () => process.stdout.write(`XC fixture listening on port ${port}\n`))
