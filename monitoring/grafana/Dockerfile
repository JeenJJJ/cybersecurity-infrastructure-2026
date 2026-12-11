# Grafana : tableau de bord Suricata (alertes, Loki) + SNMP (état des services, Prometheus)
FROM grafana/grafana-oss:12.4.3

COPY provisioning /etc/grafana/provisioning
COPY dashboards /etc/grafana/dashboards

ENV GF_USERS_ALLOW_SIGN_UP=false \
    GF_AUTH_ANONYMOUS_ENABLED=false \
    GF_AUTH_DISABLE_LOGIN_FORM=false \
    GF_SECURITY_DISABLE_GRAVATAR=true \
    GF_SECURITY_COOKIE_SAMESITE=strict \
    GF_ANALYTICS_REPORTING_ENABLED=false \
    GF_ANALYTICS_CHECK_FOR_UPDATES=false \
    GF_ANALYTICS_CHECK_FOR_PLUGIN_UPDATES=false \
    GF_NEWS_NEWS_FEED_ENABLED=false \
    GF_DASHBOARDS_DEFAULT_HOME_DASHBOARD_PATH=/etc/grafana/dashboards/cyberinfra.json

EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=5s CMD wget -q -O /dev/null http://127.0.0.1:3000/api/health || exit 1
