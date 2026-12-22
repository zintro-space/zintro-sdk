#!/usr/bin/env node
/**
 * Releases every ZinTro widget SDK package to its public registry.
 *
 *   npm run d:sdk                 # publish everything (from the main repo)
 *   node scripts/release.mjs      # same, from this SDK repo
 *
 * Options:
 *   --dry-run                     print the plan without changing or publishing
 *   --version <x.y.z>             set VERSION and sync every manifest
 *   (without --version, an existing version tag auto-advances to the next)
 *   --skip-git                    skip commit/tag/push (tag must already exist)
 *   --only ios,android,npm,flutter  publish only the selected targets
 *   --help
 */
import { spawnSync } from 'node:child_process';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { resolveReleaseVersion } from './release-version.mjs';

const SDK_DIR = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const REPO_URL = 'https://github.com/zintro-space/zintro-sdk.git';
const REPO_HTTPS = 'https://github.com/zintro-space/zintro-sdk';
const MAVEN_NAMESPACE = 'space.zintro';
const MAVEN_ARTIFACT = 'zintro-widget';
const MAVEN_COORDINATES = `${MAVEN_NAMESPACE}:${MAVEN_ARTIFACT}`;
const CENTRAL_PORTAL_API = 'https://central.sonatype.com';
const CENTRAL_STAGING_API = 'https://ossrh-staging-api.central.sonatype.com';
const CENTRAL_TRANSFER_TIMEOUT_MS = 60_000;
const CENTRAL_REQUEST_TIMEOUT_MS = 20_000;
const CENTRAL_DEPLOYMENT_WAIT_MS = 120_000;
const CENTRAL_DEPLOYMENT_POLL_MS = 2_000;
const envFile = [join(SDK_DIR, '.env.release'), resolve(SDK_DIR, '..', '.env.release')].find(
  (filePath) => existsSync(filePath),
);
if (envFile) {
  process.loadEnvFile(envFile);
}

const LINKS = {
  githubRepo: 'https://github.com/organizations/zintro-space/repositories/new',
  npmSignup: 'https://www.npmjs.com/signup',
  npmOrg: 'https://www.npmjs.com/org/create',
  npmTokens: 'https://www.npmjs.com/settings/~/tokens',
  mavenCentral: 'https://central.sonatype.com/',
  mavenNamespaces: 'https://central.sonatype.com/publishing/namespaces',
  mavenAccount: 'https://central.sonatype.com/account',
  mavenGpg: 'https://central.sonatype.org/publish/requirements/gpg/',
  mavenDeployments: 'https://central.sonatype.com/publishing/deployments',
  pubdev: 'https://pub.dev/',
  pubdevPublishers: 'https://pub.dev/publishers',
  pubdevPublishing: 'https://dart.dev/tools/pub/publishing',
  flutterInstall: 'https://docs.flutter.dev/get-started/install',
};

const TARGETS = ['ios', 'android', 'npm', 'flutter'];

const args = process.argv.slice(2);
let dryRun = false;
let skipGit = false;
let versionArg = null;
let only = null;
let help = false;

for (let index = 0; index < args.length; index += 1) {
  const arg = args[index];
  if (arg === '--dry-run') {
    dryRun = true;
  } else if (arg === '--skip-git') {
    skipGit = true;
  } else if (arg === '--help' || arg === '-h') {
    help = true;
  } else if (arg === '--version') {
    versionArg = args[index + 1];
    index += 1;
  } else if (arg.startsWith('--version=')) {
    versionArg = arg.slice('--version='.length);
  } else if (arg === '--only') {
    only = (args[index + 1] ?? '').split(',').map((item) => item.trim()).filter(Boolean);
    index += 1;
  } else if (arg.startsWith('--only=')) {
    only = arg
      .slice('--only='.length)
      .split(',')
      .map((item) => item.trim())
      .filter(Boolean);
  } else {
    console.error(`Unknown option: ${arg}`);
    process.exit(2);
  }
}

