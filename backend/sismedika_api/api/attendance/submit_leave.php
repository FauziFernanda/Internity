<?php
require_once __DIR__ . '/../../helpers/auth_middleware.php';
require_once __DIR__ . '/../../helpers/upload_helper.php';
date_default_timezone_set('Asia/Jakarta');

$user = requireAuthenticatedRole($pdo, ['Intern'], true);

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    jsonResponse(false, 'Metode request tidak diizinkan.', null, 405);
}

$input = json_decode(file_get_contents('php://input'), true);
if (!is_array($input)) {
    $input = $_POST;
}

$userId         = (int) $user['id'];
$leaveType      = inputString($input['status'] ?? null); // 'Sakit' atau 'Izin'
$documentBase64 = inputString($input['document_base64'] ?? null);

if (!in_array($leaveType, ['Sakit', 'Izin'], true)) {
    jsonResponse(false, 'Alasan tidak masuk harus berupa Sakit atau Izin.', null, 400);
}

if ($documentBase64 === '') {
    jsonResponse(false, 'Bukti dokumentasi (JPG/JPEG) wajib diunggah.', null, 400);
}

$documentBytes = decodeBase64Upload($documentBase64, 5 * 1024 * 1024);
if ($documentBytes === null || !isValidImageUpload($documentBytes, ['image/jpeg'])) {
    jsonResponse(false, 'Bukti dokumentasi harus berupa JPG/JPEG dengan ukuran maksimal 5 MB.', null, 400);
}

try {
    $today = date('Y-m-d');

    $checkStmt = $pdo->prepare("SELECT id, status FROM attendances WHERE user_id = :user_id AND attendance_date = :today LIMIT 1");
    $checkStmt->execute([':user_id' => $userId, ':today' => $today]);
    $existing = $checkStmt->fetch();

    if ($existing) {
        jsonResponse(false, "Pengajuan ditolak. Anda sudah tercatat '{$existing['status']}' pada hari ini.", null, 409);
    }

    $stmt = $pdo->prepare("
        INSERT INTO attendances (user_id, attendance_date, status, document_base64)
        VALUES (:user_id, :attendance_date, :status, :document_base64)
    ");
    $stmt->execute([
        ':user_id'         => $userId,
        ':attendance_date' => $today,
        ':status'          => $leaveType,
        ':document_base64' => base64_encode($documentBytes),
    ]);

    jsonResponse(true, "Pengajuan {$leaveType} berhasil disimpan.", [
        'id'              => (int) $pdo->lastInsertId(),
        'attendance_date' => $today,
        'status'          => $leaveType,
    ], 201);
} catch (PDOException $e) {
    error_log('Leave submission database error: ' . $e->getMessage());
    jsonResponse(false, 'Terjadi kesalahan pada server.', null, 500);
}