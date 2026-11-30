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

$email = strtolower(trim((string) ($input['email'] ?? '')));
if ($email === '' || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
    jsonResponse(false, 'Format alamat email tidak valid.', null, 400);
}

try {
    $stmt = $pdo->prepare('SELECT id, nama_lengkap, email, role FROM users WHERE email = :email LIMIT 1');
    $stmt->execute([':email' => $email]);
    $user = $stmt->fetch();

    if (!$user) {
        jsonResponse(false, 'Email tidak terdaftar dalam whitelist SISMEDIKA.', null, 404);
    }

    // Generate 4 digit kode OTP (0000 - 9999) dengan masa berlaku 1 menit (60 detik)
    $otpCode   = str_pad((string) random_int(0, 9999), 4, '0', STR_PAD_LEFT);
    $expiresAt = date('Y-m-d H:i:s', time() + 60);

    $upd = $pdo->prepare('
        UPDATE users
        SET otp_code = :otp_code,
            otp_expires_at = :expires_at,
            otp_attempts = 0
        WHERE id = :id
    ');
    $upd->execute([
        ':otp_code'   => $otpCode,
        ':expires_at' => $expiresAt,
        ':id'         => $user['id'],
    ]);

    $isSmtpEnabled = !defined('SMTP_ENABLED') || SMTP_ENABLED === true;
    if ($isSmtpEnabled) {
        sendOtpEmail($user['email'], $user['nama_lengkap'], $otpCode);
    }

    $responseData = [
        'email'      => $user['email'],
        'expires_in' => 60,
    ];
    if (!$isSmtpEnabled) {
        $responseData['dev_otp'] = $otpCode;
    }

    jsonResponse(true, 'Kode OTP 4 digit berhasil dikirim ke email Anda (berlaku 1 menit).', $responseData, 200);
} catch (Exception $e) {
    jsonResponse(false, 'Gagal mengirim kode OTP: ' . $e->getMessage(), null, 500);
}