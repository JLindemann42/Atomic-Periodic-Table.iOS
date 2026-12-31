// Asks App Store Connect whether a key works, and whether what an upload needs is there. Xcode only says "Authentication
// failed". The key stays on this machine: Apple gets a token signed with it, as from Xcode. Nothing is changed there.
//
//   node tools/ci/check-app-store-key.mjs path/to/AuthKey_XXXXXXXXXX.p8
//
// It asks for the issuer ID. The TestFlight workflow gives everything in the environment instead.
import { createPrivateKey, sign } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { basename } from 'node:path'
import { createInterface } from 'node:readline/promises'

const APP = 'com.jlindemann.science'
const NEEDED = { [APP]: ['APP_GROUPS', 'APPLE_ID_AUTH'], [`${APP}.widgets`]: ['APP_GROUPS'] }
const NAMES = { APP_GROUPS: 'App Groups', APPLE_ID_AUTH: 'Sign in with Apple' }

let failed = false
const good = text => console.log(`OK       ${text}`)
const bad = text => { failed = true; console.log(`PROBLEM  ${text}`) }
const stop = text => { bad(text); process.exit(1) }

const file = process.argv[2]
const env = name => process.env[name]?.trim()
// As it is, because Xcode also gets it so.
const pem = file ? readFileSync(file, 'utf8') : process.env.KEY
const keyID = env('KEY_ID') || (file && basename(file).match(/^AuthKey_(\w+)\.p8$/)?.[1])
let issuer = env('ISSUER_ID')
if (!issuer && process.stdin.isTTY) {
  const terminal = createInterface({ input: process.stdin, output: process.stdout })
  issuer = (await terminal.question('Issuer ID: ')).trim()
  terminal.close()
}
if (!pem) stop('there is no key (secret APP_STORE_CONNECT_KEY)')
if (!keyID) stop('there is no key ID (secret APP_STORE_CONNECT_KEY_ID)')
if (!issuer) stop('there is no issuer ID (secret APP_STORE_CONNECT_ISSUER_ID)')
if (!/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(issuer)) bad('the issuer ID does not look like one: 36 characters with four dashes')

let key
try { key = createPrivateKey(pem) } catch { stop('the key file cannot be read as a key') }
if (key.asymmetricKeyDetails?.namedCurve !== 'prime256v1') stop('the key is not of the kind that Apple gives')
good(`the key file can be read, key ID ${keyID}`)

function token(claims) {
  const part = value => Buffer.from(JSON.stringify(value)).toString('base64url')
  const now = Math.floor(Date.now() / 1000)
  const text = `${part({ alg: 'ES256', kid: keyID, typ: 'JWT' })}.${part({ ...claims, iat: now - 30, exp: now + 300, aud: 'appstoreconnect-v1' })}`
  return `${text}.${sign('sha256', Buffer.from(text), { key, dsaEncoding: 'ieee-p1363' }).toString('base64url')}`
}

async function ask(path, claims = { iss: issuer }) {
  const reply = await fetch(`https://api.appstoreconnect.apple.com/v1/${path}`, {
    headers: { Authorization: `Bearer ${token(claims)}` }, signal: AbortSignal.timeout(20_000),
  })
  const body = await reply.json().catch(() => ({}))
  const error = body.errors?.[0]
  return { status: reply.status, date: reply.headers.get('date'), data: body.data ?? [], error: error ? `${error.code}: ${error.detail}` : '' }
}

const apps = await ask(`apps?filter[bundleId]=${APP}&fields[apps]=name,bundleId`)
if (apps.status === 401) {
  bad(`Apple does not accept the key (401 ${apps.error})`)
  const skew = Math.abs(Date.now() - Date.parse(apps.date)) / 1000
  if (skew > 120) console.log(`         This machine's clock is ${Math.round(skew)} seconds off, which is enough to be refused.`)
  const own = await ask('apps?limit=1', { sub: 'user' })
  console.log(own.status === 401
    ? '         The key ID, issuer ID and file do not belong together, or the key was revoked or is not for App Store Connect.'
    : '         It is an individual key. Signing needs a team key.')
  process.exit(1)
}
if (apps.status !== 200) stop(`Apple knows the key but refuses (${apps.status} ${apps.error})`)
good('Apple accepts the key')

const app = apps.data.find(app => app.attributes.bundleId === APP)
if (app) good(`the app is in App Store Connect: ${app.attributes.name}`)
else bad(`there is no app with the bundle ID ${APP} in App Store Connect`)

const [ids, users] = await Promise.all([ask(`bundleIds?filter[identifier]=${APP}&limit=200`), ask('users?limit=1')])
// Only somebody with the role Admin may see the users, so this tells the role without saying who they are.
if (users.status === 200) good('the key has the role Admin')
else console.log(`WARNING  the key does not seem to have the role Admin, which signing needs (${users.status} ${users.error})`)

if (ids.status !== 200) bad(`the app IDs cannot be read (${ids.status} ${ids.error})`)
else await Promise.all(Object.entries(NEEDED).map(async ([identifier, needed]) => {
  const id = ids.data.find(id => id.attributes.identifier === identifier)
  if (!id) return bad(`the app ID ${identifier} is not registered`)
  const has = await ask(`bundleIds/${id.id}/bundleIdCapabilities`)
  if (has.status !== 200) return bad(`what ${identifier} may do cannot be read (${has.status} ${has.error})`)
  const missing = needed.filter(type => !has.data.some(one => one.attributes.capabilityType === type))
  if (missing.length) bad(`${identifier} lacks ${missing.map(type => NAMES[type]).join(' and ')}`)
  else good(`${identifier} is registered with ${needed.map(type => NAMES[type]).join(' and ')}`)
}))
console.log(failed ? '\nNot ready yet: see PROBLEM above.' : '\nReady. Apple does not tell whether the app group is chosen in both app IDs.')
process.exitCode = failed ? 1 : 0
