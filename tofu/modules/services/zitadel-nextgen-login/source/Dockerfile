# The login app `zitadel setup --framework next` scaffolds, as a container.
# Built by ../login.tf on plop's docker daemon.

FROM node:22-alpine AS build
WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci

# The SDK the module chose (its var.sdk_version), over the one package.json
# pins, together with the components and API client it depends on.
ARG ZITADEL_SDK_VERSION
RUN npm install --no-save "@zitadel/sdk-next@${ZITADEL_SDK_VERSION}"

COPY . .

# Next.js inlines NEXT_PUBLIC_* into the browser bundle at build time, so the
# project id is a build argument and not a runtime variable.
ARG NEXT_PUBLIC_ZITADEL_PROJECT_ID
ENV NEXT_TELEMETRY_DISABLED=1
RUN npm run build

FROM node:22-alpine
WORKDIR /app

ENV NODE_ENV=production \
    NEXT_TELEMETRY_DISABLED=1 \
    HOSTNAME=0.0.0.0 \
    PORT=3000

COPY --from=build --chown=node:node /app/.next/standalone ./
COPY --from=build --chown=node:node /app/.next/static ./.next/static

USER node
EXPOSE 3000
CMD ["node", "server.js"]
