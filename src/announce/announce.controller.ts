import { Controller, Post, Get, Patch, Put, Delete, Body, Param, UseInterceptors, UploadedFiles, UseGuards, Req, UnauthorizedException, NotFoundException } from '@nestjs/common';
import { AnnounceService } from './announce.service';
import { CreateAnnounceDto } from './dto/create-announce.dto';
import { FileFieldsInterceptor } from '@nestjs/platform-express';
import { diskStorage } from 'multer';
import { extname } from 'path';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { PrismaService } from '../prisma/prisma.service';
import { assertAccountVerified } from '../users/account-verification';
import { optimizeUploadedImages } from '../common/image-optimizer';
import { getJwtSecret } from '../auth/jwt-secret';

@Controller('announces')
export class AnnounceController {
  constructor(
    private readonly announceService: AnnounceService,
    private readonly prisma: PrismaService
  ) {}

  @Get()
  async findAll() {
    return this.announceService.findAll();
  }

  @Get('user/my-announces')
  @UseGuards(JwtAuthGuard)
  async findMyAnnounces(@Req() req: any) {
    return this.announceService.findByUser(req.user.userId);
  }

  @Get('user/:userId')
  async findUserAnnounces(@Param('userId') userId: string) {
    return this.announceService.findByUserPublic(Number(userId));
  }

  // Modification par le propriétaire (repasse en attente de validation)
  @Patch(':id')
  @UseGuards(JwtAuthGuard)
  async updateMine(
    @Req() req: any,
    @Param('id') id: string,
    @Body() body: { title?: string; shortDescription?: string; price?: number; priceUnit?: string; priceType?: string },
  ) {
    await assertAccountVerified(this.prisma, req.user.userId);
    return this.announceService.updateMine(req.user.userId, Number(id), body);
  }

  // Données du formulaire pour modifier une annonce (propriétaire)
  @Get(':id/edit-data')
  @UseGuards(JwtAuthGuard)
  async editData(@Req() req: any, @Param('id') id: string) {
    return this.announceService.getEditData(req.user.userId, Number(id));
  }

  // Modification complète (formulaire de dépôt rouvert) — repasse en attente de validation
  @Put(':id/full')
  @UseGuards(JwtAuthGuard)
  @UseInterceptors(FileFieldsInterceptor([
    { name: 'images', maxCount: 30 },
    { name: 'videos', maxCount: 5 }
  ], {
    storage: diskStorage({
      destination: './uploads',
      filename: (req: any, file: any, callback: any) => {
        const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1e9);
        callback(null, `${file.fieldname}-${uniqueSuffix}${extname(file.originalname)}`);
      },
    }),
    limits: { fileSize: 110 * 1024 * 1024 }, // 110 Mo par fichier (vidéos jusqu'à 100 Mo côté site)
  }))
  async updateFull(
    @Req() req: any,
    @Param('id') id: string,
    @Body() dto: CreateAnnounceDto,
    @UploadedFiles() files: { images?: Array<Express.Multer.File>, videos?: Array<Express.Multer.File> },
  ) {
    await assertAccountVerified(this.prisma, req.user.userId);
    // Photos redimensionnées (1920 px max) et converties en WebP avant enregistrement.
    await optimizeUploadedImages(files?.images);
    const allFiles = [...(files?.images || []), ...(files?.videos || [])];
    return this.announceService.updateFull(req.user.userId, Number(id), dto, allFiles);
  }

  @Delete(':id')
  @UseGuards(JwtAuthGuard)
  async deleteMine(@Req() req: any, @Param('id') id: string) {
    return this.announceService.deleteMine(req.user.userId, Number(id));
  }

  @Get(':id')
  async findOne(@Param('id') id: string) {
    const announce = await this.announceService.findOne(Number(id));
    if (!announce) throw new NotFoundException('Annonce non trouvée');
    return announce;
  }

  // Suivi KPI : incrémenté quand un visiteur clique sur le bouton d'appel de l'annonce
  @Post(':id/call')
  async trackCall(@Param('id') id: string) {
    return this.announceService.incrementCalls(Number(id));
  }

  // Suivi KPI détaillé par canal — repris dans "Mes statistiques" (appels/whatsapp/telegram/
  // viber distingués, email compté à part). Public : aucune connexion requise pour contacter.
  @Post(':id/contact')
  async trackContact(@Param('id') id: string, @Body('channel') channel: string) {
    return this.announceService.trackContactClick(Number(id), channel);
  }

  // Signalement d'une annonce — connecté ou non (reporterId facultatif).
  @Post(':id/report')
  async reportAnnounce(
    @Param('id') id: string,
    @Body() body: { reason: string; message?: string },
    @Req() req: any,
  ) {
    let reporterId: number | undefined;
    const auth = req.headers?.authorization;
    if (auth?.startsWith('Bearer ')) {
      try {
        const jwt = require('jsonwebtoken');
        const payload = jwt.verify(auth.slice(7), getJwtSecret());
        reporterId = payload?.sub;
      } catch { /* signalement anonyme si le token est absent/invalide */ }
    }
    return this.announceService.reportAnnounce(Number(id), body.reason, body.message, reporterId);
  }

  @UseGuards(JwtAuthGuard)
  @Post()
  @UseInterceptors(FileFieldsInterceptor([
    { name: 'images', maxCount: 30 },
    { name: 'videos', maxCount: 5 }
  ], {
    storage: diskStorage({
      destination: './uploads',
      filename: (req: any, file: any, callback: any) => {
        const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1e9);
        const ext = extname(file.originalname);
        callback(null, `${file.fieldname}-${uniqueSuffix}${ext}`);
      },
    }),
    limits: { fileSize: 110 * 1024 * 1024 }, // 110 Mo par fichier (vidéos jusqu'à 100 Mo côté site)
  }))
  async create(@Body() createAnnounceDto: CreateAnnounceDto, @UploadedFiles() files: { images?: Array<Express.Multer.File>, videos?: Array<Express.Multer.File> }, @Req() req: any) {
    // Check if user is validated
    await assertAccountVerified(this.prisma, req.user.userId);

    // Merge images and videos into a single array or handle them in service
    // For now, let's just pass images to the service as it expects, 
    // but ideally the service should be updated to handle videos too.
    // Assuming service.create takes (userId, dto, files) where files is Array<Express.Multer.File>
    
    // Photos redimensionnées (1920 px max) et converties en WebP avant enregistrement.
    await optimizeUploadedImages(files?.images);
    const allFiles = [...(files?.images || []), ...(files?.videos || [])];

    return this.announceService.create(req.user.userId, createAnnounceDto, allFiles);
  }
}
