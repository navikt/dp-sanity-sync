FROM europe-north1-docker.pkg.dev/cgr-nav/pull-through/nav.no/node:26-dev@sha256:a78a634c5f5baa4216710007884c4e4860e82fc6dc834cb6eea59c0852b1928f AS builder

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
FROM europe-north1-docker.pkg.dev/cgr-nav/pull-through/nav.no/node:26@sha256:b45b364b28faee7c1b4167227c11105887f9e35ddd6741c4e4ec4b0b4d836ee9

WORKDIR /app
COPY --from=builder /app/node_modules ./node_modules
COPY package.json main.ts ./
COPY openapi ./openapi

CMD ["--env-file-if-exists=.env", "main.ts"]
