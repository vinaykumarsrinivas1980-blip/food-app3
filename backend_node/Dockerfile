FROM node:26-alpine AS build

WORKDIR /app

COPY package*.json tsconfig.json server.ts ./
COPY src ./src
RUN npm ci && npm run build

FROM node:26-alpine

WORKDIR /app

COPY package*.json ./
RUN npm ci --omit=dev && mkdir -p uploads && chown -R node:node /app

COPY --from=build --chown=node:node /app/dist ./dist

ENV NODE_ENV=production
ENV PORT=3000

USER node
EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:' + (process.env.PORT || 3000) + '/health').then(r => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1))"

CMD ["node", "dist/server.js"]
