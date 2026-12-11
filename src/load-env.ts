/**
 * Charge le fichier `.env` à la racine de l'API dans `process.env`, avant tout autre module.
 * Doit rester le tout premier import de `main.ts` : les modules (ex. AuthModule) lisent
 * leurs variables au moment où ils sont importés.
 * Les variables déjà définies dans l'environnement du serveur ne sont pas écrasées.
 */
import { existsSync } from 'fs';
import { join } from 'path';

const envPath = join(process.cwd(), '.env');
if (existsSync(envPath)) {
  try {
    process.loadEnvFile(envPath);
  } catch (err) {
    console.warn(`Impossible de lire ${envPath} :`, err);
  }
}
