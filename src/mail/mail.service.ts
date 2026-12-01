import { Injectable, Logger } from '@nestjs/common';
import * as nodemailer from 'nodemailer';
import type { Transporter } from 'nodemailer';

/**
 * Envoi d'emails via SMTP (variables SMTP_* du .env).
 * Sans SMTP_HOST, les emails sont seulement écrits dans les logs (comportement de développement).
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

  async sendActivation(to: string, firstName: string | null | undefined, activationKey: string): Promise<boolean> {
    const link = `${this.frontendUrl}/auth/activate?key=${encodeURIComponent(activationKey)}`;
    const name = firstName?.trim() || 'Cher client';
    const subject = 'Activation de votre compte Patrimoine Immobilier';
    const text =
      `Bonjour ${name},\n\n` +
      `Merci pour votre inscription. Cliquez sur le lien ci-dessous pour activer votre compte :\n${link}\n\n` +
      `Si vous n'êtes pas à l'origine de cette inscription, ignorez cet email.\n\nPatrimoine Immobilier`;
    const html =
      `<p>Bonjour ${escapeHtml(name)},</p>` +
      `<p>Merci pour votre inscription. Cliquez sur le lien ci-dessous pour activer votre compte :</p>` +
      `<p><a href="${escapeHtml(link)}">Activer mon compte</a></p>` +
      `<p>Si vous n'êtes pas à l'origine de cette inscription, ignorez cet email.</p>` +
      `<p>Patrimoine Immobilier</p>`;
    return this.send(to, subject, text, html);
  }
}

function escapeHtml(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}
