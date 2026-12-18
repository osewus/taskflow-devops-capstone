FROM node:22-alpine AS builder

WORKDIR /frontend

COPY package*.json ./

RUN npm ci

COPY . .

RUN npm run build


# Stage 2: Production runtime
FROM alpine:3.24 AS runtime

RUN apk upgrade --no-cache && \
    apk add --no-cache 'nginx>=1.30.7-r0' && \
    addgroup -S -g 10101 taskflow && \
    adduser -S -D -H -u 10101 -G taskflow taskflow

COPY nginx-main.conf /etc/nginx/nginx.conf
COPY nginx.conf /etc/nginx/conf.d/default.conf

COPY --from=builder /frontend/dist/ /usr/share/nginx/html/

USER 10101:10101

EXPOSE 8080

STOPSIGNAL SIGQUIT

CMD ["nginx", "-e", "stderr", "-g", "daemon off;"]
