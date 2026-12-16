import './load-env';
import { NestFactory } from '@nestjs/core';
import { NestExpressApplication } from '@nestjs/platform-express';
import { ValidationPipe } from '@nestjs/common';
import { join } from 'path';
import { AppModule } from './app.module';

async function bootstrap() {
  console.log('Starting NestJS...');
  const app = await NestFactory.create<NestExpressApplication>(AppModule);
  console.log('App created');

  app.useGlobalPipes(new ValidationPipe({
    whitelist: true, // Strips properties that are not in the DTO
    transform: true, // Automatically transforms payloads to DTO instances
  }));
  
  // Activer CORS pour autoriser le frontend
  // CORS_ORIGINS : liste d'origines autorisées séparées par des virgules (ex. https://patrimoine-immobilier.dz).
  // Sans cette variable, toutes les origines sont acceptées (développement).
  const corsOrigins = (process.env.CORS_ORIGINS || '')
    .split(',')
    .map((o) => o.trim().replace(/\/+$/, ''))
    .filter(Boolean);
  app.enableCors({
    origin: corsOrigins.length ? corsOrigins : true,
    methods: 'GET,HEAD,PUT,PATCH,POST,DELETE,OPTIONS',
    credentials: true,
  });

  await app.listen(process.env.PORT ?? 8000);
  console.log(`Listening on ${process.env.PORT ?? 8000}`);
}
bootstrap();
