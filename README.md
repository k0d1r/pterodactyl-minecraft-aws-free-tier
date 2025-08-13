# AWS Free Tier ile Pterodactyl (Panel + Wings) ve Minecraft (Paper)

Bu proje, AWS Free Tier (t2.micro, Ubuntu 22.04 LTS, 30 GB gp2) üzerinde tek bir EC2 ile Pterodactyl panel ve wings kurulumunu Terraform + Ansible ile otomatikleştirir. Panel, Caddy reverse proxy ile çalışır; domain yoksa IP üzerinden (HTTP), domain varsa Let’s Encrypt (HTTPS) ile sunulur. Panel üzerinden PaperMC sunucusu hızla oluşturabilirsiniz.Domain yoksa IP üzerinden HTTP, domain isterseniz Cloudflare DNS ile Let’s Encrypt desteklidir.

![Mimari](docs/screenshots/architecture.png)


## Özellikler
- Tek EC2 (t2.micro) üzerinde Panel + Wings
- Docker + Compose ile panel, MariaDB ve Redis
- Caddy reverse proxy, otomatik Let’s Encrypt (Cloudflare DNS only ile)
- UFW temel güvenlik kuralları (22/80/443/25565)
- Swap (2 GB, değiştirilebilir)

## Önkoşullar
- AWS hesabı (Free Tier aktif)
- Yerel makinede:
  - Terraform >= 1.3
  - Ansible
  - AWS CLI (`aws configure` ile profil oluşturun)
  - OpenSSH (SSH anahtarı)
- Bir SSH public key (örn: `~/.ssh/id_rsa.pub`)

## Değiştirilecek Alanlar (Çok Önemli)
Bu alanları düzenlemeden kuruluma başlamayın:

- `terraform/variables.tf`
  - `ssh_public_key_path`: Public key dosyanız (ör: `~/.ssh/id_rsa.pub`)
  - `aws_region`: Varsayılan `us-east-1`
  - `aws_profile`: Varsayılan `default`
  - `instance_name`: Varsayılan `isen-panel` (etiket/hostname)
- `ansible/inventory.ini`
  - `ansible_host`: Terraform çıktı IP’si ile değiştirin
- `ansible/group_vars/all.yml`
  - `use_domain_panel`: `false` ise panel IP ile http çalışır
  - `use_domain_wings`: `true` ise wings domain ile https çalışır
  - `panel_domain`, `wings_domain`, `ssl_email` (domain kullanacaksanız doldurun)
  - Veritabanı: `db_password`, `db_root_password` (güçlü şifreler)
  - Panel admin (opsiyonel): `panel_admin_create: true` ve admin alanları
  - Wings: `wings_token_id`, `wings_token`, `wings_uuid` (panelde Node oluşturduktan sonra)
  - SMTP: `mail_mailer`, `mail_host`, `mail_port`, `mail_username`, `mail_password`, `mail_encryption`, `mail_from_address`, `mail_from_name`
  - Opsiyonel: `open_wings_ports` (SFTP:2022 ve API:8080 için UFW açılır)

## Hızlı Başlangıç
1) AWS kimlik bilgilerinizi repoya koymayın; yerelde profil oluşturun:
```bash
aws configure --profile default
```
2) Terraform ile kaynakları oluşturun:
```bash
cd terraform
terraform init
terraform plan -out tfplan
terraform apply -auto-approve tfplan
```
3) Terraform çıktılarından IP ve SSH komutunu alın:
```bash
terraform output instance_public_ip
terraform output -raw ssh_command
```
4) DNS (opsiyonel, Cloudflare): `panel` ve `wings` A kayıtlarını EC2 IP’ye yönlendirin; “DNS only”.
5) Ansible ile kurulum:
```bash
cd ../ansible
ansible-playbook -i inventory.ini playbook.yml
```
6) Panele erişim:
- Domain yoksa: `http://<EC2_PUBLIC_IP>`
- Domain varsa: `https://panel.domain` (Let’s Encrypt otomatik)

