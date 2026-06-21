FROM odoo:16
USER root

# System dependencies: LDAP auth, SSL, build tools
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    gcc \
    python3-dev \
    libldap2-dev \
    libsasl2-dev \
    libssl-dev \
    && rm -rf /var/lib/apt/lists/*

# Python dependencies for custom addons
COPY ./requirements.txt /tmp/requirements.txt
RUN pip3 install --no-cache-dir -r /tmp/requirements.txt

# Odoo configuration
COPY ./odoo.conf /etc/odoo/odoo.conf

# Custom addons
COPY ./custom_addons /mnt/extra-addons/custom_addons

# Fix permissions
RUN mkdir -p /var/lib/odoo/sessions /var/log/odoo \
    && chown -R odoo:odoo /var/lib/odoo /var/log/odoo \
    && chown -R odoo:odoo /mnt/extra-addons /etc/odoo

# Entrypoint for permission fixes on volume mount
COPY ./entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

USER odoo
ENTRYPOINT ["/entrypoint.sh"]
CMD ["odoo"]
