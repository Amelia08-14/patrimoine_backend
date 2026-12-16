import { Injectable, Logger } from '@nestjs/common';
import * as nodemailer from 'nodemailer';
import type { Transporter } from 'nodemailer';
import { escapeHtml, renderEmail } from './mail-layout';

/**
 * Envoi d'emails.
 * - Si BREVO_API_KEY est défini : envoi par l'API HTTPS de Brevo (port 443), utile quand l'hébergeur
 *   bloque les ports SMTP sortants. L'expéditeur est MAIL_FROM (adresse validée dans Brevo).
 * - Sinon : envoi via SMTP (variables SMTP_* du .env).
 * Sans aucun des deux, les emails sont seulement écrits dans les logs (comportement de développement).
 */
@Injectable()
export class MailService {
  private readonly logger = new Logger(MailService.name);
  private transporter: Transporter | null = null;

  private getTransporter(): Transporter | null {
    if (this.transporter) return this.transporter;
    const host = process.env.SMTP_HOST?.trim();
    if (!host) return null;
    const port = Number(process.env.SMTP_PORT) || 465;
    const secure = process.env.SMTP_SECURE ? process.env.SMTP_SECURE === 'true' : port === 465;
    this.transporter = nodemailer.createTransport({
      host,
      port,
      secure,
      auth: process.env.SMTP_USER
        ? { user: process.env.SMTP_USER, pass: process.env.SMTP_PASS ?? '' }
        : undefined,
      // Échouer vite si le serveur SMTP est injoignable (port bloqué, etc.)
      connectionTimeout: 15000,
      greetingTimeout: 15000,
      socketTimeout: 20000,
    });
    return this.transporter;
  }

  get frontendUrl(): string {
    return (process.env.FRONTEND_URL || 'http://localhost:3001').replace(/\/+$/, '');
  }

  /** Envoie un email. Ne lève jamais d'erreur : renvoie false si l'envoi échoue. */
  async send(to: string, subject: string, text: string, html?: string): Promise<boolean> {
    const brevoKey = process.env.BREVO_API_KEY?.trim();
    if (brevoKey) return this.sendWithBrevo(brevoKey, to, subject, text, html);

    const transporter = this.getTransporter();
    if (!transporter) {
      this.logger.warn(`SMTP non configuré, email non envoyé à ${to} : "${subject}"\n${text}`);
      return false;
    }
    try {
      await transporter.sendMail({
        from: process.env.MAIL_FROM || process.env.SMTP_USER,
        to,
        subject,
        text,
        html,
      });
      return true;
    } catch (err) {
      this.logger.error(`Échec d'envoi de l'email "${subject}" à ${to}`, err instanceof Error ? err.stack : String(err));
      return false;
    }
  }

  private async sendWithBrevo(
    apiKey: string,
    to: string,
    subject: string,
    text: string,
    html?: string,
  ): Promise<boolean> {
    const from = parseAddress(process.env.MAIL_FROM || process.env.SMTP_USER || '');
    if (!from.email) {
      this.logger.error(`MAIL_FROM manquant : impossible d'envoyer "${subject}" à ${to} via Brevo`);
      return false;
    }
    try {
      const res = await fetch('https://api.brevo.com/v3/smtp/email', {
        method: 'POST',
        headers: { 'api-key': apiKey, 'content-type': 'application/json', accept: 'application/json' },
        body: JSON.stringify({
          sender: from.name ? { email: from.email, name: from.name } : { email: from.email },
          to: [{ email: to }],
          subject,
          textContent: text,
          ...(html && { htmlContent: html }),
        }),
        signal: AbortSignal.timeout(15000),
      });
      if (!res.ok) {
        const body = await res.text().catch(() => '');
        this.logger.error(`Échec d'envoi Brevo de l'email "${subject}" à ${to} : HTTP ${res.status} ${body}`);
        return false;
      }
      return true;
    } catch (err) {
      this.logger.error(`Échec d'envoi Brevo de l'email "${subject}" à ${to}`, err instanceof Error ? err.stack : String(err));
      return false;
    }
  }