## Terraform Detayları
- `terraform/main.tf`
  - EC2 t2.micro (Ubuntu 22.04 LTS resmi AMI), 30 GB gp2
  - Security Group: 22/80/443/25565 açık
  - SSH Key Pair oluşturur (public key dosyanızdan)
  - Etiketler Türkçe (`Proje`, `Ortam`, `Aciklama`), isim `isen-panel`, SG adı `isen-panel-sg`
- `terraform/variables.tf`
  - `allowed_cidrs`: Varsayılan `0.0.0.0/0`. Güvenlik için kendi IP’niz ile sınırlandırabilirsiniz.
- `terraform/outputs.tf`
  - Public IP ve DNS, pratik SSH komutu

## Ansible Detayları
- `ansible/playbook.yml`
  - Roller: `common`, `pterodactyl_panel`, `pterodactyl_wings`
- `roles/common`
  - Docker Engine, Compose plugin
  - Caddy kurulumu ve servis
  - UFW kuralları (22/80/443/25565 allow) ve enable
  - Swap (varsayılan 2048 MB)
  - Timezone (varsayılan `Europe/Istanbul`)
- `roles/pterodactyl_panel`
  - Docker Compose: panel + mariadb + redis (panel 127.0.0.1:8081)
  - Caddy config: 
    - `use_domain_panel: true` → `panel_domain` için HTTPS reverse proxy
    - `use_domain_panel: false` → `:80` sanal host ile IP üzerinden HTTP
  - Laravel scheduler cron
  - Opsiyonel admin kullanıcı oluşturma (değişkenler ile)
  - Queue worker servisi (queue): `php artisan queue:work` sürekli çalışır (e‑posta ve arka plan işleri için)
- `roles/pterodactyl_wings`
  - Wings binary (son sürüm) + systemd service
  - Config template (`config.yml.j2`) panelde oluşturulan tokenlar ile
  - `wings_autostart: true` ise servis otomatik başlar

## Domain ve SSL (Cloudflare)
- Panel: `panel.domain` → EC2 IP (A kaydı). İlk kurulumda “DNS only”.
- Wings: `wings.domain` → EC2 IP (A kaydı). “DNS only”.
- Sertifikalar alındıktan sonra isterseniz Cloudflare “Proxied” açılabilir (opsiyonel).
- Caddy, HTTP-01 challenge için 80/443’ün dış dünyaya açık olması gerekir (SG ve UFW açık).
 - Cloudflare SSL/TLS modu: Proxied kullanacaksanız “Full (strict)” önerilir. Sertifika alma aşamasında “DNS only” bırakın; aksi halde doğrulama başarısız olabilir.

## Panel Kurulumu Sonrası
- Giriş: Otomatik admin oluşturduysanız `panel_admin_email` ile giriş yapın.
- Eğer admini otomatik oluşturmadıysanız, aşağıdaki komut ile oluşturabilirsiniz:
```bash
docker compose -f /opt/pterodactyl/docker-compose.yml exec -T panel \
  php artisan p:user:make --email="EMAIL" --username="USERNAME" \
  --name="DISPLAY NAME" --password="STRONGPASS" --admin=1 --no-interaction
```
- Panelde sırasıyla Location ve Node oluşturun.
- Node ayarları:
  - Name: `node-1`
  - FQDN: `wings.domain` (domain yoksa IP + http mimarisi gerekir)
  - Scheme: `https` (domain varsa), `http` (domain yoksa)
  - Behind proxy: işaretli
- Node → Configuration’dan `wings_token_id`, `wings_token`, `wings_uuid` alın ve `ansible/group_vars/all.yml` içine yazın. Ardından playbook’u tekrar çalıştırın.

## PaperMC Sunucusu Oluşturma
- Panel → Nests/Eggs → Minecraft: Paper (panelinizde mevcut değilse resmi yumurtaları import edebilirsiniz)
- Servers → Create New
  - Egg: Minecraft Paper
  - Node: `node-1`
  - Allocation: 25565
  - RAM: 1024 MB (t2.micro’da önerilir)
  - Sunucu adı: `isen` (talebiniz doğrultusunda)
  - Start ile başlatın

