import { Module } from '@nestjs/common';
import { AdminController } from './admin.controller';
import { AdminService } from './admin.service';
import { PrismaModule } from '../prisma/prisma.module';
import { NotificationModule } from '../notification/notification.module';
import { AnnounceModule } from '../announce/announce.module';
import { MailService } from '../mail/mail.service';

@Module({
  imports: [PrismaModule, NotificationModule, AnnounceModule],
  controllers: [AdminController],
  providers: [AdminService, MailService],
  exports: [AdminService],
})
export class AdminModule {}
