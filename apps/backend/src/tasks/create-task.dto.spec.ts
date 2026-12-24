import 'reflect-metadata';
import { test } from 'node:test';
import * as assert from 'node:assert/strict';
import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';
import { CreateTaskDto } from './dto/create-task.dto';

const invalidFields = async (body: object) =>
  (await validate(plainToInstance(CreateTaskDto, body))).map((e) => e.property);

test('accepts a valid task', async () => {
  assert.deepEqual(await invalidFields({ title: 'Deploy Nomad', priority: 'HIGH' }), []);
});

test('rejects a missing or too short title', async () => {
  assert.deepEqual(await invalidFields({}), ['title']);
  assert.deepEqual(await invalidFields({ title: 'ab' }), ['title']);
});

test('rejects unknown status and priority values', async () => {
  const fields = await invalidFields({ title: 'Valid title', status: 'DONE', priority: 'URGENT' });
  assert.deepEqual(fields.sort(), ['priority', 'status']);
});
