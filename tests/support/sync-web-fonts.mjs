import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const projectRoot = path.resolve(__dirname, '../..');
const webAssetsRoot = path.join(projectRoot, 'build', 'web', 'assets');

function resolveFlutterRoot() {
  if (process.env.FLUTTER_ROOT) {
    return process.env.FLUTTER_ROOT;
  }
  const candidates = process.platform === 'win32'
    ? ['C:/flutter', path.join(os.homedir(), 'flutter')]
    : ['/opt/flutter', path.join(os.homedir(), 'flutter')];
  return candidates.find((candidate) => fs.existsSync(candidate)) ?? '';
}

function resolvePubCache() {
  if (process.env.PUB_CACHE) {
    return process.env.PUB_CACHE;
  }
  if (process.platform === 'win32') {
    const base = process.env.LOCALAPPDATA?.trim() || path.join(os.homedir(), 'AppData', 'Local');
    return path.join(base, 'Pub', 'Cache');
  }
  return path.join(os.homedir(), '.pub-cache');
}

const flutterRoot = resolveFlutterRoot();
const pubCache = resolvePubCache();

const fontCopies = [
  ...(flutterRoot
    ? [
        {
          src: path.join(
            flutterRoot,
            'bin',
            'cache',
            'artifacts',
            'material_fonts',
            'MaterialIcons-Regular.otf',
          ),
          dest: path.join(webAssetsRoot, 'fonts', 'MaterialIcons-Regular.otf'),
        },
      ]
    : []),
  {
    src: path.join(
      pubCache,
      'hosted',
      'pub.dev',
      'cupertino_icons-1.0.9',
      'assets',
      'CupertinoIcons.ttf',
    ),
    dest: path.join(webAssetsRoot, 'packages', 'cupertino_icons', 'assets', 'CupertinoIcons.ttf'),
  },
];

for (const { src, dest } of fontCopies) {
  if (!fs.existsSync(src)) {
    console.warn(`Font source not found: ${src}`);
    continue;
  }
  fs.mkdirSync(path.dirname(dest), { recursive: true });
  fs.copyFileSync(src, dest);
  console.log(`Copied ${path.basename(dest)} -> ${path.relative(projectRoot, dest)}`);
}
