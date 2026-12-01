#!/bin/sh
set -eu

PORT_VALUE="${PORT:-8080}"

echo "Listen ${PORT_VALUE}" > /etc/apache2/ports.conf
sed -i "s/<VirtualHost \*:[0-9]\+>/<VirtualHost *:${PORT_VALUE}>/g" /etc/apache2/sites-available/000-default.conf

exec apache2-foreground
