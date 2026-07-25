import { Controller, Get } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';

@Controller()
export class AppController {
  constructor(private readonly configService: ConfigService) {}

  @Get()
  getInfo() {
    return {
      name: 'Cloud Platform NestJS Backend API',
      version: '1.0.0',
      status: 'operational',
      environment: this.configService.get<string>('NODE_ENV', 'production'),
      databaseHost: this.configService.get<string>('POSTGRES_HOST', 'postgres.service.consul'),
      redisHost: this.configService.get<string>('REDIS_HOST', 'redis.service.consul'),
    };
  }
}
