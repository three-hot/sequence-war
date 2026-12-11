'use strict';
const http=require('node:http'),fs=require('node:fs'),path=require('node:path');
const root=__dirname,types={'.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.json':'application/json; charset=utf-8','.png':'image/png','.gif':'image/gif'};
const server=http.createServer((req,res)=>{let p;try{p=path.resolve(root,'.'+decodeURIComponent(new URL(req.url,'http://localhost').pathname));}catch{res.writeHead(400);return res.end('Bad request')}
if(p!==root&&!p.startsWith(root+path.sep)){res.writeHead(403);return res.end('Forbidden')}if(p===root)p=path.join(root,'index.html');fs.readFile(p,(e,data)=>{res.writeHead(e?404:200,{'Content-Type':types[path.extname(p)]||'application/octet-stream','Cache-Control':'no-store'});res.end(e?'Not found':data)})});
server.listen(Number(process.env.PORT)||0,'127.0.0.1',()=>console.log(`RUN_PREVIEW_URL=http://127.0.0.1:${server.address().port}/`));
