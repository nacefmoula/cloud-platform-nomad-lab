'use client';

import { useState, useEffect } from 'react';
import { 
  Plus, 
  Trash2, 
  CheckCircle2, 
  Clock, 
  AlertCircle, 
  Zap, 
  Database, 
  Cpu, 
  Filter,
  Check
} from 'lucide-react';

export interface Task {
  id: string;
  title: string;
  description?: string;
  status: 'PENDING' | 'IN_PROGRESS' | 'COMPLETED';
  priority: 'LOW' | 'MEDIUM' | 'HIGH';
  createdAt: string;
  updatedAt: string;
}

interface TaskApiResponse {
  data: Task[];
  source: 'REDIS_CACHE' | 'POSTGRES_DB';
  latencyMs: number;
}

export default function TaskManager() {
  const [tasks, setTasks] = useState<Task[]>([]);
  const [loading, setLoading] = useState<boolean>(true);
  const [cacheSource, setCacheSource] = useState<'REDIS_CACHE' | 'POSTGRES_DB' | null>(null);
  const [latencyMs, setLatencyMs] = useState<number | null>(null);
  const [error, setError] = useState<string | null>(null);

  // Form State
  const [title, setTitle] = useState('');
  const [description, setDescription] = useState('');
  const [priority, setPriority] = useState<'LOW' | 'MEDIUM' | 'HIGH'>('MEDIUM');
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [filterStatus, setFilterStatus] = useState<string>('ALL');

  const fetchTasks = async () => {
    setLoading(true);
    try {
      const startTime = performance.now();
      const res = await fetch('/api/tasks');
      const clientLatency = Math.round(performance.now() - startTime);

      if (!res.ok) throw new Error(`HTTP ${res.status}: Failed to fetch tasks`);

      const json: TaskApiResponse = await res.json();
      setTasks(Array.isArray(json.data) ? json.data : []);
      setCacheSource(json.source || (res.headers.get('X-Cache') === 'HIT' ? 'REDIS_CACHE' : 'POSTGRES_DB'));
      setLatencyMs(json.latencyMs ?? clientLatency);
      setError(null);
    } catch (err: any) {
      setError(err.message || 'Failed to load task resources');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchTasks();
  }, []);

  const handleCreateTask = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!title.trim()) return;

    setIsSubmitting(true);
    try {
      const res = await fetch('/api/tasks', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          title,
          description: description || undefined,
          priority,
          status: 'PENDING',
        }),
      });

      if (!res.ok) throw new Error(`Failed to create task (HTTP ${res.status})`);

      setTitle('');
      setDescription('');
      setPriority('MEDIUM');
      await fetchTasks(); // Refresh list & invalidate cache
    } catch (err: any) {
      alert(`Error creating task: ${err.message}`);
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleToggleStatus = async (task: Task) => {
    const nextStatus = 
      task.status === 'PENDING' ? 'IN_PROGRESS' : 
      task.status === 'IN_PROGRESS' ? 'COMPLETED' : 'PENDING';

    try {
      const res = await fetch(`/api/tasks/${task.id}`, {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ status: nextStatus }),
      });

      if (!res.ok) throw new Error('Failed to update task status');
      await fetchTasks();
    } catch (err: any) {
      alert(`Update failed: ${err.message}`);
    }
  };

  const handleDeleteTask = async (id: string) => {
    if (!confirm('Are you sure you want to delete this task?')) return;

    try {
      const res = await fetch(`/api/tasks/${id}`, {
        method: 'DELETE',
      });

      if (!res.ok) throw new Error('Failed to delete task');
      await fetchTasks();
    } catch (err: any) {
      alert(`Delete failed: ${err.message}`);
    }
  };

  const filteredTasks = tasks.filter(t => {
    if (filterStatus === 'ALL') return true;
    return t.status === filterStatus;
  });

  return (
    <section className="glass-card" style={{ marginTop: '32px', padding: '32px' }}>
      {/* Header & Latency Tracker */}
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '24px', flexWrap: 'wrap', gap: '16px' }}>
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
            <Zap style={{ color: '#F59E0B', width: '28px', height: '28px' }} />
            <h2 style={{ fontSize: '1.6rem', fontWeight: 800 }}>Workload Task Engine</h2>
          </div>
          <p style={{ color: 'var(--text-secondary)', fontSize: '0.9rem', marginTop: '4px' }}>
            Live CRUD interacting with PostgreSQL 16 DB and Redis 7 Cache Engine
          </p>
        </div>

        {/* Cache Performance Metric Indicator */}
        <div style={{ 
          display: 'flex', 
          alignItems: 'center', 
          gap: '12px', 
          padding: '10px 18px', 
          borderRadius: '12px', 
          background: cacheSource === 'REDIS_CACHE' ? 'rgba(16, 185, 129, 0.12)' : 'rgba(99, 102, 241, 0.12)',
          border: cacheSource === 'REDIS_CACHE' ? '1px solid rgba(16, 185, 129, 0.3)' : '1px solid rgba(99, 102, 241, 0.3)',
        }}>
          {cacheSource === 'REDIS_CACHE' ? (
            <Cpu style={{ color: '#34D399', width: '20px', height: '20px' }} />
          ) : (
            <Database style={{ color: '#818CF8', width: '20px', height: '20px' }} />
          )}

          <div>
            <div style={{ fontSize: '0.75rem', color: 'var(--text-secondary)', textTransform: 'uppercase', letterSpacing: '0.5px' }}>
              Data Source & Latency
            </div>
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px', fontWeight: 700, fontSize: '0.9rem' }}>
              <span style={{ color: cacheSource === 'REDIS_CACHE' ? '#34D399' : '#818CF8' }}>
                {cacheSource === 'REDIS_CACHE' ? 'REDIS CACHE (HIT)' : 'POSTGRESQL DB (MISS)'}
              </span>
              {latencyMs !== null && (
                <span style={{ fontSize: '0.8rem', opacity: 0.8, color: 'var(--text-primary)' }}>
                  ({latencyMs} ms)
                </span>
              )}
            </div>
          </div>
        </div>
      </div>

      {/* Task Creation Form */}
      <form onSubmit={handleCreateTask} style={{ 
        display: 'grid', 
        gridTemplateColumns: 'repeat(auto-fit, minmax(200px, 1fr))', 
        gap: '12px', 
        marginBottom: '28px',
        background: 'rgba(15, 23, 42, 0.4)',
        padding: '20px',
        borderRadius: '16px',
        border: '1px solid var(--border-card)'
      }}>
        <input 
          type="text" 
          placeholder="Task Title (e.g. Run Load Tests)..." 
          value={title} 
          onChange={(e) => setTitle(e.target.value)} 
          required 
          style={{
            padding: '12px 16px',
            borderRadius: '10px',
            background: 'rgba(255, 255, 255, 0.05)',
            border: '1px solid var(--border-card)',
            color: 'var(--text-primary)',
            fontSize: '0.95rem',
            outline: 'none',
          }}
        />

        <input 
          type="text" 
          placeholder="Optional Description..." 
          value={description} 
          onChange={(e) => setDescription(e.target.value)} 
          style={{
            padding: '12px 16px',
            borderRadius: '10px',
            background: 'rgba(255, 255, 255, 0.05)',
            border: '1px solid var(--border-card)',
            color: 'var(--text-primary)',
            fontSize: '0.95rem',
            outline: 'none',
          }}
        />

        <select 
          value={priority} 
          onChange={(e: any) => setPriority(e.target.value)}
          style={{
            padding: '12px 16px',
            borderRadius: '10px',
            background: '#1E293B',
            border: '1px solid var(--border-card)',
            color: 'var(--text-primary)',
            fontSize: '0.95rem',
            outline: 'none',
            cursor: 'pointer',
          }}
        >
          <option value="LOW">Priority: LOW</option>
          <option value="MEDIUM">Priority: MEDIUM</option>
          <option value="HIGH">Priority: HIGH</option>
        </select>

        <button 
          type="submit" 
          disabled={isSubmitting || !title.trim()}
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            gap: '8px',
            padding: '12px 20px',
            borderRadius: '10px',
            background: 'linear-gradient(135deg, #6366F1 0%, #38BDF8 100%)',
            border: 'none',
            color: '#FFFFFF',
            fontWeight: 700,
            cursor: 'pointer',
            transition: 'opacity 0.2s ease',
            opacity: isSubmitting || !title.trim() ? 0.6 : 1,
          }}
        >
          <Plus style={{ width: '18px', height: '18px' }} />
          <span>{isSubmitting ? 'Creating...' : 'Add Task'}</span>
        </button>
      </form>

      {/* Filter Tabs */}
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '20px' }}>
        <div style={{ display: 'flex', gap: '8px' }}>
          {['ALL', 'PENDING', 'IN_PROGRESS', 'COMPLETED'].map((st) => (
            <button 
              key={st}
              onClick={() => setFilterStatus(st)}
              style={{
                padding: '6px 14px',
                borderRadius: '8px',
                fontSize: '0.85rem',
                fontWeight: 600,
                border: filterStatus === st ? '1px solid #38BDF8' : '1px solid transparent',
                background: filterStatus === st ? 'rgba(56, 189, 248, 0.15)' : 'rgba(255, 255, 255, 0.04)',
                color: filterStatus === st ? '#38BDF8' : 'var(--text-secondary)',
                cursor: 'pointer'
              }}
            >
              {st}
            </button>
          ))}
        </div>

        <button 
          onClick={fetchTasks}
          style={{
            padding: '6px 12px',
            borderRadius: '8px',
            fontSize: '0.85rem',
            background: 'rgba(255, 255, 255, 0.05)',
            border: '1px solid var(--border-card)',
            color: 'var(--text-secondary)',
            cursor: 'pointer',
          }}
        >
          Re-query Cache
        </button>
      </div>

      {/* Task List Table / Cards */}
      {loading ? (
        <div style={{ textAlign: 'center', padding: '40px', color: 'var(--text-secondary)' }}>
          Loading task collection...
        </div>
      ) : filteredTasks.length === 0 ? (
        <div style={{ textAlign: 'center', padding: '40px', color: 'var(--text-secondary)', background: 'rgba(255,255,255,0.02)', borderRadius: '12px' }}>
          No task resources found. Use the form above to add a new task.
        </div>
      ) : (
        <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
          {filteredTasks.map((task) => (
            <div 
              key={task.id} 
              style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                padding: '16px 20px',
                borderRadius: '12px',
                background: 'rgba(255, 255, 255, 0.03)',
                border: '1px solid var(--border-card)',
                transition: 'border-color 0.2s ease',
              }}
            >
              <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
                <button 
                  onClick={() => handleToggleStatus(task)}
                  title="Click to cycle status"
                  style={{
                    width: '24px',
                    height: '24px',
                    borderRadius: '50%',
                    border: task.status === 'COMPLETED' ? 'none' : '2px solid var(--text-secondary)',
                    background: task.status === 'COMPLETED' ? '#34D399' : 'transparent',
                    color: '#000000',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    cursor: 'pointer',
                  }}
                >
                  {task.status === 'COMPLETED' && <Check style={{ width: '14px', height: '14px', strokeWidth: 3 }} />}
                </button>

                <div>
                  <h4 style={{ 
                    fontSize: '1rem', 
                    fontWeight: 600, 
                    textDecoration: task.status === 'COMPLETED' ? 'line-through' : 'none',
                    opacity: task.status === 'COMPLETED' ? 0.6 : 1,
                  }}>
                    {task.title}
                  </h4>
                  {task.description && (
                    <p style={{ fontSize: '0.85rem', color: 'var(--text-secondary)', marginTop: '2px' }}>
                      {task.description}
                    </p>
                  )}
                </div>
              </div>

              <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
                {/* Status Badge */}
                <span style={{
                  fontSize: '0.75rem',
                  fontWeight: 700,
                  padding: '4px 10px',
                  borderRadius: '20px',
                  background: 
                    task.status === 'COMPLETED' ? 'rgba(52, 211, 153, 0.15)' :
                    task.status === 'IN_PROGRESS' ? 'rgba(56, 189, 248, 0.15)' : 'rgba(245, 158, 11, 0.15)',
                  color: 
                    task.status === 'COMPLETED' ? '#34D399' :
                    task.status === 'IN_PROGRESS' ? '#38BDF8' : '#F59E0B',
                }}>
                  {task.status}
                </span>

                {/* Priority Badge */}
                <span style={{
                  fontSize: '0.75rem',
                  fontWeight: 700,
                  padding: '4px 10px',
                  borderRadius: '20px',
                  background: 
                    task.priority === 'HIGH' ? 'rgba(239, 68, 68, 0.15)' :
                    task.priority === 'MEDIUM' ? 'rgba(99, 102, 241, 0.15)' : 'rgba(156, 163, 175, 0.15)',
                  color: 
                    task.priority === 'HIGH' ? '#EF4444' :
                    task.priority === 'MEDIUM' ? '#818CF8' : '#9CA3AF',
                }}>
                  {task.priority}
                </span>

                <button 
                  onClick={() => handleDeleteTask(task.id)}
                  title="Delete Task"
                  style={{
                    background: 'transparent',
                    border: 'none',
                    color: '#EF4444',
                    cursor: 'pointer',
                    padding: '6px',
                    borderRadius: '6px',
                    opacity: 0.8,
                  }}
                >
                  <Trash2 style={{ width: '18px', height: '18px' }} />
                </button>
              </div>
            </div>
          ))}
        </div>
      )}
    </section>
  );
}
