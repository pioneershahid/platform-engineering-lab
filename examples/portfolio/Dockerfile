# PHP and Apache image for the lab example. Actions builds it, and K3s consumes the reviewed digest.
ARG PHP_IMAGE=php:8.2-apache
FROM ${PHP_IMAGE}
LABEL org.opencontainers.image.source="https://github.com/pioneershahid/platform-engineering-lab"
COPY --chown=www-data:www-data examples/portfolio/index.php /var/www/html/index.php
EXPOSE 80
HEALTHCHECK --interval=30s --timeout=3s CMD php -r 'exit(@file_get_contents("http://127.0.0.1/") === false ? 1 : 0);'
