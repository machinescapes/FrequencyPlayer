import { readFileSync } from 'node:fs'
import { groupChannels, initialLibrary, parseM3u } from '../../app/public/tv-feeds.ts'

const library = initialLibrary()
library.feeds[0].entries = parseM3u(readFileSync(process.argv[2], 'utf8')).entries
library.builtin = { channels: JSON.parse(readFileSync(0, 'utf8')) }
const guideLeaders = ['BBC One', 'BBC Two HD', 'Channel 4', 'Channel 5 (United Kingdom)',
  'BBC News UK HD', 'E4', 'More4', '5USA']
const channels = groupChannels(library)
const leaders = guideLeaders.flatMap(title => channels.filter(channel => channel.title === title))
const ordered = [...leaders, ...channels.filter(channel => !leaders.includes(channel))]
process.stdout.write(JSON.stringify(ordered.map(channel => ({
  id: channel.id,
  title: channel.title,
  category: channel.streams[0].category,
  guideId: channel.guide?.channelId ?? null,
  logoURL: channel.streams.find(stream => stream.logoUrl)?.logoUrl ?? null,
  streams: channel.streams.filter(stream => stream.playback === 'hls').map(stream => stream.url)
}))))
