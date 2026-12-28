import json,subprocess,time,threading,os
from pathlib import Path
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
root=Path(__file__).resolve().parents[1]
os.environ['KUBECONFIG']=str(root/'.campus-config')
lock=threading.Lock()
state=dict(pods=[],history=[],total=0,errors=0,counts={},warning='')
def k(*args):
    return subprocess.check_output(['kubectl','--context','kind-campus','-n','campus','--request-timeout=6s',*args],text=True,timeout=8,stderr=subprocess.PIPE)
def pods():
    items=json.loads(k('get','pods','-l','app=campus','-o','json'))['items']
    return [dict(name=p['metadata']['name'],node=p['spec'].get('nodeName','Pending'),version=p['spec']['containers'][0]['image'].split(':')[-1],ready=any(c['type']=='Ready' and c['status']=='True' for c in p['status'].get('conditions',[])) and not p['metadata'].get('deletionTimestamp')) for p in items]
def probe():
    raw=k('exec','client','--','curl','-sS','-m','3','-w','\\n%{http_code} %{time_total}','http://campus/api/info')
    data,meta=raw.rstrip().rsplit('\n',1)
    code,sec=meta.split()
    obj=json.loads(data) if code=='200' else {}
    return dict(code=code,ms=round(float(sec)*1000),name=obj.get('instance','—'),version=obj.get('version','—'))
def poll():
    while True:
        try:
            group=pods()
            with lock: state.update(pods=group,warning='')
        except Exception:
            with lock: state.update(pods=[],warning='Нет данных от Kubernetes API')
        try: r=probe()
        except Exception: r=dict(code='Сбой пробы',ms=None,name='—',version='—')
        r['time']=time.strftime('%H:%M:%S')
        with lock:
            state['total']+=1
            if r['code']!='200': state['errors']+=1
            else: state['counts'][r['name']]=state['counts'].get(r['name'],0)+1
            state['history']=[r]+state['history'][:7]
        time.sleep(1)
class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path=='/state':
            with lock: payload=json.dumps(state).encode()
            fmt='application/json'
        elif self.path=='/':
            payload=Path(__file__).with_name('index.html').read_bytes()
            fmt='text/html; charset=utf-8'
        else: return self.send_error(404)
        self.send_response(200)
        self.send_header('Content-Type',fmt)
        self.send_header('Cache-Control','no-store')
        self.end_headers()
        self.wfile.write(payload)
    def log_message(self,*a): pass
if __name__=='__main__':
    http=ThreadingHTTPServer(('127.0.0.1',9090),Handler)
    threading.Thread(target=poll,daemon=True).start()
    print('http://127.0.0.1:9090',flush=True)
    http.serve_forever()
