import { execFileSync } from 'node:child_process'
import { watch } from 'node:fs'
import { fileURLToPath } from 'node:url'

const apple = new URL('../', import.meta.url)
const cwd = fileURLToPath(apple)
const watching = process.argv.includes('--watch')

function run(command, args) {
  execFileSync(command, args, { cwd, stdio: 'inherit' })
}

function signingArguments() {
  const configuredIdentity = process.env.FREQUENCY_MAC_SIGNING_IDENTITY?.trim() || undefined
  const identities = configuredIdentity ? '' : execFileSync(
    '/usr/bin/security', ['find-identity', '-v', '-p', 'codesigning'], { encoding: 'utf8' },
  )
  const identity = configuredIdentity ?? identities.match(/^\s*\d+\) ([A-Fa-f0-9]{40}) "Apple Development: /m)?.[1]
  if (!identity || identity === '-') {
    console.warn('Mac build is ad hoc signed. Keychain may ask again after a rebuild.')
    return ['CODE_SIGN_STYLE=Manual', 'CODE_SIGN_IDENTITY=-']
  }
  return ['CODE_SIGN_STYLE=Manual', `CODE_SIGN_IDENTITY=${identity}`]
}

function launch() {
  try {
    run('xcodegen', ['generate', '--use-cache'])
    run('xcodebuild', [
      '-project', 'Frequency.xcodeproj', '-scheme', 'Frequency macOS',
      '-configuration', 'Debug', '-destination', 'platform=macOS,arch=' + process.arch.replace('x64', 'x86_64'),
      '-derivedDataPath', '.build/mac', '-quiet', ...signingArguments(), 'build',
    ])
    run('xcrun', ['swift', 'Scripts/relaunch-mac.swift'])
    console.log('Frequency launched.')
  } catch (error) {
    if (error.code === 'ENOENT') console.error(error.message)
    if (!watching) process.exitCode = 1
    else console.error('Launch failed. Save a change to retry.')
  }
}

if (watching) {
  let timer
  // Synchronous builds queue filesystem events until the current launch finishes.
  for (const path of ['Frequency', 'Fixture', 'project.yml', 'Frequency-Private.plist']) {
    watch(new URL(path, apple), { recursive: true }, () => {
      clearTimeout(timer)
      timer = setTimeout(launch, 450)
    })
  }
  console.log('Watching Apple sources. Press Ctrl-C to stop watching.')
}

launch()
