/**
 * Gabarit HTML des emails aux couleurs de Patrimoine Immobilier.
 * Tableaux + styles en ligne pour rester lisible dans Gmail, Outlook et les clients mobiles.
 */

export const BRAND = {
  primary: '#00bfa6',
  primaryDark: '#00908a',
  navy: '#003b4a',
  footer: '#03303c',
  tint: '#e6f8f6',
  text: '#1f2937',
  muted: '#6b7280',
};

export interface EmailLayoutOptions {
  /** Texte d'aperçu affiché dans la boîte de réception (caché dans l'email). */
  preheader: string;
  title: string;
  /** Paragraphes déjà échappés (HTML autorisé). */
  paragraphs: string[];
  button?: { label: string; url: string };
  /** Petits paragraphes sous le bouton (déjà échappés). */
  notes?: string[];
}

export function escapeHtml(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function assetsBaseUrl(): string {
  return (process.env.MAIL_ASSETS_URL || process.env.API_PUBLIC_URL || 'https://api.patrimoine-immobilier.dz').replace(/\/+$/, '');
}

export function renderEmail(opts: EmailLayoutOptions, siteUrl: string): string {
  const logo = `${assetsBaseUrl()}/uploads/branding/logo-email.png`;
  const year = new Date().getFullYear();
  const p = (html: string) =>
    `<p style="margin:0 0 16px;font-size:16px;line-height:1.6;color:${BRAND.text};">${html}</p>`;
  const small = (html: string) =>
    `<p style="margin:0 0 10px;font-size:13px;line-height:1.6;color:${BRAND.muted};">${html}</p>`;

  const button = opts.button
    ? `<table role="presentation" cellpadding="0" cellspacing="0" border="0" align="center" style="margin:28px auto;">
        <tr><td align="center" bgcolor="${BRAND.primary}" style="border-radius:999px;">
          <a href="${escapeHtml(opts.button.url)}" target="_blank"
             style="display:inline-block;padding:14px 34px;font-family:Arial,Helvetica,sans-serif;font-size:16px;font-weight:bold;color:#ffffff;text-decoration:none;border-radius:999px;">
            ${escapeHtml(opts.button.label)}
          </a>
        </td></tr>
      </table>
      ${small(`Si le bouton ne fonctionne pas, copiez ce lien dans votre navigateur :<br><a href="${escapeHtml(opts.button.url)}" style="color:${BRAND.primaryDark};word-break:break-all;">${escapeHtml(opts.button.url)}</a>`)}`
    : '';

  return `<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light">
<title>${escapeHtml(opts.title)}</title>
</head>
<body style="margin:0;padding:0;background:#f3f4f6;">
<div style="display:none;max-height:0;overflow:hidden;opacity:0;">${escapeHtml(opts.preheader)}</div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" bgcolor="#f3f4f6">
  <tr><td align="center" style="padding:32px 12px;">
    <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="max-width:600px;font-family:Arial,Helvetica,sans-serif;">
      <tr><td align="center" bgcolor="#ffffff" style="padding:28px 24px 20px;border-radius:16px 16px 0 0;border-bottom:4px solid ${BRAND.primary};">
        <a href="${escapeHtml(siteUrl)}" target="_blank"><img src="${logo}" width="110" alt="Patrimoine Immobilier" style="display:block;border:0;width:110px;height:auto;"></a>
      </td></tr>
      <tr><td bgcolor="#ffffff" style="padding:36px 36px 28px;">
        <h1 style="margin:0 0 20px;font-size:24px;line-height:1.3;color:${BRAND.navy};font-weight:bold;">${escapeHtml(opts.title)}</h1>
        ${opts.paragraphs.map(p).join('\n')}
        ${button}
        ${(opts.notes || []).map(small).join('\n')}
      </td></tr>
      <tr><td bgcolor="${BRAND.footer}" style="padding:26px 36px;border-radius:0 0 16px 16px;">
        <p style="margin:0 0 6px;font-size:18px;color:#ffffff;"><span style="color:${BRAND.primary};">&#9679;</span> Patrimoine</p>
        <p style="margin:0 0 14px;font-size:13px;line-height:1.6;color:#b6c7cc;">Votre partenaire de confiance pour l'immobilier.</p>
        <p style="margin:0;font-size:12px;line-height:1.6;color:#8aa3aa;">
          <a href="${escapeHtml(siteUrl)}" style="color:${BRAND.primary};text-decoration:none;">patrimoine-immobilier.dz</a>
          &nbsp;·&nbsp; <a href="mailto:contact@patrimoine-immobilier.dz" style="color:#b6c7cc;text-decoration:none;">contact@patrimoine-immobilier.dz</a><br>
          © ${year} Patrimoine Immobilier. Cet email vous a été envoyé suite à une action sur votre compte.
        </p>
      </td></tr>
    </table>
  </td></tr>
</table>
</body>
</html>`;
}
