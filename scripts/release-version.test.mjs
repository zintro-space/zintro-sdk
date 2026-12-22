import { describe, expect, it } from 'vitest'
import { nextReleaseVersion } from './release-version.mjs'

describe('release-version script', () => {
  it('rejects malformed versions', () => {
    expect(() => nextReleaseVersion('not-a-version')).toThrow("Invalid version 'not-a-version'")
  })
})
