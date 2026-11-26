import { createServer } from 'node:http';

createServer((request, response) => {
  response.writeHead(200, { 'content-type': 'text/html; charset=utf-8' });
  response.end('<!doctype html><title>Screenshot test</title><style>#details { display: none } #details:target { display: block }</style><h1>Home</h1><a href="#details">Details</a><p id="details">Details</p>');
}).listen(4174, '127.0.0.1');
