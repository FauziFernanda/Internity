<?php
require_once __DIR__ . '/../../config/db.php';
require_once __DIR__ . '/../../helpers/jwt_helper.php';
date_default_timezone_set('Asia/Jakarta');

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    jsonResponse(false, 'Metode request tidak diizinkan.', null, 405);
}

$input = json_decode(file_get_contents('php://input'), true);
if (!is_array($input)) {
    $input = $_POST;
}

$email   = strtolower(trim((string) ($input['email'] ?? '')));
$otpCode = trim((string) ($input['otp'] ?? $input['otp_code'] ?? ''));

if ($email === '' || $otpCode === '') {
    jsonResponse(false, 'Email dan kode OTP wajib diisi.', null, 400);
}

if (!preg_match('/^\d{4}$/', $otpCode)) {
    jsonResponse(false, 'Kode OTP harus terdiri dari 4 digit angka.', null, 400);
}

try {
    $stmt = $pdo->prepare('
        SELECT id, nama_lengkap, email, role, otp_code, otp_expires_at, otp_attempts
        FROM users
        WHERE email = :email
        LIMIT 1
    ');
    $stmt->execute([':email' => $email]);
    $user = $stmt->fetch();

    if (!$user) {
        jsonResponse(false, 'Akun tidak ditemukan.', null, 404);
    }

    if (empty($user['otp_code']) || empty($user['otp_expires_at'])) {
        jsonResponse(false, 'Belum ada permintaan kode OTP aktif. Silakan minta kode OTP baru.', null, 400);
    }

    // Cek apakah batas waktu 1 menit sudah terlewati
    if (strtotime($user['otp_expires_at']) < time()) {
        $clear = $pdo->prepare('UPDATE users SET otp_code = NULL, otp_expires_at = NULL, otp_attempts = 0 WHERE id = :id');
        $clear->execute([':id' => $user['id']]);
        jsonResponse(false, 'Kode OTP sudah kedaluwarsa (batas waktu 1 menit). Silakan minta kode baru.', null, 400);
    }

    // Cek batas maksimal 3 kali percobaan
    $attempts = (int) $user['otp_attempts'];
    if ($attempts >= 3) {
        jsonResponse(false, 'Batas maksimal 3 kali percobaan terlampaui. Silakan minta kode OTP baru.', null, 429);
    }

    if (!hash_equals((string) $user['otp_code'], $otpCode)) {
        $newAttempts = $attempts + 1;
        $updAttempt = $pdo->prepare('UPDATE users SET otp_attempts = :attempts WHERE id = :id');
        $updAttempt->execute([
            ':attempts' => $newAttempts,
            ':id'       => $user['id'],
        ]);

        $sisa = max(0, 3 - $newAttempts);
        if ($sisa === 0) {
            $clear = $pdo->prepare('UPDATE users SET otp_code = NULL, otp_expires_at = NULL WHERE id = :id');
            $clear->execute([':id' => $user['id']]);
            jsonResponse(false, 'Kode OTP salah 3 kali dan dibatalkan. Silakan minta kode OTP baru.', null, 401);
        }

        jsonResponse(false, "Kode OTP tidak sesuai. Sisa percobaan: {$sisa} kali.", null, 401);
    }

    // OTP valid -> bersihkan OTP dan terbitkan JWT berdurasi 30 menit (1800 detik)
    $resetOtp = $pdo->prepare('
        UPDATE users
        SET otp_code = NULL,
            otp_expires_at = NULL,
            otp_attempts = 0
        WHERE id = :id
    ');
    $resetOtp->execute([':id' => $user['id']]);

    $ttlSeconds = 30 * 60; // 30 menit
    $expiresAt  = time() + $ttlSeconds;

    $jwtToken = generateJwt([
        'user_id' => (int) $user['id'],
        'email'   => $user['email'],
        'role'    => $user['role'],
    ], $ttlSeconds);

    jsonResponse(true, 'Verifikasi berhasil. Sesi aktif selama 30 menit.', [
        'token'      => $jwtToken,
        'token_type' => 'Bearer',
        'expires_in' => $ttlSeconds,
        'expires_at' => $expiresAt,
        'user'       => [
            'id'           => (int) $user['id'],
            'nama_lengkap' => $user['nama_lengkap'],
            'email'        => $user['email'],
            'role'         => $user['role'],
        ],
    ], 200);
} catch (Exception $e) {
    jsonResponse(false, 'Gagal memverifikasi OTP: ' . $e->getMessage(), null, 500);
}