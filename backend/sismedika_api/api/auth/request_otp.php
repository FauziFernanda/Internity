<?php
require_once __DIR__ . '/../../config/db.php';
require_once __DIR__ . '/../../helpers/mailer.php';
date_default_timezone_set('Asia/Jakarta');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    jsonResponse(false, 'Metode request tidak diizinkan.', null, 405);
}

$input = json_decode(file_get_contents('php://input'), true);
if (!is_array($input)) {
    $input = $_POST;
}

$email = strtolower(inputString($input['email'] ?? null));
if ($email === '') {
    jsonResponse(false, 'Format alamat email tidak valid.', null, 400);
}
if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
    jsonResponse(false, 'Format alamat email tidak valid.', null, 400);
}

try {
    $pdo->beginTransaction();
    $stmt = $pdo->prepare('SELECT id, nama_lengkap, email, role, otp_code, otp_expires_at, otp_attempts FROM users WHERE email = :email LIMIT 1 FOR UPDATE');
    $stmt->execute([':email' => $email]);
    $user = $stmt->fetch();

    if (!$user) {
        jsonResponse(false, 'Email tidak terdaftar dalam whitelist SISMEDIKA.', null, 404);
    }

    $otpExpires = !empty($user['otp_expires_at']) ? strtotime($user['otp_expires_at']) : false;
    if ((int) $user['otp_attempts'] >= 3 && $otpExpires !== false && $otpExpires > time()) {
        jsonResponse(false, 'Terlalu banyak percobaan. Silakan coba kembali setelah 15 menit.', null, 429);
    }
    if (!empty($user['otp_code']) && $otpExpires !== false && $otpExpires > time()) {
        jsonResponse(false, 'Permintaan OTP sebelumnya masih aktif. Silakan coba kembali setelah satu menit.', null, 429);
    }

    // Generate 4 digit kode OTP (0000 - 9999) dengan masa berlaku 1 menit (60 detik)
    $otpCode   = str_pad((string) random_int(0, 9999), 4, '0', STR_PAD_LEFT);
    $otpHash   = password_hash($otpCode, PASSWORD_DEFAULT);
    $expiresAt = date('Y-m-d H:i:s', time() + 60);

    $upd = $pdo->prepare('
        UPDATE users
        SET otp_code = :otp_code,
            otp_expires_at = :expires_at,
            otp_attempts = 0
        WHERE id = :id
    ');
    $upd->execute([
        ':otp_code'   => $otpHash,
        ':expires_at' => $expiresAt,
        ':id'         => $user['id'],
    ]);
    $pdo->commit();

    $mailResult = sendOtpEmail($user['email'], $user['nama_lengkap'], $otpCode);
    if (empty($mailResult['sent'])) {
        error_log('OTP email delivery failed for user id ' . (int) $user['id'] . ': ' . ($mailResult['message'] ?? 'unknown error'));
        jsonResponse(false, 'Kode OTP tidak dapat dikirim saat ini. Silakan coba kembali nanti.', null, 503);
    }

    $responseData = [
        'email'      => $user['email'],
        'expires_in' => 60,
    ];

    jsonResponse(true, 'Kode OTP 4 digit berhasil dikirim ke email Anda (berlaku 1 menit).', $responseData, 200);
} catch (Exception $e) {
    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }
    error_log('OTP request error: ' . $e->getMessage());
    jsonResponse(false, 'Terjadi kesalahan pada server.', null, 500);
}