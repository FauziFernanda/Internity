<?php
require_once __DIR__ . '/../../config/db.php';
date_default_timezone_set('Asia/Jakarta');

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    jsonResponse(false, 'Metode request tidak diizinkan.', null, 405);
}

$taskId = (int) ($_GET['task_id'] ?? 0);
$userId = (int) ($_GET['user_id'] ?? 0);

if ($taskId <= 0 || $userId <= 0) {
    jsonResponse(false, 'Parameter task_id atau user_id tidak valid.', null, 400);
}

try {
    $stmt = $pdo->prepare("
        SELECT id, user_id, attendance_id, task_date, title, description,
               attachment_name, attachment_base64, created_at
        FROM daily_tasks
        WHERE id = :id AND user_id = :user_id
        LIMIT 1
    ");
    $stmt->execute([
        ':id'      => $taskId,
        ':user_id' => $userId,
    ]);
    $task = $stmt->fetch();

    if (!$task) {
        jsonResponse(false, 'Detail pekerjaan tidak ditemukan.', null, 404);
    }

    jsonResponse(true, 'Detail pekerjaan berhasil dimuat.', [
        'task' => $task,
    ], 200);
} catch (PDOException $e) {
    jsonResponse(false, 'Gagal memuat detail pekerjaan: ' . $e->getMessage(), null, 500);
}