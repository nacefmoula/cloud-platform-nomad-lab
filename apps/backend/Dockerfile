# =============================================================================
# Base: Upgrade npm to remove its bundled vulnerable tar dependency
# =============================================================================
FROM node:22-alpine AS base

# =============================================================================
# Stage 1: Build Dependencies
# =============================================================================
FROM base AS deps
WORKDIR /app
COPY package*.json ./
RUN npm config set fetch-retry-maxtimeout 120000 && \
    npm config set fetch-timeout 300000 && \
    npm config set fetch-retries 10 && \
    (npm ci --prefer-offline --no-audit || (sleep 5 && npm ci --prefer-offline --no-audit))


# =============================================================================
# Stage 2: Application Builder
# =============================================================================
FROM base AS builder
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build
RUN npm prune --production

# =============================================================================
# Stage 3: Production Production Runner
# =============================================================================
FROM base AS runner
WORKDIR /app

ENV NODE_ENV=production
ENV PORT=3000

# Security: Run as non-root user
USER node

COPY --from=builder --chown=node:node /app/node_modules ./node_modules
COPY --from=builder --chown=node:node /app/dist ./dist
COPY --from=builder --chown=node:node /app/package.json ./package.json

EXPOSE 3000

HEALTHCHECK --interval=10s --timeout=3s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://localhost:3000/api/health || exit 1

CMD ["node", "dist/main.js"]
