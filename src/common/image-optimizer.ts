import { promises as fs } from 'fs';
import { dirname, basename, extname, join } from 'path';
import sharp from 'sharp';

// Taille maximale (plus grand côté) des photos conservées sur le disque.
// 1920 px suffit pour un affichage plein écran, y compris sur les écrans haute densité.
export const IMAGE_MAX_SIDE = 1920;
export const IMAGE_WEBP_QUALITY = 80;

// Formats que l'on sait réencoder sans perte de fonctionnalité (pas de SVG, pas de GIF animé).
const OPTIMIZABLE = /^image\/(jpe?g|png|webp|avif|heic|heif|tiff|bmp)$/i;

sharp.cache(false);
sharp.concurrency(2);

/**
 * Redimensionne et convertit en WebP les photos que multer vient d'écrire sur le disque.
 * Le fichier d'origine est remplacé par sa version .webp, et l'objet `file` est mis à jour
 * (path, filename, mimetype, size) pour que la suite du traitement enregistre la bonne URL.
 * En cas d'échec (format illisible, etc.), le fichier d'origine est conservé tel quel.
 */
export async function optimizeUploadedImages(files: Array<Express.Multer.File> | undefined): Promise<void> {
  if (!files?.length) return;
  for (const file of files) {
    if (!file?.path || !OPTIMIZABLE.test(file.mimetype || '')) continue;
    try {
      await optimizeOne(file);
    } catch (e: any) {
      console.warn(`[images] optimisation ignorée pour ${file.filename} : ${e?.message || e}`);
    }
  }
}

async function optimizeOne(file: Express.Multer.File): Promise<void> {
  const src = file.path;
  const dir = dirname(src);
  const base = basename(src, extname(src));
  const dest = join(dir, `${base}.webp`);
  const tmp = join(dir, `${base}.tmp-${process.pid}.webp`);

  const info = await sharp(src, { failOn: 'none' })
    .rotate() // applique l'orientation EXIF (photos de téléphone)
    .resize({ width: IMAGE_MAX_SIDE, height: IMAGE_MAX_SIDE, fit: 'inside', withoutEnlargement: true })
    .webp({ quality: IMAGE_WEBP_QUALITY, effort: 4 })
    .toFile(tmp);

  // Si la version WebP n'est pas plus légère (image déjà optimisée) et que l'original
  // s'affiche dans tous les navigateurs, on garde l'original.
  if (info.size >= file.size && /^image\/(jpe?g|png|webp)$/i.test(file.mimetype)) {
    await fs.unlink(tmp).catch(() => {});
    return;
  }

  await fs.rename(tmp, dest);
  if (dest !== src) await fs.unlink(src).catch(() => {});

  file.path = dest;
  file.filename = basename(dest);
  file.mimetype = 'image/webp';
  file.size = info.size;
}
