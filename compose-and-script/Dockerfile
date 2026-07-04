FROM nginx:1.27-alpine

COPY app/index.template.html /opt/demo/index.template.html
COPY app/start.sh /usr/local/bin/start-demo

RUN chmod +x /usr/local/bin/start-demo

EXPOSE 80

ENTRYPOINT ["/usr/local/bin/start-demo"]
