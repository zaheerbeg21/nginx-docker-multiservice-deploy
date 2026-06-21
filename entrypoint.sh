#!/bin/bash
set -e

echo "=== Starting Odoo entrypoint ==="

# Fix volume permissions on every start (docker volumes mount as root)
if [ "$(stat -c %U /var/lib/odoo)" != "odoo" ]; then
    echo "Fixing /var/lib/odoo ownership..."
    chown -R odoo:odoo /var/lib/odoo
fi

if [ "$(stat -c %U /var/log/odoo)" != "odoo" ]; then
    echo "Fixing /var/log/odoo ownership..."
    chown -R odoo:odoo /var/log/odoo
fi

echo "=== Launching Odoo ==="
exec "$@"
