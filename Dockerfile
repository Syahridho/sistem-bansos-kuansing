FROM php:8.3-fpm-alpine AS base
ADD https://github.com/mlocati/docker-php-extension-installer/releases/latest/download/install-php-extensions /usr/local/bin/
RUN chmod +x /usr/local/bin/install-php-extensions \
 && install-php-extensions pdo_mysql gd zip bcmath intl opcache redis
WORKDIR /var/www/html

FROM base AS vendor
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer
COPY . .
RUN composer install --no-dev --optimize-autoloader --no-interaction

FROM node:22-alpine AS assets
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
COPY --from=vendor /var/www/html/vendor ./vendor
RUN npm run build

FROM base AS app
COPY --from=vendor --chown=www-data:www-data /var/www/html .
COPY --from=assets /app/public/build ./public/build
USER www-data
CMD ["sh", "-c", "php artisan config:cache && php-fpm"]

FROM nginx:1.28-alpine AS web
COPY docker/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=app /var/www/html/public /var/www/html/public
RUN rm -rf /var/www/html/public/storage \
 && ln -s /var/www/html/storage/app/public /var/www/html/public/storage
