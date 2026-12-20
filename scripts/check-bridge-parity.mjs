#!/usr/bin/env node
// The iOS and Android hosts intentionally carry separate copies of the bridge
// shim (there is no shared JS build step). This check fails the moment they
// drift: run it from CI or before touching either copy.
import { readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = join(dirname(fileURLToPath(import.meta.url)), '..')

function read(relativePath) {
  return readFileSync(join(root, relativePath), 'utf8')
}

function between(source, start, end, file) {
  const from = source.indexOf(start)
  const to = source.indexOf(end, from + start.length)
  if (from === -1 || to === -1) {
    throw new Error(`Could not find bridge markers in ${file}`)
  }
  return source.slice(from + start.length, to)
}

// Kotlin's raw string is indented and trimIndent() removes the common prefix,
// so compare line content rather than exact leading whitespace.
function normalize(script) {
  return script
    .split('\n')
    .map((line) => line.trim())
    .filter((line) => line.length > 0)
    .join('\n')
}

const swiftFile = 'ios/Sources/ZintroWidgetCore/ZintroWidgetBridgeScript.swift'
const kotlinFile =
  'android/zintro-widget/src/main/kotlin/space/zintro/widget/ZintroWidgetBridge.kt'

const swift = normalize(
  between(read(swiftFile), '#"""', '"""#', swiftFile)
)
const kotlin = normalize(
  between(read(kotlinFile), 'val documentStartScript: String = """', '""".trimIndent()', kotlinFile)
)

if (swift !== kotlin) {
  console.error('Bridge scripts differ between iOS and Android.')
  console.error('iOS source:    ' + swiftFile)
  console.error('Android source: ' + kotlinFile)
  process.exit(1)
}

console.log('Bridge scripts match on iOS and Android.')
