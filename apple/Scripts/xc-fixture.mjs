import { createServer } from 'node:http'
import { readFileSync } from 'node:fs'

const port = Number(process.env.FREQUENCY_XC_FIXTURE_PORT ?? '44187')
const sample = readFileSync(new URL('../../test/fixtures/tv/segment.bin', import.meta.url))
const timestamp = seconds => new Date(seconds * 1000).toISOString().replace(/[^0-9]/g, '').slice(0, 14) + ' +0000'

createServer((request, response) => {
  const now = Math.floor(Date.now() / 1000)
  const url = new URL(request.url, 'http://localhost')
  const action = url.searchParams.get('action')
  const [, mode, endpoint] = url.pathname.match(/^\/(agent|frequency|action-only|web|playlist|invalid-streams|redirect|large)(\/.*)$/) ?? []
  const path = endpoint ?? url.pathname
  const send = (status, type, content) => response.writeHead(status, { 'Content-Type': type }).end(content)
  const json = value => send(200, 'application/json', JSON.stringify(value))
  const authenticated = url.searchParams.get('username') === 'demo' && url.searchParams.get('password') === 'demo-pass'
  if (mode === 'frequency' && request.headers['user-agent'] !== 'Frequency/1.0') {
    return send(403, 'text/plain', 'Frequency User-Agent required')
  }
  if (mode === 'agent' && request.headers['user-agent'] !== 'Frequency Fixture Client/1.0') {
    return send(403, 'text/plain', 'User-Agent required')
  }
  if (mode === 'web') return send(200, 'text/html', '<html>Provider landing page</html>')
  if (mode === 'playlist') return send(200, 'text/plain', '#EXTM3U\n')
  if (mode === 'redirect') return response.writeHead(302, { Location: 'https://example.invalid/player_api.php' }).end()
  if (path === '/player_api.php' && !authenticated) return json({ user_info: { auth: 0 } })
  if (mode === 'action-only' && !action) return send(200, 'text/html', '<html>Provider landing page</html>')
  if (path === '/player_api.php' && action === 'get_live_categories') {
    return json([
      { category_id: 100, category_name: 'Sports' },
      { category_id: '200', category_name: 'UK | Entertainment' }
    ])
  }
  if (path === '/player_api.php' && action === 'get_live_streams') {
    const channels = [
      { stream_id: '910', name: 'XC Fixture One', epg_channel_id: 'xc.fixture.one',
        stream_icon: `http://127.0.0.1:${port}/fixture.png` },
      { stream_id: 911, name: 'XC Fixture Two', epg_channel_id: null }
    ]
    if (mode === 'large') {
      if (url.searchParams.get('category_id') === '200') return json([channels[0]])
      return send(200, 'application/json', Buffer.alloc(30_000_001, 32))
    }
    if (mode === 'invalid-streams') return json({ user_info: { auth: 1 } })
    if (mode === 'action-only') return json({ data: [channels[0], null, channels[1]] })
    if (mode === 'agent' && url.searchParams.get('category_id') === '100') {
      return json([{ stream_id: 912, name: 'XC Fixture Sports' }])
    }
    if (mode === 'agent') return json({ 910: channels[0], 911: channels[1] })
    return json(channels)
  }
  if (path === '/player_api.php' && action === 'get_short_epg') {
    return json({ epg_listings: [{
      start_timestamp: String(now - 600), stop_timestamp: String(now + 600),
      title: Buffer.from('XC Now and Next').toString('base64'),
      description: Buffer.from('First paragraph.\n\nSecond paragraph.\tMore detail.').toString('base64')
    }] })
  }
  if (path === '/player_api.php' && mode === 'agent') return json({ auth: 'TRUE', status: ' active ' })
  if (path === '/player_api.php') return json({ user_info: { auth: '1', status: 'Active' } })
  if (path === '/xmltv.php' && authenticated) {
    return send(200, 'application/xml', `<?xml version="1.0"?>
<tv><channel id="xc.fixture.one"><display-name>XC Fixture One</display-name></channel>
<programme channel="xc.fixture.one" start="${timestamp(now - 900)}" stop="${timestamp(now + 1800)}">
<title>XC Evening News &amp; Weather</title><desc>A test listing from the provider.</desc></programme>
</tv>`)
  }
  if (/^\/live\/demo\/demo-pass\/91[01]\.m3u8$/.test(path)) {
    const segment = mode ? `/${mode}/fixture.ts` : '/fixture.ts'
    // Repeat the short test clip at explicit timestamp discontinuities for skip tests.
    if (mode === 'agent') {
      const live = path.endsWith('/911.m3u8')
      const sequence = live ? Math.floor(now / 10) : 0
      const clips = Array.from({ length: 6 }, (_, i) => '#EXTINF:10,\n' + segment + '?clip=' + (sequence + i) + '\n')
      return send(200, 'application/vnd.apple.mpegurl',
        '#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-TARGETDURATION:10\n#EXT-X-MEDIA-SEQUENCE:' + sequence + '\n' +
        clips.join('#EXT-X-DISCONTINUITY\n') + (live ? '' : '#EXT-X-ENDLIST\n'))
    }
    return send(200, 'application/vnd.apple.mpegurl',
      `#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-TARGETDURATION:10\n#EXT-X-MEDIA-SEQUENCE:0\n#EXTINF:10,\n${segment}\n#EXT-X-ENDLIST\n`)
  }
  if (path === '/fixture.ts') return send(200, 'video/mp2t', sample)
  if (path === '/fixture.png') {
    return send(200, 'image/png', Buffer.from(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aA9sAAAAASUVORK5CYII=', 'base64'))
  }
  return send(404, 'text/plain', 'Not found')
}).listen(port, '127.0.0.1', () => process.stdout.write(`XC fixture listening on port ${port}\n`))
