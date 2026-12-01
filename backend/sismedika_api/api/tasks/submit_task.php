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
    $input =$_POST;
}

$userId           = (int) $user['id'];
$title            = inputString($input['title'] ?? null);
$description      = inputString($input['description'] ?? null);
$attachmentName   = inputString($input['attachment_name'] ?? null);
$attachmentBase64 = inputString($input['attachment_base64'] ?? null);

if ($title === '') {
    jsonResponse(false, 'Judul pekerjaan wajib diisi.', null, 400);
}

if ($description === '') {
    jsonResponse(false, 'Keterangan pekerjaan wajib diisi.', null, 400);
}
if (strlen($title) > 200 || strlen($description) > 10000) {
    jsonResponse(false, 'Judul atau keterangan pekerjaan melebihi batas panjang.', null, 400);
}

try {
    $today = date('Y-m-d');

    // 1. Pastikan user sudah Clock Out hari ini (sebelum pukul 23:59:59 WIB)
    $stmt =$pdo->prepare("
        SELECT id, status, clock_in_time, clock_out_time
        FROM attendances 
        WHERE user_id = :user_id AND attendance_date = :today 
        LIMIT 1
    ");
    $stmt->execute([
        ':user_id' => $userId,
        ':today'   => $today,
    ]);
    $attendance =$stmt->fetch();

    $validTime = static function ($time): bool {
        return is_string($time)
            && preg_match('/^(?:[01]\d|2[0-3]):[0-5]\d:[0-5]\d$/', $time) === 1;
    };
    if (!$attendance
        || !in_array($attendance['status'], ['Tepat Waktu', 'Terlambat'], true)
        || !$validTime($attendance['clock_in_time'])
        || !$validTime($attendance['clock_out_time'])
        || $attendance['clock_out_time'] < $attendance['clock_in_time']) {
        jsonResponse(
            false,
            'Pengisian tugas hanya dapat dilakukan setelah Clock In dan Clock Out yang valid pada hari ini.',
            null,
            400
        );
    }

    // 2. Cegah duplikasi jika tugas hari ini sudah pernah dikirim
    $checkDup =$pdo->prepare("
        SELECT id FROM daily_tasks 
        WHERE user_id = :user_id AND task_date = :today 
        LIMIT 1
    ");
    $checkDup->execute([
        ':user_id' => $userId,
        ':today'   => $today,
    ]);
    if ($checkDup->fetch()) {
        jsonResponse(
            false,
            'Tugas hari ini sudah diisi dan tersimpan.',
            null,
            409
        );
    }

    // 3. Validasi lampiran PDF / Word opsional (maksimal 2 MB)
    $storedBase64 = null;
    $storedName   = null;
    if ($attachmentBase64 !== '') {
        $safeName = sanitizeUploadFilename($attachmentName);
        $ext = strtolower(pathinfo((string) $safeName, PATHINFO_EXTENSION));
        if (!in_array($ext, ['pdf', 'doc', 'docx'], true)) {
            jsonResponse(false, 'Format lampiran harus berupa PDF atau Word (.doc, .docx).', null, 400);
        }

        $decoded = decodeBase64Upload($attachmentBase64, 2 * 1024 * 1024);
        if ($decoded === null) {
            jsonResponse(false, 'Format data lampiran tidak valid.', null, 400);
        }

        if (!isValidDocumentUpload($decoded, $ext)) {
            jsonResponse(false, 'Isi lampiran tidak sesuai dengan format PDF atau Word yang diizinkan.', null, 400);
        }

        $storedBase64 = base64_encode($decoded);
        $storedName = $safeName;
    }

    $ins =$pdo->prepare("
        INSERT INTO daily_tasks (user_id, attendance_id, task_date, title, description, attachment_name, attachment_base64)
        VALUES (:user_id, :attendance_id, :task_date, :title, :description, :attachment_name, :attachment_base64)
    ");
    $ins->execute([
        ':user_id'           => $userId,
        ':attendance_id'     => $attendance['id'],
        ':task_date'         => $today,
        ':title'             => $title,
        ':description'       => $description,
        ':attachment_name'   => $storedName,
        ':attachment_base64' => $storedBase64,
    ]);

    jsonResponse(true, 'Tugas hari ini berhasil disimpan.', [
        'id'        => (int) $pdo->lastInsertId(),
        'task_date' => $today,         ], 201);
} catch (PDOException $e) {
        error_log('Task submission database error: ' . $e->getMessage());
        jsonResponse(false, 'Terjadi kesalahan pada server.', null, 500);
}