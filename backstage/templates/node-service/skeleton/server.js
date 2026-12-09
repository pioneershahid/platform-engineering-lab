const http = require('node:http');

const server = http.createServer((request, response) => {
  if (request.url === '/healthz') {
    response.writeHead(200, { 'content-type': 'text/plain' });
    response.end('ok');
    return;
  }

  response.writeHead(200, { 'content-type': 'application/json' });
  response.end(
    JSON.stringify({
      service: process.env.SERVICE_NAME || 'api-service',
      message: 'Hello from the platform Golden Path',
    }),
  );
});

server.listen(3000, '0.0.0.0');