## Portlar ve Ağ
- AWS Security Group: 22, 80, 443, 25565 açık
- UFW: 22, 80, 443, 25565 allow
- Wings SFTP (2022) varsayılan olarak açılmıyor. Gerekirse hem UFW hem SG’de 2022’yi ayrıca açın.
 - `open_wings_ports: true` yaparsanız UFW’de 2022 ve 8080 otomatik açılır (güvenlik gereksinimlerinize göre karar verin).

## SMTP / E‑posta
- Parola sıfırlama ve bildirimler için SMTP ayarlayın: `ansible/group_vars/all.yml` içindeki `MAIL_*` değişkenleri.
- Örnek (TLS/587):
  - `mail_mailer: smtp`
  - `mail_host: smtp.example.com`
  - `mail_port: 587`
  - `mail_username: youruser`
  - `mail_password: yourpass`
  - `mail_encryption: tls`
  - `mail_from_address: no-reply@example.com`
  - `mail_from_name: Pterodactyl Panel`
- Panelde e‑posta testi: Users → şifre sıfırlama veya mail test komutları/logları ile doğrulayın.

## Maliyet ve Optimizasyon (Free Tier)
- t2.micro + 30 GB gp2 Free Tier uyumludur
- Kullanmadığınızda EC2’yi Stop edin
- Gereksiz EBS, EIP, snapshot ve log birikimi tutmayın
- Paper eklenti sayısını düşük tutun, RAM’i makul seviyede kullanın

## Güncelleme
- Panel güncelleme:
```bash
ssh ubuntu@<EC2_IP>
cd /opt/pterodactyl
sudo docker compose pull
sudo docker compose up -d
sudo docker compose exec -T panel php artisan migrate --force
```
- Wings güncelleme:
```bash
sudo systemctl stop wings
sudo curl -L -o /usr/local/bin/wings https://github.com/pterodactyl/wings/releases/latest/download/wings_linux_amd64
sudo chmod +x /usr/local/bin/wings
sudo systemctl start wings
```
- Ansible ile yapılandırma değişikliklerini tekrar uygulayabilirsiniz:
```bash
ansible-playbook -i ansible/inventory.ini ansible/playbook.yml
```

### Node/Wings (domain yoksa HTTP)
- Locations → Add: Primary
- Nodes → Create:
  - Name: node-1
  - FQDN: <EC2_IP>
  - Scheme: HTTP
  - Daemon Port: 8080, SFTP: 2022
- Nodes → node-1 → Configuration: `config.yml` içeriğini sunucuya koyun:
```bash
sudo mkdir -p /etc/pterodactyl /var/lib/pterodactyl/volumes
sudo tee /etc/pterodactyl/config.yml >/dev/null <<'YAML'
# Panelden aldığınız config.yml içeriği
YAML
sudo systemctl enable --now wings
```
- “Check” ile reachable olmalı.

### Allocation ve PaperMC
- Node → Allocations: 25565 ekleyin.
- Önemli: Docker public IP’ye bind edemez. Server’ın Game Port’unu 0.0.0.0:25565 (veya host private IP: 172.31.x.x:25565) yapın. Oyuncular public IP ile bağlanır.
- Servers → Create:
  - Nest: Minecraft, Egg: Paper
  - Name: isen
  - Memory: 1024, Disk: 8192
  - Allocation: 0.0.0.0:25565 (veya 172.31.x.x:25565)
  - EULA: true
  - Start

---

## Domain ve SSL (Cloudflare)
- panel.domain / wings.domain → A kaydı EC2 IP, ilk kurulumda “DNS only”.
- Caddy otomatik LE alır; sonra “Proxied” açılabilir.
- SSL/TLS modu (Proxied): “Full (strict)” önerilir.

---

