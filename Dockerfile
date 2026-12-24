FROM europe-north1-docker.pkg.dev/cgr-nav/pull-through/nav.no/node:26-dev@sha256:cc60583839c20e48143dbeb8d177702bb02d91ef994b2db126d27083a54c8efa AS builder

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
FROM europe-north1-docker.pkg.dev/cgr-nav/pull-through/nav.no/node:26@sha256:3da883bdafa6f6d9e10b4e007b987ac82b5c33f239176a0b10e6598fd3c55bc8

WORKDIR /app
COPY --from=builder /app/node_modules ./node_modules
COPY package.json main.ts ./
COPY openapi ./openapi

CMD ["--env-file-if-exists=.env", "main.ts"]
