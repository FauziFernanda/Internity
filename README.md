# SISMEDIKA Intern

## API configuration

The development default targets this laptop's current Wi-Fi IPv4 address so a
physical phone on the same network can reach XAMPP. If DHCP changes the address,
override it with the laptop's current Wi-Fi IPv4 address:

```powershell
flutter run --dart-define=SISMEDIKA_API_BASE_URL=http://<laptop-wifi-ip>/sismedika_api/api
```

For an Android emulator, use `10.0.2.2`; for Chrome or Windows desktop, use
`localhost`:

```powershell
flutter run --dart-define=SISMEDIKA_API_BASE_URL=http://localhost/sismedika_api/api
```

Release builds require an HTTPS API endpoint:

```powershell
flutter build apk --dart-define=SISMEDIKA_API_BASE_URL=https://your-api-host/sismedika_api/api
```

Configure these PHP environment variables in the Apache service environment;
do not place their values in source control:

- `SISMEDIKA_DB_USER` and `SISMEDIKA_DB_PASSWORD`
- `SISMEDIKA_JWT_SECRET` (at least 32 characters, randomly generated)
- `SISMEDIKA_BREVO_API_KEY` and `SISMEDIKA_BREVO_SENDER_EMAIL`
- `SISMEDIKA_CORS_ORIGIN` (only when serving Flutter Web)

The former source-controlled JWT and mail-provider credentials must be revoked
and replaced. Existing users will need to sign in again after rotating the JWT
secret.
