'use client';

import { useEffect, useState } from 'react';
import { 
  Server, 
  Database, 
  Cpu, 
  Activity, 
  ShieldCheck, 
  ExternalLink, 
  RefreshCw, 
  Box, 
  Layers,
  BarChart3
} from 'lucide-react';
import TaskManager from '@/components/TaskManager';

interface ApiInfo {
  name: string;
  version: string;
  status: string;
  environment: string;
  databaseHost: string;
  redisHost: string;
}

export default function Home() {
  const [apiData, setApiData] = useState<ApiInfo | null>(null);
  const [loading, setLoading] = useState<boolean>(true);
  const [error, setError] = useState<string | null>(null);
  const [lastRefreshed, setLastRefreshed] = useState<string>('');

  const fetchApiStatus = async () => {
    setLoading(true);
    try {
      const res = await fetch('/api/');
      if (!res.ok) throw new Error(`HTTP Error ${res.status}`);
      const data = await res.json();
      setApiData(data);
      setError(null);
    } catch (err: any) {
      setError(err.message || 'Failed to connect to NestJS backend');
    } finally {
      setLoading(false);
      setLastRefreshed(new Date().toLocaleTimeString());
    }
  };

  useEffect(() => {
    fetchApiStatus();
    const interval = setInterval(fetchApiStatus, 15000);
    return () => clearInterval(interval);
  }, []);

  return (
    <main style={{ maxWidth: '1280px', margin: '0 auto', padding: '40px 24px' }}>
      {/* Header */}
      <header style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '40px' }}>
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '12px', marginBottom: '8px' }}>
            <Box style={{ color: '#38BDF8', width: '32px', height: '32px' }} />
            <h1 className="gradient-text" style={{ fontSize: '2.2rem', fontWeight: 800 }}>
              Cloud Platform Lab
            </h1>
          </div>
          <p style={{ color: 'var(--text-secondary)', fontSize: '1rem' }}>
            Production-Grade HashiCorp Nomad, Consul & Vault Microservices Architecture
          </p>
        </div>

        <button 
          onClick={fetchApiStatus}
          disabled={loading}
          style={{
            display: 'flex',
            alignItems: 'center',
            gap: '8px',
            padding: '10px 20px',
            borderRadius: '12px',
            background: 'rgba(99, 102, 241, 0.15)',
            border: '1px solid rgba(99, 102, 241, 0.3)',
            color: '#818CF8',
            fontWeight: 600,
            cursor: 'pointer',
            transition: 'all 0.2s ease'
          }}
        >
          <RefreshCw style={{ width: '16px', height: '16px', animation: loading ? 'spin 1s linear infinite' : 'none' }} />
          <span>Refresh ({lastRefreshed || 'Now'})</span>
        </button>
      </header>

      {/* Cluster Overview Grid */}
      <section className="grid-cards" style={{ marginBottom: '40px' }}>
        {/* Card 1: NestJS Backend API */}
        <div className="glass-card">
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: '16px' }}>
            <div style={{ padding: '10px', borderRadius: '12px', background: 'rgba(56, 189, 248, 0.15)', color: '#38BDF8' }}>
              <Layers style={{ width: '24px', height: '24px' }} />
            </div>
            <div className={`status-pill ${apiData ? 'status-online' : ''}`}>
              <span className="pulse-dot"></span>
              <span>{apiData ? 'OPERATIONAL' : 'CONNECTING...'}</span>
            </div>
          </div>
          <h2 style={{ fontSize: '1.2rem', fontWeight: 700, marginBottom: '8px' }}>NestJS Backend API</h2>
          <p style={{ color: 'var(--text-secondary)', fontSize: '0.9rem', marginBottom: '16px' }}>
            High-availability microservice running on Nomad worker nodes.
          </p>
          <div style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', padding: '6px 0', borderBottom: '1px solid var(--border-card)' }}>
              <span>Environment:</span>
              <strong style={{ color: 'var(--text-primary)' }}>{apiData?.environment || 'production'}</strong>
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', padding: '6px 0' }}>
              <span>Service Version:</span>
              <strong style={{ color: 'var(--text-primary)' }}>{apiData?.version || '1.0.0'}</strong>
            </div>
          </div>
        </div>

        {/* Card 2: PostgreSQL Database */}
        <div className="glass-card">
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: '16px' }}>
            <div style={{ padding: '10px', borderRadius: '12px', background: 'rgba(99, 102, 241, 0.15)', color: '#818CF8' }}>
              <Database style={{ width: '24px', height: '24px' }} />
            </div>
            <div className="status-pill status-online">
              <span className="pulse-dot"></span>
              <span>HEALTHY</span>
            </div>
          </div>
          <h2 style={{ fontSize: '1.2rem', fontWeight: 700, marginBottom: '8px' }}>PostgreSQL 16 DB</h2>
          <p style={{ color: 'var(--text-secondary)', fontSize: '0.9rem', marginBottom: '16px' }}>
            Persistent database stateful workload with Vault Workload Identity.
          </p>
          <div style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', padding: '6px 0', borderBottom: '1px solid var(--border-card)' }}>
              <span>Consul Host:</span>
              <strong style={{ color: '#38BDF8' }}>{apiData?.databaseHost || 'postgres.service.consul'}</strong>
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', padding: '6px 0' }}>
              <span>Target Port:</span>
              <strong style={{ color: 'var(--text-primary)' }}>5432 (Internal)</strong>
            </div>
          </div>
        </div>

        {/* Card 3: Redis Cache */}
        <div className="glass-card">
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: '16px' }}>
            <div style={{ padding: '10px', borderRadius: '12px', background: 'rgba(16, 185, 129, 0.15)', color: '#34D399' }}>
              <Cpu style={{ width: '24px', height: '24px' }} />
            </div>
            <div className="status-pill status-online">
              <span className="pulse-dot"></span>
              <span>ACTIVE</span>
            </div>
          </div>
          <h2 style={{ fontSize: '1.2rem', fontWeight: 700, marginBottom: '8px' }}>Redis 7 Cache</h2>
          <p style={{ color: 'var(--text-secondary)', fontSize: '0.9rem', marginBottom: '16px' }}>
            In-memory caching and session store engine with AOF persistence.
          </p>
          <div style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', padding: '6px 0', borderBottom: '1px solid var(--border-card)' }}>
              <span>Consul Host:</span>
              <strong style={{ color: '#34D399' }}>{apiData?.redisHost || 'redis.service.consul'}</strong>
            </div>
            <div style={{ display: 'flex', justifyContent: 'space-between', padding: '6px 0' }}>
              <span>Target Port:</span>
              <strong style={{ color: 'var(--text-primary)' }}>6379 (Internal)</strong>
            </div>
          </div>
        </div>
      </section>

      {/* Interactive Task Manager CRUD Component */}
      <TaskManager />

      {/* Control Plane & Observability Navigation Links */}
      <h2 style={{ fontSize: '1.5rem', fontWeight: 700, margin: '40px 0 24px 0' }}>Control Plane & Observability Portals</h2>
      
      <section className="grid-cards">
        <a href="http://192.168.10.11:4646" target="_blank" rel="noreferrer" style={{ textDecoration: 'none', color: 'inherit' }}>
          <div className="glass-card" style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
              <Server style={{ color: '#38BDF8', width: '24px', height: '24px' }} />
              <div>
                <h3 style={{ fontSize: '1.1rem', fontWeight: 600 }}>HashiCorp Nomad UI</h3>
                <span style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>Job Scheduling & Task Allocations</span>
              </div>
            </div>
            <ExternalLink style={{ color: 'var(--text-secondary)', width: '20px', height: '20px' }} />
          </div>
        </a>

        <a href="http://192.168.10.11:8500" target="_blank" rel="noreferrer" style={{ textDecoration: 'none', color: 'inherit' }}>
          <div className="glass-card" style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
              <Activity style={{ color: '#818CF8', width: '24px', height: '24px' }} />
              <div>
                <h3 style={{ fontSize: '1.1rem', fontWeight: 600 }}>HashiCorp Consul UI</h3>
                <span style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>Service Mesh & Consul DNS</span>
              </div>
            </div>
            <ExternalLink style={{ color: 'var(--text-secondary)', width: '20px', height: '20px' }} />
          </div>
        </a>

        <a href="http://192.168.10.11:8200" target="_blank" rel="noreferrer" style={{ textDecoration: 'none', color: 'inherit' }}>
          <div className="glass-card" style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
              <ShieldCheck style={{ color: '#34D399', width: '24px', height: '24px' }} />
              <div>
                <h3 style={{ fontSize: '1.1rem', fontWeight: 600 }}>HashiCorp Vault UI</h3>
                <span style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>Secrets & Workload JWT Auth</span>
              </div>
            </div>
            <ExternalLink style={{ color: 'var(--text-secondary)', width: '20px', height: '20px' }} />
          </div>
        </a>

        <a href="http://192.168.10.30/grafana/" target="_blank" rel="noreferrer" style={{ textDecoration: 'none', color: 'inherit' }}>
          <div className="glass-card" style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
              <BarChart3 style={{ color: '#F59E0B', width: '24px', height: '24px' }} />
              <div>
                <h3 style={{ fontSize: '1.1rem', fontWeight: 600 }}>Grafana Dashboards</h3>
                <span style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>Node, Traefik, DB & Redis Metrics</span>
              </div>
            </div>
            <ExternalLink style={{ color: 'var(--text-secondary)', width: '20px', height: '20px' }} />
          </div>
        </a>
      </section>
    </main>
  );
}
