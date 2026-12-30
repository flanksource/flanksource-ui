FROM dhi.io/node:24.24.0-debian13-dev@sha256:05355ee791c9ba7fd5839d7edb152a637321ce66e2b6d0899717c5ed8e7063bc AS deps
WORKDIR /app

# Install dependencies based on the preferred package manager
COPY package.json package-lock.json* .npmrc ./
RUN --mount=type=cache,target=/root/.npm npm ci --prefer-offline

# Rebuild the source code only when needed
FROM dhi.io/node:24.24.0-debian13-dev@sha256:05355ee791c9ba7fd5839d7edb152a637321ce66e2b6d0899717c5ed8e7063bc AS builder
WORKDIR /app
ARG APP_DEPLOYMENT=INCIDENT_MANAGER
ARG WITHOUT_AUTH=false
ARG APP_VERSION=""

COPY --from=deps /app/node_modules ./node_modules
COPY . .

# A unique string to be replace at runtime, with the api host name, within the generated routes manifest.
ENV BACKEND_URL="/__BACKEND_URL__"
ENV NEXT_TELEMETRY_DISABLED=1
ENV NEXT_PUBLIC_APP_DEPLOYMENT=${APP_DEPLOYMENT}
ENV NEXT_PUBLIC_WITHOUT_SESSION=${WITHOUT_AUTH}
ENV NEXT_PUBLIC_APP_VERSION=${APP_VERSION}
ENV NODE_OPTIONS="--max-old-space-size=4096"
RUN NEXT_STANDALONE_DEPLOYMENT=true npm run build

# NextJS compiles routes-manifest.json at build time. Which means, it won't
# pickup runtime environemnt variables. To support runtime environment, we
# insert a unique template variable "/__BACKEND_URL__" and replace it at
# runtime. See: https://github.com/vercel/next.js/issues/21888
RUN cp .next/routes-manifest.json .next/routes-manifest.orig.json

# Production image, copy all the files and run next
FROM dhi.io/node:24.24.0-debian13@sha256:1358b5eba9e6a28d22b27370b7c32ca2a8f5fe83879445978801405a5616d9dd AS runner
WORKDIR /app
ARG APP_DEPLOYMENT=INCIDENT_MANAGER
ARG ORY_KRATOS_URL

ENV NEXT_PUBLIC_APP_DEPLOYMENT=${APP_DEPLOYMENT}
ENV ORY_KRATOS_URL=${ORY_KRATOS_URL}
ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1

COPY --from=builder /app/public ./public

# Automatically leverage output traces to reduce image size
# https://nextjs.org/docs/advanced-features/output-file-tracing
COPY --from=builder --chown=node:node /app/.next/standalone ./
COPY --from=builder --chown=node:node /app/.next/static ./.next/static
COPY --from=builder --chown=node:node /app/.next/routes-manifest.orig.json ./.next/routes-manifest.orig.json

COPY ./scripts/nextjs-standalone-startup.js startup.js

USER node

EXPOSE 3000

ENV PORT=3000

CMD ["node", "startup.js"]
