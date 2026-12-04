# The image is app/ served by nginx running as a non-root user.
#
# The only change made to app/ at build time is replacing the %%COMMIT%%
# placeholder in the footer of index.html with the commit the image was built
# from. That happens in a separate stage that runs on the build machine's own
# architecture, so the final stage contains no RUN step and builds for other
# architectures without emulation.
#
# Both FROM lines pin the same image by digest. Dependabot updates them.

FROM --platform=$BUILDPLATFORM nginxinc/nginx-unprivileged:1.30.6-alpine-slim@sha256:5d8bb9437d74a600ec5dbf90c035451c724dc33eac8d3a71078f6f8612c345f6 AS stamp

ARG KAWARI_COMMIT=unknown
COPY app/ /site/
USER root
RUN sed -i "s/%%COMMIT%%/${KAWARI_COMMIT}/g" /site/index.html \
 && chmod -R a+rX /site

FROM nginxinc/nginx-unprivileged:1.30.6-alpine-slim@sha256:5d8bb9437d74a600ec5dbf90c035451c724dc33eac8d3a71078f6f8612c345f6

LABEL org.opencontainers.image.source="https://github.com/herohade/kawari" \
      org.opencontainers.image.description="kawari: a private, self-hosted text diff tool" \
      org.opencontainers.image.licenses="AGPL-3.0-or-later"

COPY docker/nginx.conf /etc/nginx/nginx.conf
COPY --from=stamp /site/ /usr/share/nginx/html/

EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q --spider http://127.0.0.1:8080/healthz || exit 1

# Start nginx directly. The base image's entrypoint scripts rewrite the config
# at startup, which is neither needed nor possible on a read-only filesystem.
ENTRYPOINT ["nginx", "-g", "daemon off;"]
