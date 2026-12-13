#!/bin/bash
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
for dep in python3 yt-dlp; do
  command -v "$dep" >/dev/null || { echo "Missing $dep. Install with Homebrew: brew install python yt-dlp deno"; exit 1; }
done
python3 - <<'PY'
import re, http.server, json, os, secrets, shutil, subprocess, threading, webbrowser
from pathlib import Path
from urllib.parse import urlsplit, parse_qs, urlencode

folder = Path.home() / "Downloads" / "Reel"
folder.mkdir(parents=True, exist_ok=True)
token = secrets.token_hex(24)
merge = bool(shutil.which("ffmpeg"))
lock = threading.Lock()
page = r"""<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Reel · Video downloader</title>
<style>
*{box-sizing:border-box}body{background:#f6f6f1;color:#202923;font:16px -apple-system,BlinkMacSystemFont,Arial,sans-serif;margin:0}
header,main{width:min(92%,720px);margin:auto}header,.row,.brand,button{display:flex;align-items:center;gap:12px}
header{justify-content:space-between;padding:34px 0;border-bottom:1px solid #dddeda}
.brand{font-size:24px;font-weight:750;letter-spacing:-1px}.brand svg{background:#164937;border-radius:11px;padding:7px}
small,p,#meta{color:#616c65;line-height:1.55}small{font-size:13px}
.dot{display:inline-block;background:#339568;border-radius:100%;width:8px;height:8px;margin-right:6px}
main{padding-top:clamp(48px,11vh,118px)}h1{font:normal clamp(42px,7vw,66px)/1.05 Georgia;letter-spacing:-.055em;margin:0}em{color:#176247}
p{margin:14px 0 30px}section{padding:24px;border-radius:20px;background:white;border:1px solid #dddfd8;box-shadow:0 8px 24px #36472a08}
label{display:block;font-size:14px;font-weight:600;margin-bottom:10px}
button,input,select{font:inherit;border-radius:11px;padding:15px;border:1px solid #ced4ce;min-width:0}
input,select{flex:1;background:#fafbf9;color:inherit}button{background:#164937;color:white;font-weight:600;cursor:pointer;justify-content:center;border-color:transparent}
button:hover{background:#24664e}button:disabled{opacity:.55;cursor:wait}#open{background:none;color:#18503f;padding:8px 0;font-size:14px}
footer{display:flex;justify-content:space-between;align-items:center;margin:12px 4px 28px;flex-wrap:wrap}
#result{border-top:1px solid #eee;margin-top:22px;padding-top:20px}h2{font-size:20px;margin:0 0 5px;overflow-wrap:anywhere}
#meta{font-size:14px;margin-bottom:20px}#status:not(:empty){margin-top:18px;overflow-wrap:anywhere;line-height:1.45}
progress{width:100%;accent-color:#176247;margin-top:15px}#status.bad{color:#a53526}
@media(max-width:560px){.row{flex-direction:column;align-items:stretch}section{padding:18px}header{padding:22px 0}}
</style>
<header><div class="brand"><svg width="38" height="38" viewBox="0 0 24 24" fill="none" stroke="#dfffad" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M6 4v12l10-6zM19 4v12m-3-3 3 3 3-3M4 20h16"/></svg>Reel</div><small><span class="dot"></span>Running locally</small></header>
<main><h1>Save a video <em>to your Mac.</em></h1>
<p>Paste a link from YouTube, Vimeo, or another supported site.</p>
<section><form id="form"><label for="url">Video link</label><div class="row"><input id="url" type="url" placeholder="https://…" required autocomplete="off" autofocus><button>Find video →</button></div></form>
<div id="vimeo" hidden style="margin-top:18px"><label for="browser">Vimeo sign-in</label>
<select id="browser" style="width:100%"><option value="">No browser access</option><option value="safari">Safari</option><option value="chrome">Chrome</option><option value="firefox">Firefox</option><option value="brave">Brave</option><option value="edge">Edge</option></select>
<small>If needed, sign in to Vimeo in the selected browser’s default profile, then click Find video. This lets yt-dlp read that profile’s cookies locally, including cookies for other sites. Your Mac may request permission. Use only for trusted Vimeo links.</small></div>
<div id="result" hidden><h2 id="title"></h2><div id="meta"></div>
<label for="quality">Video quality</label><div class="row"><select id="quality"><option value="0">Best available</option><option value="1080">Up to 1080p</option><option value="720">Up to 720p</option><option value="480">Up to 480p</option></select><button id="save">↓ Download video</button></div></div>
<progress id="bar" max="100" hidden></progress><div role="status" id="status"></div></section>
<footer><small>Saved to ~/Downloads/Reel</small><button id="open">Open folder ↗</button></footer>
<small>Only download videos you own or have permission to save. __MODE__</small></main>
<script>
const $=id=>document.getElementById(id),statusBox=$('status'),bar=$('bar')
function reset(){ $('result').hidden=true;statusBox.textContent='';bar.hidden=true }
$('url').oninput=()=>{
 reset(); $('browser').value='';$('vimeo').hidden=true
 try{const u=new URL($('url').value.trim());$('vimeo').hidden=!(u.protocol==='https:' && ['vimeo.com','www.vimeo.com','player.vimeo.com'].includes(u.hostname))}catch{}
}
$('browser').onchange=reset
async function run(action){
 const data={browser:$('browser').value,url:$('url').value.trim(),quality:$('quality').value}
 const busy=b=>document.querySelectorAll('input,button,select').forEach(el=>el.disabled=b)
 busy(true);statusBox.className='';bar.hidden=action==='open';bar.removeAttribute('value')
 statusBox.textContent=action==='info'?'Looking up video…':action==='save'?'Starting download…':''
 try{
 const res=await fetch('/'+action,{method:'POST',headers:{'X-Reel':'__TOKEN__','Content-Type':'application/json'},body:JSON.stringify(data)})
 if(!res.ok)throw Error('Session expired. Refresh this page.')
 let buffer='',done=false
 for await(const chunk of res.body.pipeThrough(new TextDecoderStream())){
 buffer+=chunk;const lines=buffer.split('\n');buffer=lines.pop()
 for(const line of lines){
 const msg=JSON.parse(line)
 if(msg.error)throw Error(msg.error)
 if(msg.title){$('title').textContent=msg.title;$('meta').textContent=msg.meta;$('result').hidden=false;statusBox.textContent=''}
 if(msg.progress){statusBox.textContent='Downloading · '+msg.progress;const n=parseFloat(msg.progress);if(Number.isFinite(n))bar.value=n}
 if(msg.saved)statusBox.textContent='Saved to Downloads/Reel · '+msg.saved
 if(msg.done)done=true
 }}
 if(!done)throw Error('Connection closed. Check the Reel window in Terminal.')
 }catch(e){statusBox.className='bad';statusBox.textContent=e.message}
 finally{busy(false);bar.hidden=true}
}
$('form').onsubmit=e=>{e.preventDefault();reset();run('info')}
$('save').onclick=()=>run('save')
$('open').onclick=()=>run('open')
</script></html>""".replace('__TOKEN__',token).replace('__MODE__','Separate audio and video tracks can be merged.' if merge else 'Using combined audio and video. Install FFmpeg for more quality options.')

