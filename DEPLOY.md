# Hosting Moon Sign Astro for free

Target: about 100 live consultations at once, at zero cost.

| Part | Host | Free allowance | Why |
|---|---|---|---|
| Backend API + PostgreSQL + Redis | **Oracle Cloud "Always Free"** ARM VM (Ubuntu) | 2 OCPU, 12 GB RAM, 200 GB disk, 10 TB/month outbound | Always on (no cold starts), no database expiry, enough CPU for 100 live sessions |
| HTTPS certificate | Caddy + Let's Encrypt (in `deploy/`) | Free | Automatic issue and renewal |
| Web build of the app | **Cloudflare Pages** | Free, commercial use allowed | Static site, global CDN |
| Android / iOS builds | **Expo EAS Build** (free plan) | Limited monthly builds | Cloud builds, no Android Studio/Xcode needed |

### Why not Render / Koyeb / Railway free tiers for the backend?

Their free web services have about 0.1 CPU and 512 MB, and they sleep when idle
(Render after 15 minutes, about a minute to wake; Koyeb after 1 hour). Render's free
Postgres is deleted 30 days after creation. We ran the repo's `npm run load`
test (100 live chat sessions, 1,000 messages) against this exact production stack:

| API CPU limit | Result |
|---|---|
| 0.1 CPU, 512 MB (Render/Koyeb free size) | Did not finish within 5 minutes |
| 1 CPU | 100/100 sessions live, p99 message latency 264 ms |
| unrestricted | 100/100 sessions live, p99 129 ms |

The whole stack uses about 250 MB of RAM under that load, so 2 OCPU / 12 GB is plenty.
Render is still described below (Option B) for a quick demo URL.

---

## Option A (recommended): Oracle Cloud Always Free VM

### 1. Create the account (needs you)
1. Sign up at <https://www.oracle.com/cloud/free/>. Oracle asks for a card to verify identity; Always Free resources are not charged.
2. Pick the **home region** carefully, it cannot be changed later: *India West (Mumbai)* or *India South (Hyderabad)* for Indian users.
3. Recommended: after sign-up, upgrade the account to **Pay As You Go**. You still pay nothing while you stay inside the Always Free limits, but Oracle stops reclaiming "idle" free VMs (it may reclaim a free VM whose CPU, network and memory all stay under 20% for 7 days, which a quiet app can hit). Set a budget alert of ₹100 to be safe.

### 2. Create the VM (needs you, about 10 minutes)
1. Console → Compute → Instances → **Create instance**.
2. Image: **Canonical Ubuntu 24.04**. Shape: **Ampere → VM.Standard.A1.Flex**, **2 OCPU, 12 GB**.
3. Networking: keep the default VCN with a public subnet and "Assign a public IPv4 address".
4. SSH keys: upload your public key, or download the generated private key and keep it safe.
5. Boot volume: 100 GB is fine (200 GB total is free).
6. Create. If you see "Out of capacity", try another availability domain or try again later; this is common for free ARM VMs.
7. Networking → your VCN → Security Lists → Default → **Add ingress rules**: source `0.0.0.0/0`, TCP ports `80` and `443` (and UDP `443`).
8. Note the instance's **public IP**.

### 3. Domain
Either point a DNS **A record** (e.g. `api.yourdomain.com`) at the public IP, or, with no domain yet,
use `<public-ip>.sslip.io` (for IP `140.238.1.2` that is `140.238.1.2.sslip.io`), which works with Let's Encrypt for free.

### 4. Deploy (copy/paste on the VM)
```bash
ssh ubuntu@<public-ip>
git clone https://github.com/moonsign-creator/Backend-Customer-.git namya-backend
cd namya-backend
bash deploy/server-setup.sh          # Docker, firewall ports 80/443, swap, nightly DB backup
exit                                 # log out and back in so the docker group applies
ssh ubuntu@<public-ip>
cd namya-backend
cp deploy/.env.prod.example deploy/.env.prod
nano deploy/.env.prod                # set API_DOMAIN, POSTGRES_PASSWORD and the two JWT secrets (see comments)
docker compose -f deploy/docker-compose.prod.yml --env-file deploy/.env.prod up -d --build
docker compose -f deploy/docker-compose.prod.yml --env-file deploy/.env.prod run --rm seed   # first time only
curl https://<API_DOMAIN>/health     # {"ok":true,...}
```
The private repo needs a GitHub login for `git clone`: use a [fine-grained personal access token](https://github.com/settings/personal-access-tokens) with read access to this repo as the password.

API: `https://<API_DOMAIN>/v1` · docs: `https://<API_DOMAIN>/docs` · real-time: Socket.IO `/rt` on the same host.

### Updating
```bash
cd namya-backend && git pull
docker compose -f deploy/docker-compose.prod.yml --env-file deploy/.env.prod up -d --build
```
Migrations run automatically when the API container starts.

### Day to day
- Logs: `docker compose -f deploy/docker-compose.prod.yml --env-file deploy/.env.prod logs -f api`
- Backups: `~/backups/namya-YYYY-MM-DD.sql.gz`, one per night, kept 7 days. Copy them off the server now and then.
- Restore: `gunzip -c <file> | docker compose -f deploy/docker-compose.prod.yml --env-file deploy/.env.prod exec -T postgres psql -U namya namya`

---

## Option B (quick demo only): Render + Neon

Good for a shareable test URL in minutes; not for 100 live sessions (see the table above).

1. Create a free Postgres at <https://neon.tech> (region: Singapore or Mumbai). Copy the connection string.
2. At <https://render.com> → New → **Blueprint** → pick this repo. Render reads `render.yaml` and creates the API (free, Docker) and a free Key Value (Redis).
3. When asked, paste the Neon string into `DATABASE_URL`. JWT secrets are generated for you.
4. After the first deploy, seed once from your laptop: `DATABASE_URL="<neon string>" npm run db:seed`.

Expect a ~1 minute wake-up after 15 idle minutes, and that free Key Value loses its data on restart (users stay logged in, but OTPs in flight and live tarot queues are lost).

---

## Web app on Cloudflare Pages (frontend repo)

See `moonsign-creator/frontend-customer` README, section "Hosting". In short: Cloudflare dashboard →
Workers & Pages → Create → Pages → Connect to Git → `frontend-customer`, build command `npm run build:web`, output directory `dist`.

## Going live later
When real users and payments start, fill in MSG91, Razorpay, Agora and Firebase keys in `deploy/.env.prod`
(see the README "Going live checklist"), set `CORS_ORIGINS` to the web app's URL, and run `up -d` again.
