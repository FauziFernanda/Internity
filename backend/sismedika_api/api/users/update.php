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

$idValue     = filter_var($input['id'] ?? null, FILTER_VALIDATE_INT);
$id          = $idValue === false ? 0 : (int) $idValue;
$namaLengkap = inputString($input['nama_lengkap'] ?? null);
$email       = strtolower(inputString($input['email'] ?? null));
$role        = inputString($input['role'] ?? null);

if ($id <= 0 || $namaLengkap === '' || $email === '' || $role === '') {
    jsonResponse(false, 'Data tidak lengkap.', null, 400);
}

if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
    jsonResponse(false, 'Format email tidak valid.', null, 400);
}

if (!in_array($role, ['Admin', 'HRD', 'Intern'], true)) {
    jsonResponse(false, 'Role harus berupa Admin, HRD, atau Intern.', null, 400);
}

try {
    $dup = $pdo->prepare("SELECT id FROM users WHERE email = :email AND id != :id LIMIT 1");
    $dup->execute([':email' => $email, ':id' => $id]);
    if ($dup->fetch()) {
        jsonResponse(false, 'Email sudah digunakan oleh user lain.', null, 409);
    }

    $stmt = $pdo->prepare("UPDATE users SET nama_lengkap = :nama, email = :email, role = :role WHERE id = :id");
    $stmt->execute([':nama' => $namaLengkap, ':email' => $email, ':role' => $role, ':id' => $id]);

    jsonResponse(true, 'User berhasil diperbarui.', [
        'id'           => $id,
        'nama_lengkap' => $namaLengkap,
        'email'        => $email,
        'role'         => $role,
    ]);
} catch (PDOException $e) {
    error_log('User update error: ' . $e->getMessage());
    jsonResponse(false, 'Terjadi kesalahan pada server.', null, 500);
}