def normalize(url):
    u=urlsplit(url)
    if u.scheme not in ('https','http') or not u.hostname or u.username is not None or any(c.isspace() for c in url):
        raise ValueError('Enter an HTTP or HTTPS video link.')
    if u.hostname in ('youtube.com','www.youtube.com','m.youtube.com','music.youtube.com') and u.path=='/watch':
        v=parse_qs(u.query).get('v')
        if v:return 'https://www.youtube.com/watch?'+urlencode({'v':v[0]})
    return url

base=['yt-dlp','--ignore-config','--no-playlist','--no-cache-dir','--socket-timeout','20','--no-warnings','--color','never']
def video_request(url,browser):
    u=urlsplit(url)
    args=base.copy()
    if browser:
        if (browser not in ('chrome','firefox','safari','brave','edge') or
            u.scheme!='https' or u.netloc.lower() not in ('vimeo.com','www.vimeo.com','player.vimeo.com')
            or not re.fullmatch(r'/(?:video/)?[0-9]+(?:/[a-zA-Z0-9]+)?/?',u.path)):
            raise ValueError('Use a direct HTTPS Vimeo video link with browser sign-in.')
        args+=['--cookies-from-browser',browser]
    if u.hostname in ('vimeo.com','www.vimeo.com','player.vimeo.com'):
        match=re.fullmatch(r'/(?:video/)?([0-9]+)(?:/([a-zA-Z0-9]+))?/?',u.path)
        if match:
            key=match[2] or parse_qs(u.query).get('h',[''])[0]
            if browser:
                url='https://vimeo.com/'+match[1]+('/'+key if re.fullmatch('[a-zA-Z0-9]+',key) else '')
            else:
                url='https://player.vimeo.com/video/'+match[1]+('?'+urlencode({'h':key}) if key else '')
    return url,args

