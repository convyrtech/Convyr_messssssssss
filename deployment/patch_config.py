"""Patch mautrix-telegram config on remote server via raw socket SSH."""
import paramiko, socket, re, time, os, sys

HOST = os.environ.get("DEPLOY_SSH_HOST", "YOUR_SERVER_IP")
USER = 'root'
PASS = os.environ.get("DEPLOY_SSH_PASSWORD", "")
CONFIG = '/opt/convyr/mautrix-telegram/config.yaml'

if not PASS:
    print("ERROR: Set DEPLOY_SSH_PASSWORD environment variable")
    sys.exit(1)

def ssh_connect():
    sock = socket.create_connection((HOST, 22), timeout=30)
    t = paramiko.Transport(sock)
    t.connect(username=USER, password=PASS)
    return t, sock

def ssh_exec(t, cmd, timeout=60):
    chan = t.open_session()
    chan.settimeout(timeout)
    chan.exec_command(cmd)
    out = b''
    while True:
        try:
            data = chan.recv(65536)
            if not data:
                break
            out += data
        except socket.timeout:
            break
    chan.close()
    return out.decode('utf-8', errors='replace').strip()

def sftp_read(t, path):
    sftp = paramiko.SFTPClient.from_transport(t)
    with sftp.file(path, 'rb') as f:
        data = f.read()
    sftp.close()
    return data.decode('utf-8')

def sftp_write(t, path, content):
    sftp = paramiko.SFTPClient.from_transport(t)
    with sftp.file(path, 'wb') as f:
        f.write(content.encode('utf-8'))
    sftp.close()

# Step 1: Download config
print('1. Downloading config...')
t, sock = ssh_connect()
config = sftp_read(t, CONFIG)
t.close(); sock.close()
print(f'   Got {len(config)} chars')

# Step 2: Patch
print('2. Patching...')
config = config.replace('address: https://example.com', 'address: http://synapse:8008')
config = config.replace('domain: example.com', 'domain: prsloy.ru')
config = config.replace('address: http://localhost:29317', 'address: http://mautrix-telegram:29317')
config = re.sub(r'database: postgres://.*', 'database: postgres://synapse:' + os.environ.get("POSTGRES_PASSWORD", "POSTGRES_PASSWORD") + '@postgres/mautrix_telegram', config, count=1)
config = re.sub(r'(    api_id:)\s*$', r'\1 ' + os.environ.get("TELEGRAM_API_ID", "YOUR_TELEGRAM_API_ID"), config, flags=re.MULTILINE)
config = re.sub(r'(    api_hash:)\s*$', r'\1 ' + os.environ.get("TELEGRAM_API_HASH", "YOUR_TELEGRAM_API_HASH"), config, flags=re.MULTILINE)
config = config.replace('federate_rooms: true', 'federate_rooms: false')
config = config.replace('"public.example.com": "user"', '"prsloy.ru": "full"')
config = re.sub(r'\n\s+"example\.com": "full"\n', '\n', config)
config = config.replace('"@admin:example.com": "admin"', '"@paxalb:prsloy.ru": "admin"')
config = config.replace('example.com: https://example.com', 'prsloy.ru: http://synapse:8008')
config = config.replace('example.com: foobar', 'prsloy.ru: eceed5de522c1086636d76d7d8aa1f65a4d754995c44af6ea76a353a74bf27d5')
# Clean leftover empty prsloy lines
config = re.sub(r'\n(\s+prsloy\.ru:\s*\n)+', '\n', config)

_api_id = os.environ.get("TELEGRAM_API_ID", "")
_api_hash = os.environ.get("TELEGRAM_API_HASH", "")
_pg_pwd = os.environ.get("POSTGRES_PASSWORD", "")
_asserts = ['"prsloy.ru": "full"']
if _api_id:
    _asserts.append(f'api_id: {_api_id}')
if _api_hash:
    _asserts.append(f'api_hash: {_api_hash}')
if _pg_pwd:
    _asserts.append(f'synapse:{_pg_pwd[:12]}')
for check in _asserts:
    assert check in config, f'MISSING: {check}'
print('   All patches verified')

# Step 3: Upload
print('3. Uploading...')
time.sleep(2)
t, sock = ssh_connect()
sftp_write(t, CONFIG, config)
# Delete old registration
ssh_exec(t, 'rm -f /opt/convyr/mautrix-telegram/registration.yaml')
t.close(); sock.close()
print('   Done')

# Step 4: Generate registration
print('4. Generating registration...')
time.sleep(2)
t, sock = ssh_connect()
result = ssh_exec(t, 'docker run --rm -v /opt/convyr/mautrix-telegram:/data dock.mau.dev/mautrix/telegram:v0.15.3 2>&1', timeout=60)
print(f'   {result.split(chr(10))[-1]}')
t.close(); sock.close()

# Step 5: Restart
print('5. Restarting services...')
time.sleep(2)
t, sock = ssh_connect()
result = ssh_exec(t, 'cd /opt/convyr && docker compose up -d 2>&1 && sleep 3 && docker compose restart synapse 2>&1', timeout=90)
for line in result.split('\n')[-5:]:
    print(f'   {line}')
t.close(); sock.close()

# Step 6: Check logs
print('6. Checking logs...')
time.sleep(8)
t, sock = ssh_connect()
logs = ssh_exec(t, 'cd /opt/convyr && docker compose logs mautrix-telegram --tail 8 2>&1', timeout=15)
print(logs)
t.close(); sock.close()

print('\n=== DONE ===')
