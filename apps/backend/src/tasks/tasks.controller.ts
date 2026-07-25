import {
  Controller,
  Get,
  Post,
  Body,
  Patch,
  Param,
  Delete,
  Res,
  HttpStatus,
  ParseUUIDPipe,
} from '@nestjs/common';
import { Response } from 'express';
import { TasksService } from './tasks.service';
import { CreateTaskDto } from './dto/create-task.dto';
import { UpdateTaskDto } from './dto/update-task.dto';

@Controller('tasks')
export class TasksController {
  constructor(private readonly tasksService: TasksService) {}

  @Get()
  async findAll(@Res() res: Response) {
    const result = await this.tasksService.findAll();
    res.setHeader('X-Cache', result.source === 'REDIS_CACHE' ? 'HIT' : 'MISS');
    res.setHeader('X-Response-Time-Ms', result.latencyMs.toString());
    return res.status(HttpStatus.OK).json(result);
  }

  @Get(':id')
  async findOne(@Param('id', ParseUUIDPipe) id: string, @Res() res: Response) {
    const result = await this.tasksService.findOne(id);
    res.setHeader('X-Cache', result.source === 'REDIS_CACHE' ? 'HIT' : 'MISS');
    res.setHeader('X-Response-Time-Ms', result.latencyMs.toString());
    return res.status(HttpStatus.OK).json(result);
  }

  @Post()
  async create(@Body() createTaskDto: CreateTaskDto) {
    return await this.tasksService.create(createTaskDto);
  }

  @Patch(':id')
  async update(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() updateTaskDto: UpdateTaskDto,
  ) {
    return await this.tasksService.update(id, updateTaskDto);
  }

  @Delete(':id')
  async remove(@Param('id', ParseUUIDPipe) id: string) {
    return await this.tasksService.remove(id);
  }
}
