# Serveur Web Apache : sert les fichiers déposés sur le serveur SFTP (SFTPGo)
# et publie l'interface web de SFTPGo via un reverse proxy sur /sftpgo
FROM httpd:2.4-alpine

RUN sed -i \
      -e 's/^#\(LoadModule proxy_module \)/\1/' \
      -e 's/^#\(LoadModule proxy_http_module \)/\1/' \
      -e 's/^#\(LoadModule headers_module \)/\1/' \
      /usr/local/apache2/conf/httpd.conf \
 && echo 'Include conf/extra/security.conf' >> /usr/local/apache2/conf/httpd.conf \
 && rm -rf /usr/local/apache2/htdocs/*

COPY conf/security.conf /usr/local/apache2/conf/extra/security.conf

EXPOSE 80
HEALTHCHECK --interval=30s --timeout=5s CMD wget -q -O /dev/null http://127.0.0.1/ || exit 1