const printHelp = () => {
  console.log(`Usage: npm run d:sdk [-- options]

Options:
  --dry-run                        print the plan without changing files or publishing
  --version <x.y.z>                set VERSION and sync all manifests
  --skip-git                       skip commit/tag/push (tag must already be pushed)

Without --version, if the current VERSION tag already exists, the release
auto-advances to the next available version (1.0.2 ... 1.0.9 -> 1.1.0).
  --only ios,android,npm,flutter   publish only the selected targets

Environment for Maven Central:
  MAVEN_CENTRAL_USERNAME, MAVEN_CENTRAL_PASSWORD
  MAVEN_SIGNING_KEY, MAVEN_SIGNING_PASSWORD
  MAVEN_RELEASE_URL (optional; defaults to the Central Portal staging endpoint)

Questions? Read the release guide in README.md.

iOS is distributed via Swift Package Manager using the pushed Git tag; no
registry account is needed (CocoaPods Trunk is read-only for new pods).

Accounts to create/configure:
  GitHub repo:       ${LINKS.githubRepo}
  npm account/token: ${LINKS.npmTokens} (login: npm login; create/use org @zintro-space: ${LINKS.npmOrg})
  Maven Central:     ${LINKS.mavenCentral} (namespace ${MAVEN_NAMESPACE}: ${LINKS.mavenNamespaces})
  Maven signing key: ${LINKS.mavenGpg}
  pub.dev publisher: ${LINKS.pubdevPublishers} (${LINKS.pubdevPublishing})`);
};

if (help) {
  printHelp();
  process.exit(0);
}

if (only !== null) {
  const invalid = only.filter((target) => !TARGETS.includes(target));
  if (invalid.length > 0) {
    console.error(`Invalid --only target(s): ${invalid.join(', ')}. Use: ${TARGETS.join(', ')}`);
    process.exit(2);
  }
}

const selected = only === null ? [...TARGETS] : TARGETS.filter((target) => only.includes(target));

const gitTagExists = (tag) => {
  const result = spawnSync('git', ['-C', SDK_DIR, 'rev-parse', '-q', '--verify', `refs/tags/${tag}`], {
    encoding: 'utf8',
  });
  return result.status === 0;
};

const resolveVersion = (candidate) => {
  if (versionArg !== null || skipGit) {
    return candidate;
  }
  const inside = spawnSync('git', ['-C', SDK_DIR, 'rev-parse', '--is-inside-work-tree'], {
    encoding: 'utf8',
  });
  if (inside.status !== 0) {
    return candidate;
  }
  return resolveReleaseVersion(candidate, gitTagExists);
};

const readVersion = () => readFileSync(join(SDK_DIR, 'VERSION'), 'utf8').trim();
const currentVersion = versionArg ?? readVersion();
const version = resolveVersion(currentVersion);
const autoBumped = version !== currentVersion;

if (!/^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$/.test(version)) {
  console.error(`Invalid version '${version}'. Use x.y.z (for example 1.0.0).`);
  process.exit(2);
}

const changedFiles = [];
const problems = [];

const rel = (filePath) => relative(SDK_DIR, filePath) || '.';

const updateTextFile = (relativePath, transform) => {
  const filePath = join(SDK_DIR, relativePath);
  const before = readFileSync(filePath, 'utf8');
  const after = transform(before);
  if (after === before) {
    return;
  }
  changedFiles.push(relativePath);
  if (!dryRun) {
    writeFileSync(filePath, after);
  }
};

const requireMatch = (relativePath, source, pattern, replacement) => {
  if (!pattern.test(source)) {
    throw new Error(`Cannot find version/dependency pattern in ${relativePath}`);
  }
  pattern.lastIndex = 0;
  return source.replace(pattern, replacement);
};

