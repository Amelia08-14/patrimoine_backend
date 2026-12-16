#!/usr/bin/env node
/*
 * Recompresse les photos d'annonces déjà enregistrées (table `image`).
 *
 * Pour chaque photo de plus de MIN_KB Ko : redimensionnement à 1920 px max, conversion
 * en WebP, mise à jour de l'URL en base, puis déplacement de l'original dans le dossier
 * de sauvegarde, avec une copie JSON des URL d'origine (rien n'est perdu).
 *
 * Usage (depuis le dossier du backend, avec le .env chargé) :
 *   node scripts/recompress-uploads.js                      # simulation : n'écrit rien
 *   node scripts/recompress-uploads.js --apply --backup-dir /var/backups/patrimoine/originaux
 */
require('../dist/src/load-env');
const fs = require('fs');
const path = require('path');
const sharp = require('sharp');
const { PrismaClient } = require('@prisma/client');

const args = process.argv.slice(2);
const APPLY = args.includes('--apply');
const backupIdx = args.indexOf('--backup-dir');
const BACKUP_DIR = backupIdx >= 0 ? args[backupIdx + 1] : null;
const MIN_KB = 300;
const MAX_SIDE = 1920;
const QUALITY = 80;
const ROOT = process.cwd();

if (APPLY && !BACKUP_DIR) {
  console.error('--apply demande --backup-dir <dossier> pour y ranger les originaux.');
  process.exit(1);
}

sharp.cache(false);
sharp.concurrency(2);

const fmt = (b) => (b / 1024 / 1024).toFixed(1) + ' Mo';

function toRelative(url) {
  if (!url) return null;
  let u = url.trim();
  const i = u.indexOf('uploads/');
  if (i < 0) return null;
  u = u.slice(i).split('?')[0];
  return u;
}

async function main() {
  const prisma = new PrismaClient();
  const images = await prisma.image.findMany({ select: { id: true, url: true, contentType: true } });
  let count = 0, before = 0, after = 0, skipped = 0, failed = 0;
  const done = new Map(); // un même fichier peut être référencé par plusieurs lignes

  if (APPLY) {
    fs.mkdirSync(BACKUP_DIR, { recursive: true });
    // Copie des URL actuelles : de quoi tout remettre comme avant si besoin.
    const dump = path.join(BACKUP_DIR, `table-image-${Date.now()}.json`);
    fs.writeFileSync(dump, JSON.stringify(images, null, 1));
    console.log(`URL d'origine sauvegardées dans ${dump}`);
  }

  for (const img of images) {
    const rel = toRelative(img.url);
    if (!rel || /\.(svg|gif)$/i.test(rel)) { skipped++; continue; }
    const abs = path.join(ROOT, rel);

    if (done.has(rel)) {
      const newRel = done.get(rel);
      if (APPLY) await prisma.image.update({ where: { id: img.id }, data: { url: img.url.replace(rel, newRel), contentType: 'image/webp' } });
      continue;
    }

    if (!fs.existsSync(abs)) { skipped++; continue; }
    const size = fs.statSync(abs).size;
    if (size < MIN_KB * 1024) { skipped++; continue; }

    const newRel = rel.replace(/\.[^./]+$/, '') + '.webp';
    const newAbs = path.join(ROOT, newRel);
    const tmp = newAbs + '.tmp';
    try {
      const info = await sharp(abs, { failOn: 'none' })
        .rotate()
        .resize({ width: MAX_SIDE, height: MAX_SIDE, fit: 'inside', withoutEnlargement: true })
        .webp({ quality: QUALITY, effort: 4 })
        .toFile(tmp);

      if (info.size >= size) { fs.unlinkSync(tmp); skipped++; continue; }

      count++; before += size; after += info.size;
      console.log(`${APPLY ? 'OK ' : 'sim'} ${rel}  ${fmt(size)} -> ${fmt(info.size)}`);

      if (!APPLY) { fs.unlinkSync(tmp); done.set(rel, newRel); continue; }

      // 1) original rangé dans la sauvegarde, 2) nouveau fichier en place, 3) base mise à jour
      const backupPath = path.join(BACKUP_DIR, rel);
      fs.mkdirSync(path.dirname(backupPath), { recursive: true });
      fs.copyFileSync(abs, backupPath);
      fs.renameSync(tmp, newAbs);
      await prisma.image.update({ where: { id: img.id }, data: { url: img.url.replace(rel, newRel), contentType: 'image/webp' } });
      if (newAbs !== abs) fs.unlinkSync(abs);
      done.set(rel, newRel);
    } catch (e) {
      failed++;
      try { fs.unlinkSync(tmp); } catch {}
      console.warn(`ERR ${rel} : ${e.message}`);
    }
  }

  console.log('');
  console.log(`${APPLY ? 'Recompressées' : 'À recompresser'} : ${count} photos, ${fmt(before)} -> ${fmt(after)} (gain ${fmt(before - after)})`);
  console.log(`Ignorées (petites, absentes, SVG/GIF ou déjà optimales) : ${skipped}${failed ? `, en erreur : ${failed}` : ''}`);
  if (!APPLY) console.log('Simulation uniquement. Relancer avec --apply --backup-dir <dossier> pour appliquer.');
  await prisma.$disconnect();
}

main().catch((e) => { console.error(e); process.exit(1); });
