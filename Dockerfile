# syntax=docker/dockerfile:1
# kikoeru single-container image, built from the pinned submodules:
#   kikoeru-quasar  (frontend PWA, Vue 2 + Quasar 1, needs Node 12)
#   kikoeru-express (backend, TypeScript, Node 22)
# Mirrors upstream's image layout (number17/kikoeru) so existing volumes/configs work unchanged.

ARG NODE_FRONTEND=12.22.12-bullseye
ARG NODE_BACKEND=22-alpine

# ---- frontend: quasar build -m pwa -> /frontend/dist/pwa ----
FROM node:${NODE_FRONTEND} AS frontend
WORKDIR /frontend
COPY kikoeru-quasar/package.json kikoeru-quasar/package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY kikoeru-quasar/ ./
RUN npx quasar build -m pwa

# ---- backend: tsc + copy-assets (expects the PWA at ../kikoeru-quasar/dist/pwa) ----
FROM node:${NODE_BACKEND} AS backend
RUN apk add --no-cache python3 make gcc g++
WORKDIR /build/kikoeru-express
COPY kikoeru-express/package.json kikoeru-express/package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY kikoeru-express/ ./
COPY --from=frontend /frontend/dist/pwa /build/kikoeru-quasar/dist/pwa
# keep devDependencies: upstream requires some at runtime (e.g. serve-index), as its own image does
RUN npm run build

# ---- runtime ----
FROM node:${NODE_BACKEND}
ENV IS_DOCKER=true
WORKDIR /usr/src/kikoeru
RUN apk add --no-cache tini ffmpeg
COPY --from=backend /build/kikoeru-express/package.json /build/kikoeru-express/package-lock.json ./
COPY --from=backend /build/kikoeru-express/node_modules ./node_modules
COPY --from=backend /build/kikoeru-express/dist ./dist
ARG KIKOERU_EXPRESS_REV=unknown
ARG KIKOERU_QUASAR_REV=unknown
LABEL org.opencontainers.image.source="https://github.com/sanyav1/kikoeru-docker" \
      org.opencontainers.image.description="kikoeru (kikoeru-express + kikoeru-quasar) with English/Korean UI" \
      org.opencontainers.image.licenses="GPL-3.0" \
      io.kikoeru.express.rev="${KIKOERU_EXPRESS_REV}" \
      io.kikoeru.quasar.rev="${KIKOERU_QUASAR_REV}"
ENTRYPOINT ["/sbin/tini", "--"]
VOLUME ["/usr/src/kikoeru/sqlite", "/usr/src/kikoeru/config", "/usr/src/kikoeru/covers"]
EXPOSE 8888
CMD ["node", "./dist/src/app.js"]
