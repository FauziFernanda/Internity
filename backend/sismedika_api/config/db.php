<?php
date_default_timezone_set('Asia/Jakarta');
ini_set('display_errors', '0');
error_reporting(E_ALL);

header('X-Content-Type-Options: nosniff');
header('X-Frame-Options: DENY');
header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');
header('Pragma: no-cache');
$allowedOrigin = getenv('SISMEDIKA_CORS_ORIGIN');
if ($allowedOrigin !== false && $allowedOrigin !== ''
    && isset($_SERVER['HTTP_ORIGIN']) && hash_equals($allowedOrigin, $_SERVER['HTTP_ORIGIN'])) {
    header('Access-Control-Allow-Origin: ' . $allowedOrigin);
    header('Vary: Origin');
    header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
    header('Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With');
}

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(200);
    exit;
}

function jsonResponse(bool $status, string $message, $data = null, int $httpCode = 200): void
{
    http_response_code($httpCode);
    header('X-Content-Type-Options: nosniff');
    header('X-Frame-Options: DENY');
    header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');
    header('Pragma: no-cache');
    header('Content-Type: application/json; charset=UTF-8');

    $payload = [
        'status'  => $status,
        'message' => $message,
    ];

    if ($data !== null) {
        $payload['data'] = $data;
    }

    echo json_encode($payload, JSON_UNESCAPED_UNICODE);
    exit;
}

function inputString($value): string
{
    return is_string($value) || is_numeric($value) ? trim((string) $value) : '';
}

try {
    $dbUser = getenv('SISMEDIKA_DB_USER');
    $dbPassword = getenv('SISMEDIKA_DB_PASSWORD');
    if ($dbUser === false || $dbUser === '' || $dbPassword === false) {
        throw new RuntimeException('Database credentials are not configured.');
    }

    $pdo = new PDO(
        "mysql:host=localhost;dbname=db_sismedika_intern;charset=utf8mb4",
        $dbUser,
        $dbPassword,
        [
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES   => false,
        ]
    );
} catch (PDOException $e) {
    error_log('Database connection error: ' . $e->getMessage());
    jsonResponse(false, 'Terjadi kesalahan pada server.', null, 500);
} catch (RuntimeException $e) {
    error_log('Database configuration error: ' . $e->getMessage());
    jsonResponse(false, 'Terjadi kesalahan pada server.', null, 500);
}