const syncVersions = () => {
  updateTextFile('VERSION', (source) => (source.trim() === version ? source : `${version}\n`));

  updateTextFile('capacitor-adapter/package.json', (source) => {
    const pkg = JSON.parse(source);
    pkg.version = version;
    return `${JSON.stringify(pkg, null, 2)}\n`;
  });

  updateTextFile('capacitor-adapter/package-lock.json', (source) => {
    const lock = JSON.parse(source);
    lock.version = version;
    if (lock.packages && lock.packages['']) {
      lock.packages[''].version = version;
    }
    return `${JSON.stringify(lock, null, 2)}\n`;
  });

  updateTextFile('capacitor-adapter/Package.swift', (source) =>
    requireMatch(
      'capacitor-adapter/Package.swift',
      source,
      /(\.package\(url: "https:\/\/github\.com\/zintro-space\/zintro-sdk\.git", from: ")[^"]+("\))/,
      `$1${version}$2`,
    ),
  );

  updateTextFile('capacitor-adapter/android/build.gradle', (source) =>
    requireMatch(
      'capacitor-adapter/android/build.gradle',
      source,
      /(space\.zintro:zintro-widget:)[0-9][^'"\s]*/,
      `$1${version}`,
    ),
  );

  updateTextFile('android/zintro-widget/build.gradle.kts', (source) =>
    requireMatch(
      'android/zintro-widget/build.gradle.kts',
      source,
      /(^version = ")[^"]+(")/m,
      `$1${version}$2`,
    ),
  );

  for (const podspec of ['ZintroWidgetCore.podspec', 'ZintroWidgetKit.podspec']) {
    updateTextFile(podspec, (source) =>
      requireMatch(podspec, source, /(s\.version\s*=\s*')[^']+(')/, `$1${version}$2`),
    );
  }

  updateTextFile('flutter/zintro_widget/pubspec.yaml', (source) =>
    requireMatch('flutter/zintro_widget/pubspec.yaml', source, /^version:\s*.+$/m, `version: ${version}`),
  );

  updateTextFile('flutter/zintro_widget/ios/zintro_widget/Package.swift', (source) =>
    requireMatch(
      'flutter/zintro_widget/ios/zintro_widget/Package.swift',
      source,
      /(\.package\(url: "https:\/\/github\.com\/zintro-space\/zintro-sdk\.git", from: ")[^"]+(")\)/,
      `$1${version}$2)`,
    ),
  );

  updateTextFile('flutter/zintro_widget/ios/zintro_widget.podspec', (source) => {
    const next = requireMatch(
      'flutter/zintro_widget/ios/zintro_widget.podspec',
      source,
      /(s\.version\s*=\s*')[^']+(')/,
      `$1${version}$2`,
    );
    return requireMatch(
      'flutter/zintro_widget/ios/zintro_widget.podspec',
      next,
      /(s\.dependency 'ZintroWidgetKit', ')[^']+(')/,
      `$1${version}$2`,
    );
  });

  const flutterAndroid = 'flutter/zintro_widget/android/build.gradle.kts';
  updateTextFile(flutterAndroid, (source) => {
    let next = requireMatch(flutterAndroid, source, /(^version\s*=\s*")[^"]+(")/m, `$1${version}$2`);
    next = requireMatch(
      flutterAndroid,
      next,
      /(space\.zintro:zintro-widget:)[0-9][^'"\s]*/,
      `$1${version}`,
    );
    return next;
  });
};

const commandExists = (command) => {
  const result = spawnSync(command, ['--version'], { stdio: 'ignore' });
  return result.status === 0;
};

const capture = (command, commandArgs, options = {}) => {
  const result = spawnSync(command, commandArgs, {
    cwd: options.cwd ?? SDK_DIR,
    encoding: 'utf8',
    env: { ...process.env, ...(options.env ?? {}) },
  });
  return {
    ok: result.status === 0,
    output: `${result.stdout ?? ''}${result.stderr ?? ''}`.trim(),
  };
};

const printCommand = (command, commandArgs, cwd) => {
  const location = cwd ? ` (in ${rel(cwd)})` : '';
  console.log(`$ ${command} ${commandArgs.join(' ')}${location}`);
};

const run = (command, commandArgs, options = {}) => {
  const cwd = options.cwd ?? SDK_DIR;
  printCommand(command, commandArgs, cwd);
  if (dryRun) {
    return;
  }
  const result = spawnSync(command, commandArgs, {
    cwd,
    env: { ...process.env, ...(options.env ?? {}) },
    stdio: 'inherit',
  });
  if (result.status !== 0) {
    console.error(`\nCommand failed (${result.status}): ${command} ${commandArgs.join(' ')}`);
    process.exit(1);
  }
};

const javaHome = () => {
  if (process.env.JAVA_HOME) {
    return process.env.JAVA_HOME;
  }
  const bundled = '/Applications/Android Studio.app/Contents/jbr/Contents/Home';
  return existsSync(bundled) ? bundled : null;
};

const mavenEnv = () => {
  const home = javaHome();
  return {
    ...(home ? { JAVA_HOME: home } : {}),
    MAVEN_CENTRAL_USERNAME: process.env.MAVEN_CENTRAL_USERNAME,
    MAVEN_CENTRAL_PASSWORD: process.env.MAVEN_CENTRAL_PASSWORD,
    MAVEN_SIGNING_KEY: process.env.MAVEN_SIGNING_KEY?.replaceAll('\\n', '\n'),
    MAVEN_SIGNING_PASSWORD: process.env.MAVEN_SIGNING_PASSWORD,
    MAVEN_RELEASE_URL: process.env.MAVEN_RELEASE_URL,
  };
};

const centralCredentials = () => {
  const username = process.env.MAVEN_CENTRAL_USERNAME ?? '';
  const password = process.env.MAVEN_CENTRAL_PASSWORD ?? '';
  if (username === '' || password === '') {
    throw new Error(
      'Missing Maven Central credentials. Set MAVEN_CENTRAL_USERNAME and MAVEN_CENTRAL_PASSWORD.',
    );
  }
  const encoded = Buffer.from(`${username}:${password}`).toString('base64');
  return {
    bearer: `Bearer ${encoded}`,
    basic: `Basic ${encoded}`,
  };
};

const centralRequest = async (
  label,
  url,
  { method = 'GET', headers = {}, timeoutMs = CENTRAL_REQUEST_TIMEOUT_MS } = {},
) => {
  console.log(`$ ${method} ${url}`);
  const response = await fetch(url, {
    method,
    headers,
    signal: AbortSignal.timeout(timeoutMs),
  });
  const body = await response.text();
  if (!response.ok) {
    const detail = body.trim() === '' ? '<empty response>' : body.trim().slice(0, 400);
    throw new Error(`${label} failed (${response.status}): ${detail}`);
  }
  return body;
};

const listCentralDeployments = async (credentials) => {
  const body = await centralRequest(
    'list Central Portal deployments',
    `${CENTRAL_PORTAL_API}/api/v1/publisher/deployments?page=0&size=100`,
    {
      headers: { Authorization: credentials.basic, Accept: 'application/json' },
    },
  );
  const parsed = JSON.parse(body);
  return Array.isArray(parsed.deployments) ? parsed.deployments : [];
};

const isMatchingDeployment = (deployment, releaseVersion) => {
  const purl = `pkg:maven/${MAVEN_NAMESPACE}/${MAVEN_ARTIFACT}@${releaseVersion}`;
  const components = Array.isArray(deployment.deploymentComponents)
    ? deployment.deploymentComponents
    : [];
  return (
    deployment.namespace === MAVEN_NAMESPACE &&
    deployment.deploymentState === 'VALIDATED' &&
    components.some(
      (component) =>
        typeof component?.purl === 'string' && component.purl.startsWith(purl),
    )
  );
};

const waitForCentralDeployment = async (
  credentials,
  releaseVersion,
  deadline = Date.now() + CENTRAL_DEPLOYMENT_WAIT_MS,
) => {
  const deployments = await listCentralDeployments(credentials);
  const matches = deployments.filter((deployment) =>
    isMatchingDeployment(deployment, releaseVersion),
  );
  if (matches.length > 0) {
    return matches.reduce((latest, current) =>
      String(current.createTimestamp ?? '') > String(latest.createTimestamp ?? '')
        ? current
        : latest,
    );
  }
  if (Date.now() >= deadline) {
    throw new Error(
      `Timed out waiting for a VALIDATED Central Portal deployment of ${MAVEN_COORDINATES}:${releaseVersion}`,
    );
  }
  await new Promise((resolveTimer) => setTimeout(resolveTimer, CENTRAL_DEPLOYMENT_POLL_MS));
  return waitForCentralDeployment(credentials, releaseVersion, deadline);
};

const publishAndroidDeployment = async (releaseVersion) => {
  const credentials = centralCredentials();
  console.log('   Transferring the staging repository to the Central Portal...');
  await centralRequest(
    'transfer staged repository',
    `${CENTRAL_STAGING_API}/manual/upload/defaultRepository/${encodeURIComponent(MAVEN_NAMESPACE)}`,
    {
      method: 'POST',
      headers: { Authorization: credentials.bearer, Accept: 'application/json' },
      timeoutMs: CENTRAL_TRANSFER_TIMEOUT_MS,
    },
  );
  const deployment = await waitForCentralDeployment(credentials, releaseVersion);
  console.log(`   Publishing deployment ${deployment.deploymentId}...`);
  await centralRequest(
    'publish deployment',
    `${CENTRAL_PORTAL_API}/api/v1/publisher/deployment/${encodeURIComponent(deployment.deploymentId)}`,
    {
      method: 'POST',
      headers: { Authorization: credentials.bearer, Accept: 'application/json' },
    },
  );
  console.log('   Central Portal deployment is PUBLISHING.');
  console.log('   Maven Central propagation usually takes about 15 minutes.');
  console.log(`   Track it at ${LINKS.mavenDeployments}`);
};

console.log(
  `zintro-sdk release: v${version}${autoBumped ? ` (auto next from v${currentVersion})` : ''}${dryRun ? ' (dry run)' : ''}`,
);
console.log(`Targets: ${selected.join(', ')}${skipGit ? ' (git skipped)' : ''}`);

// --- Preflight -------------------------------------------------------------

const git = (gitArgs) => capture('git', ['-C', SDK_DIR, ...gitArgs]);
const tag = `v${version}`;
const gitEnabled = !skipGit;

if (gitEnabled) {
  const inside = git(['rev-parse', '--is-inside-work-tree']);
  if (!inside.ok) {
    problems.push(
      `zintro-sdk is not a git repository. Initialize it, commit, and push to ${REPO_HTTPS}.`,
    );
  } else {
    if (!dryRun) {
      const status = git(['status', '--porcelain']);
      if (status.output !== '') {
        problems.push(
          `zintro-sdk has uncommitted changes. Commit or stash them, and commit any version bump before releasing.\n` +
            `  git -C ${SDK_DIR} status`,
        );
      }
    }
    const origin = git(['remote', 'get-url', 'origin']);
    if (!origin.ok) {
      problems.push(
        `No git remote 'origin' in zintro-sdk. Create the public repo at ${LINKS.githubRepo} then run:\n` +
          `  git -C ${SDK_DIR} remote add origin ${REPO_URL}`,
      );
    } else if (!/zintro-space\/zintro-sdk(?:\.git)?$/i.test(origin.output.trim())) {
      problems.push(
        `origin is ${origin.output.trim()}, but Package.swift and docs point at ${REPO_HTTPS}.\n` +
          `  Set origin to ${REPO_URL} or fork/update the source URLs before publishing.`,
      );
    }
    const existingTag = git(['rev-parse', '-q', '--verify', `refs/tags/${tag}`]);
    if (existingTag.ok) {
      problems.push(
        `Git tag ${tag} already exists. Use a new version or omit --version to auto-advance: npm run d:sdk -- --version <next>`,
      );
    }
  }
}

if (selected.includes('android')) {
  if (!javaHome() && !commandExists('java')) {
    problems.push(
      `Java 17+ not found. Install Android Studio or a JDK and set JAVA_HOME (gradle wrapper is at android/gradlew).`,
    );
  }
  const missingMaven = [
    'MAVEN_CENTRAL_USERNAME',
    'MAVEN_CENTRAL_PASSWORD',
    'MAVEN_SIGNING_KEY',
    'MAVEN_SIGNING_PASSWORD',
  ].filter((name) => !process.env[name]);
  if (missingMaven.length > 0) {
    problems.push(
      `Missing Maven Central environment: ${missingMaven.join(', ')}.\n` +
        `  Create a Central Portal account/token (${LINKS.mavenAccount}), verify the namespace '${MAVEN_NAMESPACE}' (${LINKS.mavenNamespaces}), and a GPG key (${LINKS.mavenGpg}).`,
    );
  }
}

if (selected.includes('npm')) {
  if (!commandExists('npm')) {
    problems.push('npm CLI not found.');
  } else if (!dryRun) {
    const whoami = capture('npm', ['whoami'], { cwd: join(SDK_DIR, 'capacitor-adapter') });
    if (!whoami.ok) {
      problems.push(
        `npm is not authenticated. Run 'npm login' or create a token at ${LINKS.npmTokens}`,
      );
    } else {
      console.log(`npm authenticated as ${whoami.output}`);
    }
  }
  if (!existsSync(join(SDK_DIR, 'capacitor-adapter', 'node_modules'))) {
    console.log('capacitor-adapter node_modules missing; will run npm ci before build.');
  }
}

if (selected.includes('flutter')) {
  if (!commandExists('flutter') && !commandExists('dart')) {
    problems.push(
      `Flutter/Dart CLI not found. Install Flutter (${LINKS.flutterInstall}) and authenticate for pub.dev (${LINKS.pubdevPublishing}).`,
    );
  } else if (!dryRun) {
    console.log(
      `pub.dev publish will use the local Dart/Flutter login. If it fails, sign in and check the publisher at ${LINKS.pubdevPublishers}.`,
    );
  }
}

if (problems.length > 0 && !dryRun) {
  console.error('\nPreflight failed:');
  for (const problem of problems) {
    console.error(`- ${problem}`);
  }
  const accountLines = [
    `GitHub repo:       ${LINKS.githubRepo}`,
    `npm account/token: ${LINKS.npmTokens} (org @zintro-space: ${LINKS.npmOrg})`,
    `Maven Central:     ${LINKS.mavenCentral} (namespace: ${LINKS.mavenNamespaces})`,
    `Maven signing key: ${LINKS.mavenGpg}`,
    `pub.dev publishers:${LINKS.pubdevPublishers}`,
  ];
  console.error(`\nAccount setup links:\n${accountLines.map((line) => `  ${line}`).join('\n')}`);
  process.exit(1);
}

if (dryRun && problems.length > 0) {
  console.log('\nDry-run notes (would fail on a real run):');
  for (const problem of problems) {
    console.log(`- ${problem.split('\n')[0]}`);
  }
}

syncVersions();

if (changedFiles.length > 0) {
  console.log(`Version ${version} will update: ${changedFiles.join(', ')}`);
}

// --- Git release commit + tag + push --------------------------------------

if (gitEnabled) {
  if (!dryRun && changedFiles.length > 0) {
    run('git', ['-C', SDK_DIR, 'add', '-A']);
    run('git', ['-C', SDK_DIR, 'commit', '-m', `Release ${tag}`]);
  }
  run('git', ['-C', SDK_DIR, 'tag', '-a', tag, '-m', `zintro-sdk ${tag}`]);
  run('git', ['-C', SDK_DIR, 'push', 'origin', 'HEAD']);
  run('git', ['-C', SDK_DIR, 'push', 'origin', tag]);
}

// --- Publish in dependency order ------------------------------------------

if (selected.includes('ios')) {
  console.log('\n==> iOS: Swift Package Manager (Git tag; CocoaPods Trunk is read-only)');
  console.log(`   .package(url: "${REPO_URL}", from: "${version}")`);
  console.log('   Podspecs remain in the repository for local Podfile installs only.');
}

if (selected.includes('android')) {
  console.log(`\n==> Android: Maven Central (${MAVEN_COORDINATES})`);
  const env = mavenEnv();
  if (!dryRun && !env.MAVEN_CENTRAL_USERNAME) {
    env.MAVEN_CENTRAL_USERNAME = '';
  }
  run(process.platform === 'win32' ? 'gradlew.bat' : './gradlew', [
    ':zintro-widget:publish',
    '--no-daemon',
  ], {
    cwd: join(SDK_DIR, 'android'),
    env,
  });
  if (dryRun) {
    console.log(
      `$ POST ${CENTRAL_STAGING_API}/manual/upload/defaultRepository/${MAVEN_NAMESPACE}`,
    );
    console.log(
      `$ POST ${CENTRAL_PORTAL_API}/api/v1/publisher/deployment/<deployment-id>`,
    );
  } else {
    try {
      await publishAndroidDeployment(version);
    } catch (error) {
      console.error(
        `\nCentral Portal publish failed: ${error instanceof Error ? error.message : String(error)}`,
      );
      process.exit(1);
    }
  }
}

if (selected.includes('npm')) {
  console.log('\n==> Capacitor: npm (@zintro-space/capacitor-widget)');
  const adapterDir = join(SDK_DIR, 'capacitor-adapter');
  if (!existsSync(join(adapterDir, 'node_modules'))) {
    run('npm', ['ci'], { cwd: adapterDir });
  }
  run('npm', ['run', 'build'], { cwd: adapterDir });
  run('npm', ['publish', '--access', 'public'], { cwd: adapterDir });
}

if (selected.includes('flutter')) {
  console.log('\n==> Flutter: pub.dev (zintro_widget)');
  const flutterDir = join(SDK_DIR, 'flutter', 'zintro_widget');
  if (commandExists('flutter')) {
    run('flutter', ['pub', 'publish', '--force'], { cwd: flutterDir });
  } else {
    run('dart', ['pub', 'publish', '--force'], { cwd: flutterDir });
  }
}

if (dryRun) {
  console.log('\nDry run complete. No files, git refs, or packages were published.');
} else {
  console.log(`\nzintro-sdk v${version} release complete (${selected.join(', ')}).`);
  console.log(`Docs:   https://doc.zintro.space/widget-sdk`);
  if (selected.includes('ios')) {
    console.log(`SPM:    ${REPO_HTTPS} (tag v${version})`);
  }
  if (selected.includes('android')) {
    console.log(`Maven:  ${MAVEN_COORDINATES}:${version} (PUBLISHING; track ${LINKS.mavenDeployments})`);
  }
  if (selected.includes('npm')) {
    console.log(`npm:    https://www.npmjs.com/package/@zintro-space/capacitor-widget`);
  }
  if (selected.includes('flutter')) {
    console.log(`pub.dev: https://pub.dev/packages/zintro_widget`);
  }
}
