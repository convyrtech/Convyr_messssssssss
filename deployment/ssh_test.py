"""SSH connectivity test for deployment server."""
import paramiko, os

HOST = os.environ.get("DEPLOY_SSH_HOST", "")
USER = os.environ.get("DEPLOY_SSH_USER", "root")
PASS = os.environ.get("DEPLOY_SSH_PASSWORD", "")

if not HOST or not PASS:
    print("ERROR: Set DEPLOY_SSH_HOST and DEPLOY_SSH_PASSWORD environment variables")
    raise SystemExit(1)

ssh = paramiko.SSHClient()
ssh.set_missing_host_key_policy(paramiko.AutoAddPolicy())
ssh.connect(HOST, username=USER, password=PASS, timeout=30, banner_timeout=120)
print('CONNECTED')
i, o, e = ssh.exec_command('echo ok', timeout=10)
print(o.read().decode().strip())
ssh.close()
