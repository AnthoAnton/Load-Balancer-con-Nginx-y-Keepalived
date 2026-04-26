#!/bin/bash
# Script de instalación para Nginx y Keepalived en Contabo VPS (Ubuntu/Debian)
# Este script automatiza la instalación y optimiza el sistema para alto rendimiento.

set -e

echo "=============================================="
echo " Instalando Nginx y Keepalived..."
echo "=============================================="
# Actualizar repositorios e instalar paquetes
apt-get update
apt-get install -y nginx keepalived curl jq

echo "=============================================="
echo " Configurando Tuning del Sistema (sysctl)..."
echo "=============================================="

# Backup del archivo sysctl
cp /etc/sysctl.conf /etc/sysctl.conf.bak

# Aplicar configuraciones de red para Load Balancing de alto tráfico
cat <<EOF > /etc/sysctl.d/99-lb-tuning.conf
# Incrementar el número de descriptores de archivos disponibles
fs.file-max = 2097152

# Permitir reuso de sockets en estado TIME_WAIT (útil para muchos upstreams)
net.ipv4.tcp_tw_reuse = 1

# Ajustar el rango de puertos locales para permitir más conexiones salientes
net.ipv4.ip_local_port_range = 1024 65535

# Aumentar la cola de conexiones TCP entrantes (backlog)
net.core.somaxconn = 65535
net.ipv4.tcp_max_syn_backlog = 65535

# Reducir el tiempo en el que los sockets permanecen en TIME_WAIT
net.ipv4.tcp_fin_timeout = 15

# Permitir binding a IPs no locales (requerido para la VIP de Keepalived)
net.ipv4.ip_nonlocal_bind = 1
EOF

# Aplicar cambios
sysctl -p /etc/sysctl.d/99-lb-tuning.conf

echo "=============================================="
echo " Ajustando límites de descriptores de archivos para el usuario Nginx..."
echo "=============================================="
mkdir -p /etc/systemd/system/nginx.service.d/
cat <<EOF > /etc/systemd/system/nginx.service.d/override.conf
[Service]
LimitNOFILE=1048576
EOF

systemctl daemon-reload
systemctl restart nginx
systemctl enable nginx
systemctl enable keepalived

echo "=============================================="
echo " Instalación y Tuning Completados exitosamente."
echo " Por favor, copie los archivos de configuración generados a:"
echo " - Nginx: /etc/nginx/nginx.conf y /etc/nginx/sites-available/"
echo " - Keepalived: /etc/keepalived/keepalived.conf"
echo "=============================================="
