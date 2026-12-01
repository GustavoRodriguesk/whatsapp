FROM php:8.3-apache

# Dependencias de sistema e extensoes PHP necessarias (PDO MySQL, mbstring, zip, intl)
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates \
        git \
        unzip \
        libicu-dev \
        libonig-dev \
        libzip-dev \
    && docker-php-ext-install -j"$(nproc)" pdo pdo_mysql mbstring intl opcache \
    && a2enmod rewrite headers setenvif \
    && rm -rf /var/lib/apt/lists/*

# Configuracao recomendada de producao do PHP
RUN mv "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini"

# Instala Composer oficial
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

WORKDIR /var/www/html

# Instala dependencias PHP primeiro para aproveitar cache de camadas
COPY composer.json ./
RUN composer install --no-dev --no-interaction --optimize-autoloader

# Copia o codigo da API
COPY public ./public
COPY src ./src
COPY docker/apache-vhost.conf /etc/apache2/sites-available/000-default.conf
COPY docker/entrypoint.sh /usr/local/bin/entrypoint.sh

RUN sed -i 's/\r$//' /usr/local/bin/entrypoint.sh \
    && chmod +x /usr/local/bin/entrypoint.sh \
    && chown -R www-data:www-data /var/www/html

ENV PORT=8080
EXPOSE 8080

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
