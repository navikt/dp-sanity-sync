FROM europe-north1-docker.pkg.dev/cgr-nav/pull-through/nav.no/node:26-dev@sha256:157b6a9a622f43a728cdafa4196f6a9b097e53a6cb1f4a7a7bc93bbb48aca157 AS builder

USER root
WORKDIR /app
RUN npm install -g pnpm@12.3.4

COPY package.json pnpm-lock.yaml .npmrc ./
# The auth line goes in a user-level .npmrc: pnpm did not pick it up from the project .npmrc here.
# It only contains a ${NODE_AUTH_TOKEN} placeholder; the secret is mounted at build time and never stored in a layer.
RUN printf '%s\n' '//npm.pkg.github.com/:_authToken=${NODE_AUTH_TOKEN}' > /root/.npmrc
RUN --mount=type=secret,id=NODE_AUTH_TOKEN,env=NODE_AUTH_TOKEN \
    pnpm install --frozen-lockfile --prod

# Runtime has no shell/package manager, so dependencies must be installed in the builder stage above.
FROM europe-north1-docker.pkg.dev/cgr-nav/pull-through/nav.no/node:26@sha256:a97646d785a93d03ef2ded89d7af99de4bbc5ad0352cfadfd59f6f538f0507a8

WORKDIR /app
COPY --from=builder /app/node_modules ./node_modules
COPY package.json main.ts ./
COPY openapi ./openapi

CMD ["--env-file-if-exists=.env", "main.ts"]