## İşletim
- Stop/Start (maliyet): Stop edin, EBS kalır. IP değişebilir.
- Panel güncelleme:
```bash
ssh ubuntu@<EC2_IP>
cd /opt/pterodactyl
sudo docker compose pull && sudo docker compose up -d
sudo docker compose exec -T panel php artisan migrate --force
```
- Wings güncelleme:
```bash
sudo systemctl stop wings
sudo curl -L -o /usr/local/bin/wings https://github.com/pterodactyl/wings/releases/latest/download/wings_linux_amd64
sudo chmod +x /usr/local/bin/wings
sudo systemctl start wings
```
- DB yedek:
```bash
docker exec -i pterodactyl_mariadb mysqldump -u pterodactyl -p pterodactyl > pterodactyl.sql
```

---

## Yedekleme
- MariaDB yedeği (örnek):
```bash
docker exec -i pterodactyl_mariadb mysqldump -u pterodactyl -p pterodactyl > pterodactyl.sql
```
- Docker volume snapshot’ları ve dosya bazlı yedekler alın.

## Sorun Giderme (Troubleshooting)
- Caddy sertifika alamıyor:
  - Cloudflare “DNS only” olduğundan emin olun
  - 80/443 portları dışarı açık mı (SG ve UFW) kontrol edin
  - Caddy loglarına bakın: `/var/log/caddy/*.log`
- Panel 500 hatası:
  - Migrations: `docker compose exec -T panel php artisan migrate --force`
  - Loglar: `docker compose logs panel`
- Wings bağlanmıyor:
  - Token değerleri doğru mu
  - `wings.domain` çözümleniyor mu
  - Zaman senkronizasyonu (timezone) ve SSL doğrulaması
- Minecraft portu çalışmıyor:
  - Allocation 25565 atandı mı
  - SG ve UFW 25565 açık mı
  - Panel 502 / beyaz ekran:
  - `docker logs pterodactyl_panel`, `/app/storage/logs/laravel.log`
  - `docker compose restart panel caddy`
- DB bağlantı:
  - `docker exec pterodactyl_panel env | egrep 'DB_|REDIS_'`
- Wings “Pool overlaps …”:
  - Ayrı Docker network oluşturup `config.yml` içinde `docker.network` ayarlayın (172.23.0.0/16 gibi).
- `cannot assign requested address`:
  - Public IP’ye bind edilemez → Game Port’u 0.0.0.0:25565 yapın.
- Installing’de kalma:
  - Wings up → Server → Reinstall → Start. İlk derleme uzun sürebilir.
- Paper “server.jar” yok:
  - Startup: Skip Egg Install Script kapalı, “Reinstall Server”
  - Olmazsa Files → server.jar yükleyip Start

## Temizleme (Tear-down)
```bash
cd terraform
terraform destroy -auto-approve
```
- Cloudflare DNS kayıtlarını silin
- Yedek/snapshot’ları temizleyin

## Güvenlik
- `allowed_cidrs` değerini mümkünse kendi IP’niz ile sınırlandırın
- SSH anahtarlarınızı güvenle saklayın

## Dizin Yapısı
- `terraform/`: `main.tf`, `variables.tf`, `outputs.tf`
- `ansible/`: `inventory.ini`, `playbook.yml`, `group_vars/all.yml`, roller ve şablonlar


## Ekran Görüntüleri (docs/screenshots)

![EC2 Oluşturma](docs/screenshots/1-ec2.png)

![Panel Giriş](docs/screenshots/2-panel_giris.png)

![Kullanıcı Oluşturma](docs/screenshots/3-panel_kullanıcı_olusturma.png)

![Panel Overview](docs/screenshots/4-panel_overview.png)

![Locations](docs/screenshots/5-locations.png)

![Node Ayarları](docs/screenshots/6-node_ayarları.png)

![Allocations](docs/screenshots/7-node_ayarı_sonrası_alloctions.png)

![Sunucu Oluşturma](docs/screenshots/8-server_olusturma.png)

![Reinstall Server](docs/screenshots/9-Reinstall_Server.png)

![Sunucu Başlat/Bitiş](docs/screenshots/10_server_baslat_bitis.png)
