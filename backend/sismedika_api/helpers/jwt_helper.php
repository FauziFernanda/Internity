<?php

const JWT_SECRET_KEY = 'SISMEDIKA_INTERN_JWT_SECRET_2026_KEY';
const JWT_TTL_SECONDS = 1800; // 30 menit (30 * 60 detik)

function base64UrlEncode(string $data): string
{
    return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
}

function base64UrlDecode(string $data): string
{
    $remainder = strlen($data) % 4;
    if ($remainder > 0) {
        $data .= str_repeat('=', 4 - $remainder);
    }
    return base64_decode(strtr($data, '-_', '+/'));
}

function generateJwt(array $payload, int $ttlSeconds = JWT_TTL_SECONDS): string
{
    $now = time();
    $header = [
        'alg' => 'HS256',
        'typ' => 'JWT',
    ];

    $payload['iat'] = $now;
    $payload['exp'] = $now + $ttlSeconds;

    $headerEncoded  = base64UrlEncode(json_encode($header));
    $payloadEncoded = base64UrlEncode(json_encode($payload));

    $signature = hash_hmac(
        'sha256',
        $headerEncoded . '.' . $payloadEncoded,
        JWT_SECRET_KEY,
        true
    );
    $signatureEncoded = base64UrlEncode($signature);

    return $headerEncoded . '.' . $payloadEncoded . '.' . $signatureEncoded;
}

function verifyJwt(string $token): ?array
{
    $parts = explode('.', $token);
    if (count($parts) !== 3) {
        return null;
    }

    [$headerEncoded, $payloadEncoded, $signatureEncoded] = $parts;

    $expectedSignature = base64UrlEncode(
        hash_hmac('sha256', $headerEncoded . '.' . $payloadEncoded, JWT_SECRET_KEY, true)
    );

    if (!hash_equals($expectedSignature, $signatureEncoded)) {
        return null;
    }

    $payload = json_decode(base64UrlDecode($payloadEncoded), true);
    if (!is_array($payload)) {
        return null;
    }

    // Tolak token jika sudah melewati 30 menit (exp < waktu sekarang)
    if (!isset($payload['exp']) || (int) $payload['exp'] < time()) {
        return null;
    }

    return $payload;
}

function getBearerToken(): ?string
{
    $authHeader = $_SERVER['HTTP_AUTHORIZATION']
        ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION']
        ?? '';

    if ($authHeader === '' && function_exists('apache_request_headers')) {
        $headers = apache_request_headers();
        $authHeader = $headers['Authorization'] ?? $headers['authorization'] ?? '';
    }

    if (preg_match('/Bearer\s+(\S+)/i', $authHeader, $matches)) {
        return $matches[1];
    }

    return null;
}

function requireValidJwt(): array
{
    $token = getBearerToken();
    if (!$token) {
        jsonResponse(false, 'Token autentikasi tidak ditemukan. Silakan login kembali.', null, 401);
    }

    $payload = verifyJwt($token);
    if ($payload === null) {
        jsonResponse(false, 'Sesi login 30 menit telah berakhir atau token tidak valid. Silakan login kembali.', null, 401);
    }

    return $payload;
}