import { Injectable, NotFoundException, BadRequestException, UnauthorizedException } from '@nestjs/common';
import { ResearchStatus, UserType } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { CreateEntrustedResearchDto } from './dto/create-entrusted-research.dto';
import { NotificationService } from '../notification/notification.service';
import { assertAccountVerified } from '../users/account-verification';

// Catégories verrouillées ("Bientôt disponible") — même liste que patrimoine-next/src/data/lockedCategories.ts.
const LOCKED_RESEARCH_CATEGORIES = ['HOTELIER', 'HEBERGEMENT'];

const RESEARCH_PUBLIC_USER_SELECT = {
  id: true, firstName: true, lastName: true, companyName: true, companyNameAr: true, companyNameEn: true,
  imageUrl: true, agencyLogoUrl: true, userType: true,
} as const;

@Injectable()
export class EntrustedResearchService {
  constructor(
    private prisma: PrismaService,
    private notificationService: NotificationService,
  ) {}

  async create(createDto: CreateEntrustedResearchDto) {
    // Un compte connecté non validé (ou en attente de revalidation de son profil) ne peut pas publier.
    if (createDto.userId) await assertAccountVerified(this.prisma, Number(createDto.userId));
    if (createDto.realEstateType && LOCKED_RESEARCH_CATEGORIES.includes(createDto.realEstateType)) {
      throw new BadRequestException('Cette catégorie est momentanément indisponible.');
    }
    // Une recherche confiée est créée EN ATTENTE (status PENDING par défaut) : elle n'apparaît dans
    // /demandes qu'après validation par l'administration (08/11/2026), comme une annonce.
    const research = await this.prisma.entrustedResearch.create({
      data: {
        ...createDto,
        installationDate: new Date(createDto.installationDate),
      },
    });

    // Prévient l'administration qu'une recherche attend sa validation (best-effort).
    try {
      const admins = await this.prisma.user.findMany({ where: { userType: UserType.ADMIN }, select: { id: true } });
      for (const a of admins) {
        await this.notificationService.create(
          a.id,
          'RESEARCH_PENDING',
          'Nouvelle recherche confiée à valider',
          (research.title || research.comment || '').slice(0, 140),
          '/admin/researches',
        );
      }
    } catch { /* best-effort */ }

    return research;
  }

  // Notifie les propriétaires d'annonces validées qui correspondent (même transaction, et même
  // wilaya si précisée) — appelée À LA VALIDATION de la recherche (avant le 08/11/2026 : à la
  // création), best-effort. Simplification assumée : le rapprochement se fait sur transaction +
  // ville, pas sur la catégorie précise de bien (mapping propertyType -> catégorie côté front seulement).
  private async notifyMatchingOwners(research: { transaction: any; userId: number | null; cityId: number | null; comment: string | null }) {
    try {
      const candidates = await this.prisma.announce.findMany({
        where: {
          status: 'VALIDATED',
          type: research.transaction,
          userId: research.userId ? { not: research.userId } : undefined,
          ...(research.cityId
            ? { property: { address: { town: { cityId: research.cityId } } } }
            : {}),
        },
        select: { userId: true },
        distinct: ['userId'],
        take: 25,
      });
      for (const c of candidates) {
        await this.notificationService.create(
          c.userId,
          'RESEARCH_MATCH',
          'Une nouvelle recherche confiée correspond à vos annonces',
          research.comment?.slice(0, 140),
          '/demandes',
        );
      }
    } catch { /* best-effort */ }
  }

  // --- Administration (/admin/researches) ---

  async assertAdmin(userId: number) {
    const u = await this.prisma.user.findUnique({ where: { id: userId }, select: { userType: true } });
    if (u?.userType !== UserType.ADMIN) throw new UnauthorizedException('Accès réservé à l\'administration.');
  }

