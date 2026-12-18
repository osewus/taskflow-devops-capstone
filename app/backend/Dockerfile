FROM node:22-alpine3.22 AS builder

WORKDIR /backend

COPY package*.json ./

RUN npm ci --omit=dev


#STAGE 2

FROM alpine:3.22 AS runtime

RUN apk add --no-cache nodejs

ENV NODE_ENV=production

WORKDIR /backend

RUN addgroup -S node && adduser -S node -G node
COPY --from=builder --chown=node:node /backend/node_modules ./node_modules
COPY --from=builder --chown=node:node /backend/package.json ./package.json


COPY --chown=node:node src/ ./src
COPY --chown=node:node migrations/ ./migrations

USER node

EXPOSE 3000

CMD ["node", "--require", "./src/tracing.js", "src/index.js"]
