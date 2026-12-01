<?php

const JWT_TTL_SECONDS = 1800; // 30 menit (30 * 60 detik)

function getJwtSecretKey(): string
{
    $secret = getenv('SISMEDIKA_JWT_SECRET');
    if ($secret === false || strlen($secret) < 32) {
        throw new RuntimeException('SISMEDIKA_JWT_SECRET must contain at least 32 characters.');
    }
    return $secret;
}

function base64UrlEncode(string $data): string
{
    return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
}

function base64UrlDecode(string $data): ?string
{
    $remainder = strlen($data) % 4;
    if ($remainder > 0) {
        $data .= str_repeat('=', 4 - $remainder);
    }
    $decoded = base64_decode(strtr($data, '-_', '+/'), true);
    return $decoded === false ? null : $decoded;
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
        getJwtSecretKey(),
        true
    );
    $signatureEncoded = base64UrlEncode($signature);

    return $headerEncoded . '.' . $payloadEncoded . '.' . $signatureEncoded;
}

function verifyJwt(string $token): ?array
{
    if (strlen($token) > 8192) {
        return null;
    }
    $parts = explode('.', $token);
    if (count($parts) !== 3) {
        return null;
    }

    [$headerEncoded, $payloadEncoded, $signatureEncoded] = $parts;

    try {
        $secret = getJwtSecretKey();
    } catch (RuntimeException $e) {
        error_log('JWT configuration error: ' . $e->getMessage());
        return null;
    }

    $headerJson = base64UrlDecode($headerEncoded);
    $payloadJson = base64UrlDecode($payloadEncoded);
    if ($headerJson === null || $payloadJson === null) {
        return null;
    }

    $header = json_decode($headerJson, true);
    if (!is_array($header) || ($header['alg'] ?? null) !== 'HS256') {
        return null;
    }

    $expectedSignature = base64UrlEncode(hash_hmac(
        'sha256',
        $headerEncoded . '.' . $payloadEncoded,
        $secret,
        true
    ));

    if (!hash_equals($expectedSignature, $signatureEncoded)) {
        return null;
    }

    $payload = json_decode($payloadJson, true);
    if (!is_array($payload)) {
        return null;
    }

    // Tolak token jika sudah melewati 30 menit (exp < waktu sekarang)
    if (!isset($payload['exp']) || !is_numeric($payload['exp']) || (int) $payload['exp'] <= time()) {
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

    if (preg_match('/^\s*Bearer\s+(\S+)\s*$/i', $authHeader, $matches)) {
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