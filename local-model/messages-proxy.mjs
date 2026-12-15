// Local shim between dsh and llama-server: llama-server's streamed tool_use start event omits the
// Anthropic-spec `"input": {}` field, which dsh rejects as MALFORMED_RESPONSE. This adds it and
// forwards everything else unchanged. Usage: node messages-proxy.mjs [listenPort=8082] [upstream=http://127.0.0.1:8080]
import http from 'node:http'
const port = Number(process.argv[2] ?? 8082)
const upstream = new URL(process.argv[3] ?? 'http://127.0.0.1:8080')
const fix = line => {
  if (!line.startsWith('data: ') || !line.includes('"tool_use"')) return line
  try {
    const event = JSON.parse(line.slice(6))
    const block = event.content_block
    if (event.type === 'content_block_start' && block?.type === 'tool_use' && block.input === undefined) block.input = {}
    return 'data: ' + JSON.stringify(event)
  } catch { return line } // not JSON: forward untouched
}
http.createServer((req, res) => {
  const up = http.request({ host: upstream.hostname, port: upstream.port, path: req.url, method: req.method, headers: { ...req.headers, host: upstream.host } }, upRes => {
    res.writeHead(upRes.statusCode ?? 502, upRes.headers)
    if (!String(upRes.headers['content-type']).includes('text/event-stream')) return upRes.pipe(res)
    let buf = ''
    upRes.setEncoding('utf8')
    upRes.on('data', chunk => {
      buf += chunk
      const lines = buf.split('\n'); buf = lines.pop()
      for (const l of lines) res.write(fix(l) + '\n')
    })
    upRes.on('end', () => { if (buf) res.write(fix(buf)); res.end() })
  })
  up.on('error', err => { res.writeHead(502); res.end(String(err)) })
  req.pipe(up)
}).listen(port, '127.0.0.1', () => console.log(`messages-proxy on ${port} -> ${upstream.href}`))
