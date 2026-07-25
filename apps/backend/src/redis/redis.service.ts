import { Injectable, OnModuleDestroy, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import Redis from 'ioredis';

@Injectable()
export class RedisService implements OnModuleDestroy {
  private readonly logger = new Logger(RedisService.name);
  private client: Redis | null = null;
  private isConnected = false;

  constructor(private configService: ConfigService) {
    const host = this.configService.get<string>('REDIS_HOST', 'redis.service.consul');
    const port = this.configService.get<number>('REDIS_PORT', 6379);
    const password = this.configService.get<string>('REDIS_PASSWORD', '');

    try {
      this.client = new Redis({
        host,
        port: Number(port),
        password: password || undefined,
        connectTimeout: 3000,
        maxRetriesPerRequest: 2,
        retryStrategy: (times) => {
          if (times > 3) {
            this.logger.warn(`Redis connection retry limit reached (${times}). Operating in degraded mode.`);
            return null;
          }
          return Math.min(times * 200, 1000);
        },
      });

      this.client.on('connect', () => {
        this.isConnected = true;
        this.logger.log(`Successfully connected to Redis cache engine at ${host}:${port}`);
      });

      this.client.on('error', (err) => {
        this.isConnected = false;
        this.logger.warn(`Redis client error: ${err.message}`);
      });
    } catch (error) {
      this.logger.error(`Failed to initialize Redis client: ${error.message}`);
    }
  }

  async get<T>(key: string): Promise<T | null> {
    if (!this.client || !this.isConnected) return null;
    try {
      const data = await this.client.get(key);
      if (!data) return null;
      return JSON.parse(data) as T;
    } catch (err) {
      this.logger.warn(`Redis GET failed for key "${key}": ${err.message}`);
      return null;
    }
  }

  async set(key: string, value: any, ttlSeconds = 60): Promise<boolean> {
    if (!this.client || !this.isConnected) return false;
    try {
      await this.client.set(key, JSON.stringify(value), 'EX', ttlSeconds);
      return true;
    } catch (err) {
      this.logger.warn(`Redis SET failed for key "${key}": ${err.message}`);
      return false;
    }
  }

  async del(...keys: string[]): Promise<boolean> {
    if (!this.client || !this.isConnected || keys.length === 0) return false;
    try {
      await this.client.del(...keys);
      return true;
    } catch (err) {
      this.logger.warn(`Redis DEL failed for keys "${keys.join(', ')}": ${err.message}`);
      return false;
    }
  }

  async delByPattern(pattern: string): Promise<boolean> {
    if (!this.client || !this.isConnected) return false;
    try {
      const keys = await this.client.keys(pattern);
      if (keys.length > 0) {
        await this.client.del(...keys);
      }
      return true;
    } catch (err) {
      this.logger.warn(`Redis DEL by pattern "${pattern}" failed: ${err.message}`);
      return false;
    }
  }

  onModuleDestroy() {
    if (this.client) {
      this.client.disconnect();
    }
  }
}