  async sendActivation(to: string, firstName: string | null | undefined, activationKey: string): Promise<boolean> {
    const link = `${this.frontendUrl}/auth/activate?key=${encodeURIComponent(activationKey)}`;
    const name = firstName?.trim() || 'Cher client';
    const subject = 'Activation de votre compte Patrimoine Immobilier';
    const text =
      `Bonjour ${name},\n\n` +
      `Merci pour votre inscription. Cliquez sur le lien ci-dessous pour activer votre compte :\n${link}\n\n` +
      `Si vous n'êtes pas à l'origine de cette inscription, ignorez cet email.\n\nPatrimoine Immobilier`;
    const html = renderEmail(
      {
        preheader: 'Activez votre compte Patrimoine Immobilier en un clic.',
        title: 'Bienvenue sur Patrimoine Immobilier',
        paragraphs: [
          `Bonjour ${escapeHtml(name)},`,
          'Merci pour votre inscription. Pour finaliser la création de votre compte et commencer à publier ou rechercher des biens, il ne reste plus qu\'à confirmer votre adresse email.',
        ],
        button: { label: 'Activer mon compte', url: link },
        notes: ["Si vous n'êtes pas à l'origine de cette inscription, vous pouvez ignorer cet email : aucun compte ne sera activé."],
      },
      this.frontendUrl,
    );
    return this.send(to, subject, text, html);
  }

  /** Compte validé par l'administration : le client peut désormais publier. */
  async sendAccountValidated(to: string, firstName: string | null | undefined, isPro: boolean): Promise<boolean> {
    const name = firstName?.trim() || 'Cher client';
    const link = `${this.frontendUrl}/deposit`;
    const subject = 'Votre compte Patrimoine Immobilier est validé';
    const text =
      `Bonjour ${name},\n\n` +
      `Bonne nouvelle : votre compte${isPro ? ' professionnel' : ''} vient d'être validé par notre équipe. ` +
      `Vous pouvez dès maintenant déposer vos annonces :\n${link}\n\nPatrimoine Immobilier`;
    const html = renderEmail(
      {
        preheader: 'Votre compte est validé : vous pouvez déposer vos annonces.',
        title: 'Votre compte est validé',
        paragraphs: [
          `Bonjour ${escapeHtml(name)},`,
          `Bonne nouvelle : votre compte${isPro ? ' professionnel' : ''} vient d'être validé par notre équipe. Vous pouvez dès maintenant déposer vos annonces et profiter de tous les services de Patrimoine Immobilier.`,
        ],
        button: { label: 'Déposer une annonce', url: link },
      },
      this.frontendUrl,
    );
    return this.send(to, subject, text, html);
  }

  /** Annonce validée ou refusée par l'administration. */
  async sendAnnounceStatus(to: string, firstName: string | null | undefined, reference: string, validated: boolean, announceId: number): Promise<boolean> {
    const name = firstName?.trim() || 'Cher client';
    const link = validated ? `${this.frontendUrl}/announces/${announceId}` : `${this.frontendUrl}/profile/announces`;
    const subject = validated ? `Votre annonce ${reference} est en ligne` : `Votre annonce ${reference} a été refusée`;
    const body = validated
      ? 'Votre annonce a été validée par notre équipe : elle est désormais visible par tous les visiteurs du site.'
      : "Votre annonce n'a pas été validée par notre équipe. Vous pouvez la modifier depuis votre espace ou contacter le support pour en connaître la raison.";
    const text = `Bonjour ${name},\n\n${body}\n${link}\n\nPatrimoine Immobilier`;
    const html = renderEmail(
      {
        preheader: subject,
        title: validated ? 'Votre annonce est en ligne' : 'Votre annonce a été refusée',
        paragraphs: [`Bonjour ${escapeHtml(name)},`, `${escapeHtml(body)} (référence ${escapeHtml(reference)})`],
        button: { label: validated ? "Voir l'annonce" : 'Mes annonces', url: link },
      },
      this.frontendUrl,
    );
    return this.send(to, subject, text, html);
  }
}

/** "Nom <a@b.c>" ou "a@b.c" → { name, email } */
function parseAddress(value: string): { name?: string; email: string } {
  const m = value.match(/^\s*"?([^"<]*?)"?\s*<([^>]+)>\s*$/);
  if (m) return { name: m[1].trim() || undefined, email: m[2].trim() };
  return { email: value.trim() };
}
