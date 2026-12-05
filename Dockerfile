# The online server (server/, docs/MULTIPLAYER.md) for Fly.io or any Docker host.
# It needs only the engine and data (src/) and the server: no dependencies.
FROM node:24-slim
WORKDIR /app
COPY package.json ./
COPY src/data ./src/data
COPY src/engine ./src/engine
COPY server ./server
ENV NODE_ENV=production PORT=8080 DB_PATH=/data/fight-or-die.db
EXPOSE 8080
CMD ["node", "server/main.js"]
