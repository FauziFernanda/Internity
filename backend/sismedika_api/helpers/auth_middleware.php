<?php
require_once __DIR__ . '/../config/db.php';
require_once __DIR__ . '/jwt_helper.php';

function applySecurityHeaders(bool $isJson = true): void
{
    if (!headers_sent()) {
        header('X-Content-Type-Options: nosniff');
        header('X-Frame-Options: DENY');
        header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');
        header('Pragma: no-cache');
        if ($isJson) {
            header('Content-Type: application/json; charset=UTF-8');
        }
    }
}

function requireAuthenticatedRole(PDO $pdo, array $allowedRoles, bool $isJsonResponse = true): array
{
    applySecurityHeaders($isJsonResponse);

    $token = getBearerToken();
    if ($token === null) {
        $token = '';
    }
    $token = trim($token);

    if ($token === '') {
        if ($isJsonResponse) {
            jsonResponse(false, 'Akses ditolak. Token autentikasi tidak ditemukan.', null, 401);
        }
        http_response_code(401);
        echo 'Akses ditolak. Token autentikasi tidak ditemukan.';
        exit;
    }

    $payload = verifyJwt($token);
    if (!is_array($payload)) {
        if ($isJsonResponse) {
            jsonResponse(false, 'Sesi login tidak valid atau telah berakhir. Silakan login kembali.', null, 401);
        }
        http_response_code(401);
        echo 'Sesi login tidak valid atau telah berakhir.';
        exit;
    }

    $userId = (int) ($payload['user_id'] ?? $payload['id'] ?? $payload['sub'] ?? 0);
    if ($userId <= 0) {
        if ($isJsonResponse) {
            jsonResponse(false, 'Identitas pengguna pada token tidak valid.', null, 401);
        }
        http_response_code(401);
        echo 'Identitas pengguna pada token tidak valid.';
        exit;
    }

    try {
        $stmt = $pdo->prepare('SELECT id, nama_lengkap, email, role FROM users WHERE id = :id LIMIT 1');
        $stmt->execute([':id' => $userId]);
        $user = $stmt->fetch();
    } catch (PDOException $e) {
        error_log('Authentication database error: ' . $e->getMessage());
        jsonResponse(false, 'Terjadi kesalahan pada server.', null, 500);
    }

    if (!$user) {
        if ($isJsonResponse) {
            jsonResponse(false, 'Akun pengguna tidak ditemukan atau telah dinonaktifkan.', null, 401);
        }
        http_response_code(401);
        echo 'Akun pengguna tidak ditemukan.';
        exit;
    }

    if (!in_array($user['role'], $allowedRoles, true)) {
        if ($isJsonResponse) {
            jsonResponse(false, 'Akses ditolak. Anda tidak memiliki izin untuk fitur ini.', null, 403);
        }
        http_response_code(403);
        echo 'Akses ditolak. Anda tidak memiliki izin untuk fitur ini.';
        exit;
    }

    return $user;
}

function isStrictValidDate(string $dateStr): bool
{
    if (!preg_match('/^(\d{4})-(\d{2})-(\d{2})$/', $dateStr, $m)) {
        return false;
    }
    return checkdate((int) $m[2], (int) $m[3], (int) $m[1]);
}