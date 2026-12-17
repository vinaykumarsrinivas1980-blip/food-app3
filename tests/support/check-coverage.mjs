import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const projectRoot = path.resolve(__dirname, '../..');

export function parseLcovSummary(lcovContent) {
  let linesFound = 0;
  let linesHit = 0;

  for (const rawLine of lcovContent.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (line.startsWith('LF:')) {
      linesFound += Number.parseInt(line.slice(3), 10) || 0;
    } else if (line.startsWith('LH:')) {
      linesHit += Number.parseInt(line.slice(3), 10) || 0;
    }
  }

  const coveragePct = linesFound > 0 ? (linesHit / linesFound) * 100 : 0;
  return { linesFound, linesHit, coveragePct };
}

function readCliArg(flag) {
  const index = process.argv.indexOf(flag);
  if (index === -1 || index + 1 >= process.argv.length) {
    return undefined;
  }
  return process.argv[index + 1];
}

const isMain = process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isMain) {
  const lcovPath = path.resolve(
    projectRoot,
    readCliArg('--lcov') ?? 'coverage/lcov.info',
  );
  const minRaw = readCliArg('--min') ?? process.env.MIN_DART_COVERAGE ?? '80';
  const minCoverage = Number.parseFloat(minRaw);

  if (!Number.isFinite(minCoverage) || minCoverage < 0 || minCoverage > 100) {
    console.error(`Invalid minimum coverage threshold: ${minRaw}`);
    process.exit(2);
  }

  if (!fs.existsSync(lcovPath)) {
    console.error(`Coverage file not found: ${lcovPath}`);
    process.exit(1);
  }

  const content = fs.readFileSync(lcovPath, 'utf8');
  const { linesFound, linesHit, coveragePct } = parseLcovSummary(content);

  console.log(
    `Dart line coverage: ${linesHit}/${linesFound} (${coveragePct.toFixed(2)}%) — minimum ${minCoverage.toFixed(2)}%`,
  );

  if (linesFound === 0 || coveragePct < minCoverage) {
    console.error(
      `Coverage gate failed: ${coveragePct.toFixed(2)}% < ${minCoverage.toFixed(2)}%`,
    );
    process.exit(1);
  }
}
