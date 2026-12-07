/**
 * The data for the user guide's screenshots (store/tool/guide_shots_test.dart): the web guide capture's throwaway
 * stack (scripts/docs/stack.ts in the main repo — its own temporary database, a clean environment, no keys) seeded with
 * the same invented demo accounts (scripts/docs/seed.ts, Free and Pro, Arabic and English). Writes <out.json> (API
 * address, accounts, demo record ids, each topic's page) and keeps the stack running until <stop-file> exists, then
 * stops it and deletes its database. Run from the main repo (its tsx and node_modules):
 *   cd <main repo> && npx tsx "<app>/store/tool/guide_stack.mts" <out.json> <stop-file>
 */
import { existsSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const [out, stopFile] = process.argv.slice(2);
if (!out || !stopFile) throw new Error('usage: guide_stack.mts <out.json> <stop-file>');
const repo = process.cwd();
const load = (p: string) => import(pathToFileURL(join(repo, p)).href);
const { GUIDE_TOPICS } = await load('apps/web/src/features/guide/registry.ts');
const { seedDemo } = await load('scripts/docs/seed.ts');
const { launchBrowser, startStack } = await load('scripts/docs/stack.ts');

const API_PORT = 4282;
const WEB_PORT = 5282;
const PASSWORD = 'demo-guide-pass-1';

const stack = await startStack({ apiPort: API_PORT, webPort: WEB_PORT, label: 'app-guide' });
try {
  const browser = await launchBrowser();
  const accounts: Record<string, { email: string; ids: Record<string, number | undefined> }> = {};
  for (const lang of ['ar', 'en'] as const) {
    for (const pro of [false, true]) {
      const ctx = await browser.newContext({ locale: lang === 'ar' ? 'ar-EG' : 'en-GB', timezoneId: 'Africa/Cairo' });
      const page = await ctx.newPage();
      // A static file on the same origin: no app logic that could navigate away while the seed runs.
      await page.goto(`${stack.base}/favicon.svg`, { waitUntil: 'load' });
      const { ids, problems } = await seedDemo(page, lang, PASSWORD, { pro });
      for (const p of problems) console.warn(`seed ${lang}${pro ? ' pro' : ''}: ${p}`);
      accounts[`${lang}${pro ? '-pro' : ''}`] = { email: `guide.demo${pro ? '.pro' : ''}.${lang}@example.com`, ids: { ...ids } };
      await ctx.close();
    }
  }
  await browser.close();
  const topics = GUIDE_TOPICS.map((t: { id: string; shot: { path: string; pro?: boolean; signedOut?: boolean; freshAccount?: boolean } }) => ({
    id: t.id,
    path: t.shot.path,
    pro: !!t.shot.pro,
    signedOut: !!t.shot.signedOut,
    freshAccount: !!t.shot.freshAccount,
  }));
  writeFileSync(out, JSON.stringify({ api: `http://127.0.0.1:${API_PORT}`, password: PASSWORD, accounts, topics }, null, 2));
  console.log('READY');
  while (!existsSync(stopFile)) await new Promise((r) => setTimeout(r, 1000));
} finally {
  await stack.stop();
  console.log('STOPPED');
}
