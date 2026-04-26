# High Availability (HA) Load Balancer con Nginx y Keepalived

Este repositorio contiene la arquitectura, scripts y configuraciones necesarias para desplegar un Load Balancer de Alta Disponibilidad (HA) en servidores VPS (ej. Contabo, DigitalOcean, Linode).

## 🏗️ Arquitectura General

El sistema consta de dos nodos (Master y Backup) que comparten una única **Virtual IP (VIP)** gestionada por Keepalived. Nginx actúa como el balanceador de carga L7.

- **Frontend:** Escucha en puertos 80 y 443 (SSL offloading).
- **Enrutamiento (URL Maps):** Enruta `/api/` a un clúster de servidores y la ruta raíz `/` a otro.
- **Backend (Upstreams):** Usa algoritmos `least_conn` y `round-robin` con **chequeos de salud pasivos**.
- **Seguridad y DDoS:** Implementa Rate Limiting, Connection Limiting, y mitigaciones contra ataques Slowloris.
- **Observabilidad:** Emite los accesos en formato JSON compatible con stack moderno (Loki, Stackdriver, ELK).

---

## 🚀 Requisitos Previos

1. **Dos Servidores VPS** (Node 1 "Master" y Node 2 "Backup") preferiblemente con Ubuntu o Debian.
2. Una **Virtual IP (VIP) / Floating IP** compartida entre ambos servidores.
3. Servidores Backend (donde reside tu aplicación real).
4. Un Nombre de Dominio (FQDN) apuntando a tu VIP.
5. Acceso root a los servidores.

---

## 🛠️ Guía de Instalación Paso a Paso

Sigue estos pasos en **AMBOS NODOS** (Master y Backup).

### Paso 1: Ejecutar el script de instalación y Tuning
Copia y ejecuta el script `install_nginx_lb.sh`. Este script instalará las dependencias y optimizará el Kernel de Linux (sysctl) para soportar alto tráfico.
```bash
chmod +x install_nginx_lb.sh
sudo ./install_nginx_lb.sh
```

### Paso 2: Configurar Alta Disponibilidad (Keepalived)
Dependiendo del nodo en el que estés, copia el archivo correspondiente de Keepalived.

**En el Nodo Master:**
1. Copia `keepalived-master.conf` a `/etc/keepalived/keepalived.conf`
2. Edita el archivo y reemplaza:
   - `interface eth0` por el nombre de tu interfaz de red pública (ej. `eth0` o `ens18`). Usa el comando `ip a` para verificarlo.
   - `<YOUR_VIP_IP_HERE>` por tu IP Virtual/Flotante compartida.
3. Reinicia Keepalived: `sudo systemctl restart keepalived`

**En el Nodo Backup:**
1. Copia `keepalived-backup.conf` a `/etc/keepalived/keepalived.conf`
2. Repite los reemplazos del paso anterior.
3. Reinicia Keepalived: `sudo systemctl restart keepalived`

### Paso 3: Configurar Nginx Principal
Copia la configuración base de Nginx que incluye los ajustes de seguridad y observabilidad JSON.
1. Copia `nginx.conf` a `/etc/nginx/nginx.conf`
2. *Nota: Este archivo ya contiene las defensas anti-DDoS (Rate Limits, Conn Limits y Slowloris).*

### Paso 4: Configurar el Virtual Host (Load Balancer)
Aquí es donde configuras a dónde va tu tráfico.
1. Copia `loadbalancer.conf` a `/etc/nginx/sites-available/loadbalancer.conf`
2. Edita `/etc/nginx/sites-available/loadbalancer.conf` y reemplaza los placeholders:
   - `<BACKEND_API_IP_1>`, `<BACKEND_WEB_IP_1>`, etc., por las IPs privadas o públicas de tus servidores reales.
   - `<YOUR_DOMAIN.com>` por tu dominio real.
   - Si ya tienes certificados Let's Encrypt, actualiza las rutas `ssl_certificate` y `ssl_certificate_key`.
3. Activa la configuración creando un enlace simbólico:
   ```bash
   sudo ln -s /etc/nginx/sites-available/loadbalancer.conf /etc/nginx/sites-enabled/
   # Borra la configuración por defecto de Nginx si existe
   sudo rm /etc/nginx/sites-enabled/default
   ```

### Paso 5: Aplicar y Probar
Verifica que la sintaxis de Nginx es correcta y reinicia el servicio.
```bash
sudo nginx -t
sudo systemctl restart nginx
```

---

## 🛡️ Características de Seguridad y Rendimiento Incluidas

- **Tuning a Nivel SO:** Incremento masivo de descriptores de archivos y optimización del reciclaje de sockets TCP (`tcp_tw_reuse`).
- **SSL Endurecido:** Uso exclusivo de TLSv1.2/v1.3 con Ciphers modernos. Cabeceras HSTS activadas por defecto.
- **Rate Limiting:** Prevención de fuerza bruta (10 peticiones por segundo sostenidas por IP, con ráfagas permitidas según el endpoint).
- **Protección Slowloris:** Limitación del tiempo máximo de envío de cabeceras HTTP y cuerpo a 10 segundos.

## 🧪 Cómo probar el Failover (HA)
Para probar que tu configuración de alta disponibilidad funciona:
1. Haz ping continuo a tu VIP o refresca tu dominio web constantemente.
2. Entra al nodo **Master** y detén Nginx manualmente: `sudo systemctl stop nginx`.
3. Verás que Keepalived detecta la caída gracias a `vrrp_script` y automáticamente transfiere la IP al nodo **Backup**.
4. La web/API seguirá funcionando con menos de 1 o 2 segundos de interrupción.

## 📊 Observabilidad
Revisa el archivo `observability_guide.md` para entender cómo exportar los logs nativos en formato JSON estructurado hacia tus herramientas de monitoreo como Grafana Loki o Google Cloud Logging.
