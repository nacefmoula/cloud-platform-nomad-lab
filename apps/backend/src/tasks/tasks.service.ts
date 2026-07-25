import { Injectable, NotFoundException, Logger } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { TaskEntity } from './entities/task.entity';
import { CreateTaskDto } from './dto/create-task.dto';
import { UpdateTaskDto } from './dto/update-task.dto';
import { RedisService } from '../redis/redis.service';

const ALL_TASKS_CACHE_KEY = 'cache:tasks:all';
const TASK_CACHE_PREFIX = 'cache:task:';
const CACHE_TTL_SECONDS = 60;

export interface TaskQueryResult {
  data: TaskEntity | TaskEntity[];
  source: 'REDIS_CACHE' | 'POSTGRES_DB';
  latencyMs: number;
}

@Injectable()
export class TasksService {
  private readonly logger = new Logger(TasksService.name);

  constructor(
    @InjectRepository(TaskEntity)
    private readonly taskRepository: Repository<TaskEntity>,
    private readonly redisService: RedisService,
  ) {}

  async findAll(): Promise<TaskQueryResult> {
    const startTime = Date.now();

    // 1. Check Redis Cache
    const cachedTasks = await this.redisService.get<TaskEntity[]>(ALL_TASKS_CACHE_KEY);
    if (cachedTasks) {
      const latencyMs = Date.now() - startTime;
      this.logger.debug(`Cache HIT for all tasks (${cachedTasks.length} items, ${latencyMs}ms)`);
      return {
        data: cachedTasks,
        source: 'REDIS_CACHE',
        latencyMs,
      };
    }

    // 2. Query PostgreSQL Database
    this.logger.debug('Cache MISS for all tasks. Querying PostgreSQL database...');
    const tasks = await this.taskRepository.find({
      order: { createdAt: 'DESC' },
    });

    const latencyMs = Date.now() - startTime;

    // 3. Seed Redis Cache
    await this.redisService.set(ALL_TASKS_CACHE_KEY, tasks, CACHE_TTL_SECONDS);

    return {
      data: tasks,
      source: 'POSTGRES_DB',
      latencyMs,
    };
  }

  async findOne(id: string): Promise<TaskQueryResult> {
    const startTime = Date.now();
    const cacheKey = `${TASK_CACHE_PREFIX}${id}`;

    // 1. Check Redis Cache
    const cachedTask = await this.redisService.get<TaskEntity>(cacheKey);
    if (cachedTask) {
      const latencyMs = Date.now() - startTime;
      return {
        data: cachedTask,
        source: 'REDIS_CACHE',
        latencyMs,
      };
    }

    // 2. Query PostgreSQL Database
    const task = await this.taskRepository.findOne({ where: { id } });
    if (!task) {
      throw new NotFoundException(`Task with ID "${id}" not found`);
    }

    const latencyMs = Date.now() - startTime;

    // 3. Seed Redis Cache
    await this.redisService.set(cacheKey, task, CACHE_TTL_SECONDS);

    return {
      data: task,
      source: 'POSTGRES_DB',
      latencyMs,
    };
  }

  async create(createTaskDto: CreateTaskDto): Promise<TaskEntity> {
    const newTask = this.taskRepository.create(createTaskDto);
    const savedTask = await this.taskRepository.save(newTask);

    // Invalidate list cache
    await this.redisService.del(ALL_TASKS_CACHE_KEY);
    this.logger.log(`Created new Task ID ${savedTask.id}. Invalidated Redis cache.`);

    return savedTask;
  }

  async update(id: string, updateTaskDto: UpdateTaskDto): Promise<TaskEntity> {
    const task = await this.taskRepository.findOne({ where: { id } });
    if (!task) {
      throw new NotFoundException(`Task with ID "${id}" not found`);
    }

    Object.assign(task, updateTaskDto);
    const updatedTask = await this.taskRepository.save(task);

    // Invalidate Redis caches
    const cacheKey = `${TASK_CACHE_PREFIX}${id}`;
    await this.redisService.del(ALL_TASKS_CACHE_KEY, cacheKey);
    this.logger.log(`Updated Task ID ${id}. Invalidated Redis cache keys.`);

    return updatedTask;
  }

  async remove(id: string): Promise<{ message: string; id: string }> {
    const result = await this.taskRepository.delete(id);
    if (result.affected === 0) {
      throw new NotFoundException(`Task with ID "${id}" not found`);
    }

    // Invalidate Redis caches
    const cacheKey = `${TASK_CACHE_PREFIX}${id}`;
    await this.redisService.del(ALL_TASKS_CACHE_KEY, cacheKey);
    this.logger.log(`Deleted Task ID ${id}. Invalidated Redis cache keys.`);

    return { message: `Task ${id} successfully deleted`, id };
  }
}