def inspect_video(url,args):
    r=subprocess.run(args+['-J','--',url],capture_output=True,text=True,timeout=90)
    if r.returncode and 'web client only works when logged-in' in r.stderr:
        if '--cookies-from-browser' in args:
            raise ValueError('No active Vimeo login found. Check the selected browser’s default profile and sign in to Vimeo there.')
        raise ValueError('Vimeo requested sign-in. Check the full share link or select a signed-in browser above and try again.')
    if r.returncode:raise ValueError(r.stderr.strip()[-450:] or 'Could not read this video.')
    d=json.loads(r.stdout)
    if d.get('entries') is not None or d.get('is_live'):raise ValueError('Use a single recorded video link.')
    duration=int(d.get('duration') or 0)
    details=[d.get('uploader'),d.get('extractor_key'),f'{duration//60}:{duration%60:02}' if duration else None]
    return dict(title=d.get('title') or 'Video',meta=' · '.join(filter(None,details)))

def download(url,q,send,options):
    if q not in ('0','480','720','1080'):raise ValueError('Invalid quality.')
    cap='' if q=='0' else '[height<='+q+']'
    fmt=('bv'+cap+'+ba/' if merge else '')+'b'+cap
    args=options+['--newline','--progress','--progress-template','download:P%(progress._percent_str)s','--print','after_move:F%(filepath)s','--no-simulate','--no-overwrites','-P',str(folder),'-o','%(title).130B [%(id)s].%(ext)s','-f',fmt,'-S','res,ext:mp4:m4a','--',url]
    last='';saved=None
    with subprocess.Popen(args,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True) as proc:
        for line in proc.stdout:
            if line.startswith('P'):send(progress=line[1:].strip())
            elif line.startswith('F'):saved=Path(line[1:].rstrip())
            elif 'ERROR:' in line:last=line.strip()
        if proc.wait() or not saved or not saved.is_file():
            raise ValueError(last[-450:] or 'No matching file. Try Best available or install FFmpeg.')
    send(saved=saved.name)

class Handler(http.server.BaseHTTPRequestHandler):
    def valid(self):
        return self.headers.get('Host')==address
    def do_GET(self):
        if not self.valid() or self.path!='/':return self.send_error(404)
        self.send_response(200)
        self.send_header('Content-Type','text/html; charset=utf-8')
        self.send_header('Cache-Control','no-store')
        self.send_header('X-Frame-Options','DENY')
        self.end_headers()
        self.wfile.write(page.encode())
    def do_POST(self):
        if not self.valid() or self.headers.get('X-Reel')!=token or self.path not in ('/info','/save','/open'):return self.send_error(403)
        size=int(self.headers.get('Content-Length','0'))
        if not 0<size<=16384:return self.send_error(400)
        self.send_response(200)
        self.send_header('Content-Type','application/x-ndjson')
        self.end_headers()
        def send(**data):
            self.wfile.write((json.dumps(data)+'\n').encode())
        try:
            data=json.loads(self.rfile.read(size))
            if self.path=='/open':subprocess.run(['open',str(folder)],check=True)
            else:
                url,args=video_request(normalize(data['url']),data.get('browser',''))
                if self.path=='/info':send(**inspect_video(url,args))
                elif lock.acquire(False):
                    try:
                        inspect_video(url,args)
                        download(url,data['quality'],send,args)
                    finally:lock.release()
                else:raise ValueError('Another download is in progress.')
            send(done=True)
        except subprocess.TimeoutExpired:send(error='Video lookup timed out. Check the link and try again.')
        except Exception as e:send(error=str(e) or 'Unable to process this video.')

with http.server.ThreadingHTTPServer(('127.0.0.1',0),Handler) as server:
    address='127.0.0.1:'+str(server.server_port)
    print('Reel is running at http://'+address+'   Press Control-C to stop.')
    webbrowser.open('http://'+address)
    try:server.serve_forever()
    except KeyboardInterrupt:pass
PY
