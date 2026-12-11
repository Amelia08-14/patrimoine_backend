const DEV_FALLBACK_SECRET = 'dev-only-jwt-secret-ne-pas-utiliser-en-prod';

/**
 * Clé de signature des JWT, lue dans la variable d'environnement `JWT_SECRET`.
 * En production (`NODE_ENV=production`), l'API refuse de démarrer sans elle.
 */
export function getJwtSecret(): string {
  const secret = process.env.JWT_SECRET?.trim();
  if (secret) return secret;
  if (process.env.NODE_ENV === 'production') {
    throw new Error('JWT_SECRET manquant : définissez-le dans le .env de l\'API.');
  }
  return DEV_FALLBACK_SECRET;
}
