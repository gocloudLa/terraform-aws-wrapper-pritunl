#!/bin/bash
exec > >(tee /var/log/user-data.log|logger -t user-data -s 2>/dev/console) 2>&1
sudo /usr/bin/apt update
/usr/bin/curl "https://s3.amazonaws.com/session-manager-downloads/plugin/latest/ubuntu_64bit/session-manager-plugin.deb" -o "session-manager-plugin.deb"
sudo dpkg -i session-manager-plugin.deb

## INSTALACION DESDE LAS FUENTES
sudo tee /etc/apt/sources.list.d/mongodb-org.list << EOF
deb [ signed-by=/usr/share/keyrings/mongodb-server-8.0.gpg ] https://repo.mongodb.org/apt/ubuntu noble/mongodb-org/8.0 multiverse
EOF

sudo tee /etc/apt/sources.list.d/openvpn.list << EOF
deb [ signed-by=/usr/share/keyrings/openvpn-repo.gpg ] https://build.openvpn.net/debian/openvpn/stable noble main
EOF

sudo tee /etc/apt/sources.list.d/pritunl.list << EOF
deb [ signed-by=/usr/share/keyrings/pritunl.gpg ] https://repo.pritunl.com/stable/apt noble main
EOF

sudo apt --assume-yes install gnupg

curl -fsSL https://www.mongodb.org/static/pgp/server-8.0.asc | sudo gpg -o /usr/share/keyrings/mongodb-server-8.0.gpg --dearmor --yes
curl -fsSL https://swupdate.openvpn.net/repos/repo-public.gpg | sudo gpg -o /usr/share/keyrings/openvpn-repo.gpg --dearmor --yes
curl -fsSL https://raw.githubusercontent.com/pritunl/pgp/master/pritunl_repo_pub.asc | sudo gpg -o /usr/share/keyrings/pritunl.gpg --dearmor --yes
sudo apt update
sudo apt --assume-yes install pritunl openvpn mongodb-org wireguard wireguard-tools

sudo ufw disable

sudo systemctl start pritunl mongod
sudo systemctl enable pritunl mongod

sudo apt -y install cron

for i in $(seq 1 60); do
  [ -f /etc/pritunl.conf ] && break
  sleep 5
done

sudo systemctl stop pritunl
python3 - << 'PYEOF'
import json
path = "/etc/pritunl.conf"
with open(path) as f:
    conf = json.load(f)
conf["mongodb_uri"] = "mongodb://localhost:27017/pritunl"
with open(path, "w") as f:
    json.dump(conf, f, indent=4)
    f.write("\n")
PYEOF

for i in $(seq 1 60); do
  nc -z localhost 27017 && break
  sleep 5
done
sudo systemctl start pritunl

# sudo pritunl default-password > /root/pass-admin.txt

sudo echo "$(crontab -l ; echo  '0 0 * * * mongodump --db=pritunl')" | crontab -
sudo echo "$(crontab -l ; echo  '10 0 * * * tar cf pritunldb.tar dump')" | crontab -
