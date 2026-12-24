import 'reflect-metadata';
import { beforeEach, test } from 'node:test';
import * as assert from 'node:assert/strict';
import { Logger, NotFoundException } from '@nestjs/common';
import { TasksService } from './tasks.service';

Logger.overrideLogger(false);

// In-memory stand-ins for PostgreSQL and Redis.
let rows: Map<string, any>;
let cache: Map<string, any>;
let dbReads: number;
let service: TasksService;

beforeEach(() => {
  rows = new Map([['1', { id: '1', title: 'First task' }]]);
  cache = new Map();
  dbReads = 0;

  const repository = {
    find: async () => (dbReads++, [...rows.values()]),
    findOne: async ({ where }: any) => (dbReads++, rows.get(where.id) ?? null),
    create: (dto: any) => ({ id: '2', ...dto }),
    save: async (task: any) => (rows.set(task.id, task), task),
    delete: async (id: string) => ({ affected: rows.delete(id) ? 1 : 0 }),
  };
  const redis = {
    get: async (key: string) => cache.get(key) ?? null,
    set: async (key: string, value: any) => void cache.set(key, value),
    del: async (...keys: string[]) => keys.forEach((key) => cache.delete(key)),
  };
  service = new TasksService(repository as any, redis as any);
});

test('findAll reads PostgreSQL first, then serves from Redis', async () => {
  assert.equal((await service.findAll()).source, 'POSTGRES_DB');
  const second = await service.findAll();
  assert.equal(second.source, 'REDIS_CACHE');
  assert.equal((second.data as any[]).length, 1);
  assert.equal(dbReads, 1);
});

test('create invalidates the cached list', async () => {
  await service.findAll();
  await service.create({ title: 'Second task' });
  const result = await service.findAll();
  assert.equal(result.source, 'POSTGRES_DB');
  assert.equal((result.data as any[]).length, 2);
});

test('update invalidates both the task and the list', async () => {
  await service.findAll();
  await service.findOne('1');
  await service.update('1', { title: 'Renamed' });
  assert.equal(cache.size, 0);
  assert.equal(((await service.findOne('1')).data as any).title, 'Renamed');
});

test('remove deletes the task and clears its cache', async () => {
  await service.findOne('1');
  await service.remove('1');
  assert.equal(cache.size, 0);
  await assert.rejects(service.findOne('1'), NotFoundException);
});

test('unknown ids raise NotFoundException', async () => {
  await assert.rejects(service.findOne('404'), NotFoundException);
  await assert.rejects(service.update('404', { title: 'Nope' }), NotFoundException);
  await assert.rejects(service.remove('404'), NotFoundException);
});