  // Liste complète pour l'admin (coordonnées incluses : l'admin doit pouvoir contacter le demandeur).
  async adminList(status?: string) {
    const where = status && (Object.values(ResearchStatus) as string[]).includes(status) ? { status: status as ResearchStatus } : undefined;
    const researches = await this.prisma.entrustedResearch.findMany({
      where,
      include: { user: { select: { ...RESEARCH_PUBLIC_USER_SELECT, email: true, phone: true } } },
      orderBy: { createdAt: 'desc' },
    });
    const enriched = await this.enrich(researches);
    // Admin : plus récentes d'abord par date de dépôt (pas par dernière actualisation).
    return enriched.sort((a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime());
  }

  async adminPendingCount() {
    return { count: await this.prisma.entrustedResearch.count({ where: { status: ResearchStatus.PENDING } }) };
  }

  async adminSetStatus(id: number, status: 'VALIDATED' | 'REJECTED', reason?: string) {
    const existing = await this.prisma.entrustedResearch.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('Demande introuvable');
    const research = await this.prisma.entrustedResearch.update({
      where: { id },
      data: status === 'VALIDATED'
        ? { status: ResearchStatus.VALIDATED, statusReason: null, validatedAt: new Date() }
        : { status: ResearchStatus.REJECTED, statusReason: reason?.trim() || null },
    });
    if (research.userId) {
      try {
        await this.notificationService.create(
          research.userId,
          status === 'VALIDATED' ? 'RESEARCH_VALIDATED' : 'RESEARCH_REJECTED',
          status === 'VALIDATED'
            ? `Votre recherche n°${research.id} a été validée`
            : `Votre recherche n°${research.id} a été refusée`,
          status === 'VALIDATED'
            ? 'Elle est désormais visible dans les demandes en cours.'
            : (research.statusReason || 'Contactez le support pour en connaître la raison.'),
          status === 'VALIDATED' ? `/demandes/${research.id}` : '/profile/researches',
        );
      } catch { /* best-effort */ }
    }
    // Première validation seulement : on prévient les propriétaires d'annonces qui correspondent.
    if (status === 'VALIDATED' && existing.status !== ResearchStatus.VALIDATED) await this.notifyMatchingOwners(research);
    return research;
  }

  // Champs personnels du demandeur : jamais exposés par les routes publiques (liste /demandes, fiche).
  private stripPii<T extends Record<string, any>>(r: T) {
    const { email, phone, address, lastName, ...safe } = r as any;
    return safe;
  }

  async count() {
    return { count: await this.prisma.entrustedResearch.count({ where: { status: ResearchStatus.VALIDATED } }) };
  }

  async findAll(userId?: number) {
    const researches = await this.prisma.entrustedResearch.findMany({
      // Public : uniquement les recherches validées par l'administration ; « mes recherches » : toutes,
      // avec leur statut (en attente / validée / refusée).
      where: userId ? { userId } : { status: ResearchStatus.VALIDATED },
      include: {
        // Mêmes champs publics que l'auteur d'une annonce (cartes /demandes identiques à /announces :
        // photo du particulier ou logo du professionnel) — jamais email/téléphone ici.
        user: {
          select: RESEARCH_PUBLIC_USER_SELECT,
        },
      },
      orderBy: { createdAt: 'desc' },
    });
    const enriched = await this.enrich(researches);
    // Liste publique : sans coordonnées personnelles. Le demandeur voit tout dans « mes recherches ».
    return userId ? enriched : enriched.map((r) => this.stripPii(r));
  }

  async findOnePublic(id: number) {
    const research = await this.prisma.entrustedResearch.findUnique({
      where: { id },
      include: { user: { select: RESEARCH_PUBLIC_USER_SELECT } },
    });
    // Une recherche non validée n'est pas publique.
    if (!research || research.status !== ResearchStatus.VALIDATED) throw new NotFoundException('Demande introuvable');
    const [enriched] = await this.enrich([research]);
    return { ...this.stripPii(enriched), ownerId: research.userId };
  }

  // Adresse e-mail du demandeur, réservée aux utilisateurs connectés (action « Envoyer un mail »).
  async getContactEmail(id: number) {
    const r = await this.prisma.entrustedResearch.findUnique({
      where: { id },
      select: { email: true, user: { select: { email: true } } },
    });
    if (!r) throw new NotFoundException('Demande introuvable');
    return { email: r.email || r.user?.email || null };
  }

  // « Demander le contact » : prévient le demandeur par message + notification, sans révéler ses coordonnées.
  async requestContact(senderId: number, id: number) {
    const r = await this.prisma.entrustedResearch.findUnique({ where: { id }, select: { userId: true } });
    if (!r) throw new NotFoundException('Demande introuvable');
    if (!r.userId) throw new BadRequestException("Le demandeur n'a pas de compte : contactez-le par mail");
    if (r.userId === senderId) throw new BadRequestException('Ceci est votre propre demande');
    const sender = await this.prisma.user.findUnique({
      where: { id: senderId },
      select: { firstName: true, lastName: true, companyName: true, phone: true },
    });
    const who = sender?.companyName || [sender?.firstName, sender?.lastName].filter(Boolean).join(' ') || 'Un utilisateur';
    const content = `${who} souhaite obtenir vos coordonnées au sujet de votre recherche n°${id}.${sender?.phone ? ` Vous pouvez le joindre au ${sender.phone}.` : ''}`;
    await this.prisma.message.create({ data: { senderId, receiverId: r.userId, content } });
    try {
      await this.notificationService.create(r.userId, 'MESSAGE', 'Demande de contact pour votre recherche', content.slice(0, 140), '/profile/messages');
    } catch {}
    return { success: true };
  }

  private async enrich(researches: any[]) {
    const cityIds = [...new Set(researches.map((r) => r.cityId).filter((id): id is number => !!id))];
    const cities = cityIds.length
      ? await this.prisma.city.findMany({ where: { id: { in: cityIds } } })
      : [];
    const cityMap = new Map(cities.map((c) => [c.id, c.nameFr]));

    const townIdsByResearch = new Map<number, number[]>();
    const allTownIds = new Set<number>();
    for (const r of researches) {
      if (!r.towns) continue;
      try {
        const parsed: unknown[] = JSON.parse(r.towns);
        const ids = [...new Set(parsed.map((id) => Number(id)).filter((id) => !isNaN(id)))];
        townIdsByResearch.set(r.id, ids);
        ids.forEach((id) => allTownIds.add(id));
      } catch {}
    }
    const towns = allTownIds.size
      ? await this.prisma.town.findMany({ where: { id: { in: [...allTownIds] } } })
      : [];
    const townMap = new Map(towns.map((t) => [t.id, t.nameFr]));

    // Tri par dernière activité : une recherche actualisée avec des points remonte en tête.
    const activity = (r: { refreshDate: Date | null; createdAt: Date }) => (r.refreshDate ?? r.createdAt).getTime();
    researches.sort((a, b) => activity(b) - activity(a));

    return researches.map((r) => ({
      ...r,
      lastActivityAt: r.refreshDate ?? r.createdAt,
      cityName: r.cityId ? cityMap.get(r.cityId) || null : null,
      townNames: (townIdsByResearch.get(r.id) || []).map((id) => townMap.get(id)).filter(Boolean),
    }));
  }
}
