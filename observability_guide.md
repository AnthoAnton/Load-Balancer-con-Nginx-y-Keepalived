# Guía de Observabilidad y Health Checks en Nginx

Este documento describe cómo integrar el sistema de Load Balancing de Nginx con herramientas de observabilidad tipo Stackdriver / Google Cloud Logging, y cómo implementar o simular *Active Health Checks* en la versión Open Source de Nginx.

## 1. Integración de Logs en Formato JSON

En la configuración `nginx.conf`, hemos configurado un `log_format` en formato JSON (`json_combined`). Esto es crucial para la observabilidad en arquitecturas de microservicios o cloud-native.

### Por qué usar JSON:
Herramientas como ElasticSearch, Google Cloud Logging, Datadog o Grafana Loki pueden analizar (parsear) archivos JSON nativamente, permitiendo filtrar búsquedas por variables estructuradas (ej. `upstream_response_time > 0.5s` o `status >= 500`).

### Herramientas recomendadas para ingestión (Agents):
- **Promtail:** Si vas a enviar logs a Grafana Loki.
- **Fluentd / Fluent Bit:** Muy popular en ecosistemas Kubernetes y soportado nativamente por Google Cloud Operations (Stackdriver).
- **Filebeat:** Si utilizas el stack de Elastic (ELK).

### Ejemplo de configuración para Promtail (`promtail-config.yaml`):
```yaml
scrape_configs:
- job_name: nginx_logs
  static_configs:
  - targets:
      - localhost
    labels:
      job: nginx_access_log
      __path__: /var/log/nginx/access.json
  pipeline_stages:
  - json:
      expressions:
        status: status
        request_time: request_time
        upstream_addr: upstream_addr
```

## 2. Active Health Checks vs Passive Health Checks

GCP Cloud Load Balancing realiza **Active Health Checks** (envía peticiones activas continuamente al backend en un puerto/ruta especificada para verificar que responda con HTTP 200). 

**Nginx Open Source** soporta de manera nativa **Passive Health Checks** (monitorea el tráfico de los usuarios en tiempo real y marca el servidor como 'down' si falla un número `max_fails` de veces en un lapso `fail_timeout`).

### Cómo Simular Active Health Checks en Nginx Open Source

Nginx Plus trae Active Health Checks nativos. Para la versión gratuita (Open Source), tienes estas 3 opciones:

#### Opción 1: Módulo de Terceros (Recomendado para Producción Avanzada)
Compilar Nginx con el módulo **`nginx_upstream_check_module`**.
Este módulo añade chequeos activos asíncronos muy similares a HAProxy y Nginx Plus.
*Ejemplo (si compilas con el módulo):*
```nginx
upstream api_backend {
    server 192.168.1.10:8080;
    server 192.168.1.11:8080;
    check interval=3000 rise=2 fall=3 timeout=1000 type=http;
    check_http_send "HEAD /health HTTP/1.0\r\n\r\n";
    check_http_expect_alive http_2xx http_3xx;
}
```

#### Opción 2: Usar un Script Bash (Cron) y la API dinámica (o recargar config)
Escribir un script que haga `curl` a tus backends cada minuto. Si un backend falla, el script edita temporalmente la configuración de Nginx (cambiando `server IP;` a `server IP down;`) y ejecuta `systemctl reload nginx` (Zero-Downtime Reload).

#### Opción 3: OpenResty / Lua
Usar **OpenResty** (una distribución de Nginx con soporte para Lua incrustado) y el módulo `lua-resty-healthcheck`. Requiere cambiar el binario de Nginx por OpenResty, pero permite cheques activos puros sin compilar desde código fuente ni depender de módulos externos parcheados.

---
**Conclusión para tu entorno:**
Empieza probando los Passive Health Checks incluidos en `loadbalancer.conf` (`max_fails=3 fail_timeout=15s`). Para la mayoría de los casos de uso, provee suficiente redundancia y failover sin la complejidad adicional.
