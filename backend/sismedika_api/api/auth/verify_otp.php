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

$email   = strtolower(inputString($input['email'] ?? null));
$otpCode = inputString($input['otp'] ?? $input['otp_code'] ?? null);

if ($email === '') {
    jsonResponse(false, 'Email dan kode OTP wajib diisi.', null, 400);
}
if ($otpCode === '') {
    jsonResponse(false, 'Email dan kode OTP wajib diisi.', null, 400);
}

if (!preg_match('/^\d{4}$/', $otpCode)) {
    jsonResponse(false, 'Kode OTP harus terdiri dari 4 digit angka.', null, 400);
}

try {
    $pdo->beginTransaction();
    $stmt = $pdo->prepare('
        SELECT id, nama_lengkap, email, role, otp_code, otp_expires_at, otp_attempts
        FROM users
        WHERE email = :email
        LIMIT 1
        FOR UPDATE
    ');
    $stmt->execute([':email' => $email]);
    $user = $stmt->fetch();

    if (!$user) {
        jsonResponse(false, 'Akun tidak ditemukan.', null, 404);
    }

    $attempts = (int) $user['otp_attempts'];
    $expiry = !empty($user['otp_expires_at']) ? strtotime($user['otp_expires_at']) : false;
    if ($attempts >= 3 && $expiry !== false && $expiry > time()) {
        jsonResponse(false, 'Terlalu banyak percobaan. Silakan coba kembali setelah 15 menit.', null, 429);
    }

    if (empty($user['otp_code'])) {
        jsonResponse(false, 'Belum ada permintaan kode OTP aktif. Silakan minta kode OTP baru.', null, 400);
    }
    if (empty($user['otp_expires_at'])) {
        jsonResponse(false, 'Belum ada permintaan kode OTP aktif. Silakan minta kode OTP baru.', null, 400);
    }

    // Cek apakah batas waktu 1 menit sudah terlewati
    if (strtotime($user['otp_expires_at']) < time()) {
        $clear = $pdo->prepare('UPDATE users SET otp_code = NULL, otp_expires_at = NULL, otp_attempts = 0 WHERE id = :id');
        $clear->execute([':id' => $user['id']]);
        $pdo->commit();
        jsonResponse(false, 'Kode OTP sudah kedaluwarsa (batas waktu 1 menit). Silakan minta kode baru.', null, 400);
    }

    // Cek batas maksimal 3 kali percobaan
    if ($attempts >= 3) {
        jsonResponse(false, 'Batas maksimal 3 kali percobaan terlampaui. Silakan minta kode OTP baru.', null, 429);
    }

    if (!password_verify($otpCode, (string) $user['otp_code'])) {
        $newAttempts = $attempts + 1;
        $updAttempt = $pdo->prepare('UPDATE users SET otp_attempts = :attempts WHERE id = :id');
        $updAttempt->execute([
            ':attempts' => $newAttempts,
            ':id'       => $user['id'],
        ]);
        if ($newAttempts < 3) {
            $pdo->commit();
        }

        $sisa = max(0, 3 - $newAttempts);
        if ($sisa === 0) {
            $lock = $pdo->prepare('UPDATE users SET otp_code = NULL, otp_expires_at = :lock_expires WHERE id = :id');
            $lock->execute([
                ':lock_expires' => date('Y-m-d H:i:s', time() + 15 * 60),
                ':id' => $user['id'],
            ]);
            $pdo->commit();
            jsonResponse(false, 'Kode OTP salah 3 kali. Coba kembali setelah 15 menit.', null, 429);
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
    $pdo->commit();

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
    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }
    error_log('OTP verification error: ' . $e->getMessage());
    jsonResponse(false, 'Terjadi kesalahan pada server.', null, 500);
}