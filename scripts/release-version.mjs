/**
 * Release version selection for zintro-sdk.
 *
 * Versions advance through single-digit fields (1.0.9 -> 1.1.0) so repeated
 * releases stay easy to read and never produce ambiguous-looking versions.
 */

const MAX_FIELD = 9;
const VERSION_PATTERN = /^(\d+)\.(\d+)\.(\d+)(?:-[0-9A-Za-z.-]+)?$/;

const parseVersion = (version) => {
  const match = VERSION_PATTERN.exec(version);
  if (!match) {
    throw new Error(`Invalid version '${version}'. Use x.y.z (for example 1.0.0).`);
  }
  return [Number(match[1]), Number(match[2]), Number(match[3])];
};

export const nextReleaseVersion = (version) => {
  let [major, minor, patch] = parseVersion(version);
  patch += 1;
  if (patch > MAX_FIELD) {
    patch = 0;
    minor += 1;
    if (minor > MAX_FIELD) {
      minor = 0;
      major += 1;
    }
  }
  return `${major}.${minor}.${patch}`;
};

export const resolveReleaseVersion = (currentVersion, tagExists) => {
  let candidate = currentVersion;
  while (tagExists(`v${candidate}`)) {
    candidate = nextReleaseVersion(candidate);
  }
  return candidate;
};
