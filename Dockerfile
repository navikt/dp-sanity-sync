FROM europe-north1-docker.pkg.dev/cgr-nav/pull-through/nav.no/node:26-dev@sha256:0558992fbfd4fdc7504fd805188a3233b98f8868ee967b7b02bd5a1ebf7fec85 AS builder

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
FROM europe-north1-docker.pkg.dev/cgr-nav/pull-through/nav.no/node:26@sha256:44572469d6083a106a891cdc5a61bd62959e68844031bac857f1e879ded28aa3

WORKDIR /app
COPY --from=builder /app/node_modules ./node_modules
COPY package.json main.ts ./
COPY openapi ./openapi

CMD ["--env-file-if-exists=.env", "main.ts"]
