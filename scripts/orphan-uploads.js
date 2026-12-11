#!/usr/bin/env node
/*
 * Repère les fichiers de `uploads/` qui ne sont plus référencés nulle part en base
 * (annonces, vidéos, profils, documents, publicités, partenaires, pages, etc.).
 *
 * Toutes les colonnes texte de toutes les tables sont lues : un fichier dont le nom
 * n'apparaît dans aucune d'elles est considéré comme inutilisé.
 * Toujours conservés : uploads/branding (logo des emails) et les fichiers de moins de 2 jours.
 *
 * Usage (depuis le dossier du backend) :
 *   node scripts/orphan-uploads.js                         # inventaire seul, ne touche à rien
 *   node scripts/orphan-uploads.js --move <dossier>        # déplace les fichiers inutilisés (réversible)
 * Pour tout remettre : cp -a <dossier>/uploads/. uploads/
 */
require('../dist/src/load-env');
const fs = require('fs');
const path = require('path');
const { PrismaClient } = require('@prisma/client');

const args = process.argv.slice(2);
const moveIdx = args.indexOf('--move');
const MOVE_DIR = moveIdx >= 0 ? args[moveIdx + 1] : null;
if (moveIdx >= 0 && !MOVE_DIR) { console.error('--move demande un dossier.'); process.exit(1); }

const ROOT = process.cwd();
const UPLOADS = path.join(ROOT, 'uploads');
const KEEP_DIRS = ['branding'];
const RECENT_MS = 2 * 24 * 3600 * 1000;
const fmt = (b) => (b / 1024 / 1024).toFixed(1) + ' Mo';

function walk(dir, out = []) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p, out);
    else if (e.isFile()) out.push(p);
  }
  return out;
}

async function allDbText(prisma) {
  const cols = await prisma.$queryRawUnsafe(
    "SELECT TABLE_NAME AS t, COLUMN_NAME AS c FROM information_schema.COLUMNS " +
    "WHERE TABLE_SCHEMA = DATABASE() AND DATA_TYPE IN ('char','varchar','tinytext','text','mediumtext','longtext','json')",
  );
  const byTable = {};
  for (const { t, c } of cols) (byTable[t] ||= []).push(c);
  const chunks = [];
  for (const [t, cs] of Object.entries(byTable)) {
    const sel = cs.map((c) => '`' + c + '`').join(', ');
    const rows = await prisma.$queryRawUnsafe(`SELECT ${sel} FROM \`${t}\``);
    for (const r of rows) for (const v of Object.values(r)) if (v != null) chunks.push(String(v));
  }
  return chunks.join('\n');
}

async function main() {
  const prisma = new PrismaClient();
  const text = await allDbText(prisma);
  await prisma.$disconnect();
  if (text.length < 100) { console.error('Base vide ou illisible : arrêt par sécurité.'); process.exit(1); }

  const now = Date.now();
  const stats = { used: [0, 0], kept: [0, 0], orphan: [0, 0] };
  const byExt = {};
  const orphans = [];

  for (const abs of walk(UPLOADS)) {
    const rel = path.relative(ROOT, abs).split(path.sep).join('/');
    const sub = path.relative(UPLOADS, abs).split(path.sep)[0];
    const st = fs.statSync(abs);
    const name = path.basename(abs);
    let kind;
    if (KEEP_DIRS.includes(sub) || name.startsWith('.') || now - st.mtimeMs < RECENT_MS) kind = 'kept';
    else if (text.includes(name)) kind = 'used';
    else kind = 'orphan';
    stats[kind][0]++; stats[kind][1] += st.size;
    if (kind === 'orphan') {
      orphans.push({ abs, rel, size: st.size });
      const ext = path.extname(name).toLowerCase() || '(sans)';
      byExt[ext] = byExt[ext] || [0, 0];
      byExt[ext][0]++; byExt[ext][1] += st.size;
    }
  }

  console.log(`Utilisés en base      : ${stats.used[0]} fichiers, ${fmt(stats.used[1])}`);
  console.log(`Conservés d'office    : ${stats.kept[0]} fichiers, ${fmt(stats.kept[1])}`);
  console.log(`Inutilisés            : ${stats.orphan[0]} fichiers, ${fmt(stats.orphan[1])}`);
  for (const [ext, [n, s]] of Object.entries(byExt).sort((a, b) => b[1][1] - a[1][1])) {
    console.log(`   ${ext.padEnd(8)} ${String(n).padStart(4)} fichiers  ${fmt(s)}`);
  }

  if (!MOVE_DIR) {
    console.log('\nInventaire uniquement. Relancer avec --move <dossier> pour les mettre de côté.');
    return;
  }

  fs.mkdirSync(MOVE_DIR, { recursive: true });
  const list = path.join(MOVE_DIR, `liste-${now}.txt`);
  fs.writeFileSync(list, orphans.map((o) => o.rel).join('\n') + '\n');
  let moved = 0;
  for (const o of orphans) {
    const dest = path.join(MOVE_DIR, o.rel);
    fs.mkdirSync(path.dirname(dest), { recursive: true });
    try {
      fs.renameSync(o.abs, dest);
    } catch (e) {
      if (e.code !== 'EXDEV') throw e;
      fs.copyFileSync(o.abs, dest);
      fs.unlinkSync(o.abs);
    }
    moved++;
  }
  console.log(`\n${moved} fichiers déplacés dans ${MOVE_DIR} (liste : ${list}).`);
  console.log(`Pour tout remettre : cp -a ${MOVE_DIR}/uploads/. ${UPLOADS}/`);
}

main().catch((e) => { console.error(e); process.exit(1); });
