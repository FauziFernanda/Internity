<?php
require_once __DIR__ . '/../../config/db.php';
require_once __DIR__ . '/../../helpers/auth_middleware.php';

requireAuthenticatedRole($pdo, ['Admin'], true);

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    jsonResponse(false, 'Metode request tidak diizinkan.', null, 405);
}

$input = json_decode(file_get_contents('php://input'), true);
if (!is_array($input)) {
    $input = $_POST;
}

$idValue = filter_var($input['id'] ?? null, FILTER_VALIDATE_INT);
$id = $idValue === false ? 0 : (int) $idValue;
if ($id <= 0) {
    jsonResponse(false, 'ID user tidak valid.', null, 400);
}

try {
    $stmt = $pdo->prepare("DELETE FROM users WHERE id = :id");
    $stmt->execute([':id' => $id]);

    jsonResponse(true, 'User berhasil dihapus.');
} catch (PDOException $e) {
    error_log('User deletion error: ' . $e->getMessage());
    jsonResponse(false, 'Terjadi kesalahan pada server.', null, 500);
}