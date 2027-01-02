# UDID Profile Service setup

1. Download Apple's official root certificate:
   `curl -fL https://www.apple.com/certificateauthority/AppleRootCA.cer -o backend/certs/AppleRootCA.cer`
2. Convert it to PEM:
   `openssl x509 -inform DER -in backend/certs/AppleRootCA.cer -out backend/certs/AppleRootCA.pem`
3. Create a certificate used to sign the profile responses:
   `openssl req -x509 -newkey rsa:3072 -keyout backend/certs/ProfileService.key -out backend/certs/ProfileService.crt -days 365 -nodes -subj "/CN=sign.yixsc.cn/O=Yixiang Sign"`
   `sudo chown 10001:10001 backend/certs/ProfileService.key && sudo chmod 600 backend/certs/ProfileService.key`
4. In production, use a trusted CA-issued profile signing certificate. A self-signed certificate can show an unverified warning on iPhone.
5. Set `PUBLIC_BASE_URL=https://sign.yixsc.cn`, configure HTTPS reverse proxy to `127.0.0.1:8000`, then run `docker compose up -d --build`.
6. Verify `https://sign.yixsc.cn/health` and test the full profile install/response on a real iPhone.

The API fails closed if the Apple root certificate or profile signing key is missing. Device CMS signatures and the one-time challenge must validate before the UDID is returned.
